part of 'fit_state.dart';

mixin ProgrammeState on FitCore, IntervalState, RoutinesState {
  static const programmeSchemaVersion = 2;

  final List<Programme> programmes = [];
  String activeProgrammeId = '';
  String? editingProgrammeId;
  final Map<String, ProgrammeCompletion> programmeProgress = {};
  final Map<String, Map<String, dynamic>> programmeAdaptive = {};
  bool _weeklyPlanMigrated = false;

  Programme? get activeProgramme => activeProgrammeId.isEmpty ? null : programmeById(activeProgrammeId);

  @override
  bool get hasOtherActiveProgramme {
    final programme = activeProgramme;
    return programme != null && programme.id != myWeeklyPlanProgrammeId;
  }

  Programme? get myWeeklyPlan => programmeById(myWeeklyPlanProgrammeId);

  @override
  void syncWeeklyPlanToProgramme() => _syncMyWeeklyPlanFromLegacy();

  /// Week index the programme is currently in (from its start date), clamped
  /// to the available weeks. A programme without a start date shows week 1.
  int programmeCurrentWeekIndex(Programme programme, {DateTime? now}) {
    if (programme.weeks.isEmpty) return 0;
    final start = programme.startDate;
    if (start == null) return 0;
    final diff = daysBetween(start, now ?? DateTime.now());
    if (diff <= 0) return 0;
    return (diff ~/ 7).clamp(0, programme.weeks.length - 1);
  }

  /// The active programme and week covering [day], or null when there is no
  /// active programme, the day is before the start date, or the programme has
  /// finished. A programme without a start date uses week 1.
  ({Programme programme, int weekIndex})? activeProgrammeForDay(DateTime day) {
    final programme = activeProgramme;
    if (programme == null || programme.weeks.isEmpty || programme.completedAt != null) return null;
    final start = programme.startDate;
    if (start == null) return (programme: programme, weekIndex: 0);
    final diff = daysBetween(start, day);
    if (diff < 0) return null;
    final week = diff ~/ 7;
    if (week >= programme.weeks.length) return null;
    return (programme: programme, weekIndex: week);
  }

  /// Links a saved run to the programme slot carried on it. Re-saving/editing
  /// the run calls this with the same run id, which is idempotent.
  bool linkSavedRunToProgrammeSlot(RunSession run, {DateTime? at}) {
    final ref = run.programmeSlot;
    if (ref == null) return false;
    return linkRunToProgrammeSlot(
      programmeId: ref.programmeId,
      weekIndex: ref.weekIndex,
      weekday: ref.weekday,
      slotIndex: ref.slotIndex,
      runId: run.id,
      at: at,
    );
  }

  Programme? programmeById(String id) {
    for (final programme in programmes) {
      if (programme.id == id) return programme;
    }
    return null;
  }

  String newProgrammeId() {
    var id = 'p${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    while (programmeById(id) != null) {
      id = '${id}x';
    }
    return id;
  }

  void saveProgramme(Programme programme) {
    var copy = programme.copyWith(name: programme.name.trim());
    if (copy.id == myWeeklyPlanProgrammeId) {
      copy = copy.copyWith(
        name: copy.name.isEmpty ? t.myWeeklyPlanName : copy.name,
        clearStartDate: true,
        weeks: copy.weeks.length == 1 ? copy.weeks : (copy.weeks.isEmpty ? const [ProgrammeWeek()] : [copy.weeks.first]),
      );
      _syncLegacyFromMyWeeklyPlan(copy);
    }
    final index = programmes.indexWhere((existing) => existing.id == copy.id);
    if (index < 0) {
      programmes.add(copy);
    } else {
      programmes[index] = copy;
    }
    _persist();
    notifyListeners();
  }

  void deleteProgramme(String id) {
    final before = programmes.length;
    programmes.removeWhere((programme) => programme.id == id);
    clearProgrammeProgress(id);
    programmeAdaptive.remove(id);
    final changedActive = activeProgrammeId == id;
    if (changedActive) activeProgrammeId = '';
    if (editingProgrammeId == id) editingProgrammeId = null;
    if (id == myWeeklyPlanProgrammeId) {
      weeklyPlan.clear();
      planExtras.clear();
      _weeklyPlanMigrated = true;
    }
    if (before != programmes.length || changedActive) {
      _persist();
      notifyListeners();
    }
  }

  void setActiveProgramme(String? id) {
    final next = id != null && programmeById(id) != null ? id : '';
    if (activeProgrammeId == next) return;
    activeProgrammeId = next;
    _persist();
    notifyListeners();
  }

  /// True once a dated programme has run past its final week, or when it was
  /// explicitly finished early. Repeating weekly plans never finish.
  bool programmeIsFinished(Programme programme, {DateTime? now}) {
    if (programme.isMyWeeklyPlan) return false;
    if (programme.completedAt != null) return true;
    if (programme.weeks.isEmpty) return false;
    final start = programme.startDate;
    if (start == null) return false;
    return daysBetween(start, now ?? DateTime.now()) >= programme.weeks.length * 7;
  }

  void finishProgramme(String id, {DateTime? at}) {
    final index = programmes.indexWhere((programme) => programme.id == id);
    if (index < 0 || programmes[index].isMyWeeklyPlan) return;
    programmes[index] = programmes[index].copyWith(completedAt: at ?? DateTime.now());
    _persist();
    notifyListeners();
  }

  void setProgrammeStartDate(String id, DateTime? day) {
    final index = programmes.indexWhere((programme) => programme.id == id);
    if (index < 0) return;
    final normalized = day == null ? null : DateTime(day.year, day.month, day.day);
    programmes[index] = programmes[index].copyWith(
      startDate: normalized,
      clearStartDate: normalized == null,
    );
    _persist();
    notifyListeners();
  }

  ProgrammeCompletion? programmeCompletionFor(
      String programmeId, int weekIndex, int weekday, int slotIndex) {
    return programmeProgress[programmeSlotKey(programmeId, weekIndex, weekday, slotIndex)];
  }

  bool isProgrammeSlotDone(String programmeId, int weekIndex, int weekday, int slotIndex) =>
      programmeCompletionFor(programmeId, weekIndex, weekday, slotIndex) != null;

  /// Marks a slot done. Repeating with the same linked id is idempotent and
  /// returns false; an existing linked completion is not replaced by a manual
  /// mark, while a manual mark can later gain a linked activity.
  bool markProgrammeSlotDone({
    required String programmeId,
    required int weekIndex,
    required int weekday,
    required int slotIndex,
    String? linkedId,
    DateTime? at,
  }) {
    final key = programmeSlotKey(programmeId, weekIndex, weekday, slotIndex);
    final existing = programmeProgress[key];
    if (existing != null) {
      if (existing.linkedId == linkedId) return false;
      if (existing.linkedId != null) return false;
      programmeProgress[key] = ProgrammeCompletion(
        completedAt: existing.completedAt,
        linkedId: linkedId,
      );
    } else {
      programmeProgress[key] = ProgrammeCompletion(
        completedAt: at ?? DateTime.now(),
        linkedId: linkedId,
      );
    }
    _persist();
    notifyListeners();
    return true;
  }

  /// Links a saved run to its scheduled slot. Calling this again for the same
  /// saved run does not duplicate the completion.
  bool linkRunToProgrammeSlot({
    required String programmeId,
    required int weekIndex,
    required int weekday,
    required int slotIndex,
    required String runId,
    DateTime? at,
  }) =>
      markProgrammeSlotDone(
        programmeId: programmeId,
        weekIndex: weekIndex,
        weekday: weekday,
        slotIndex: slotIndex,
        linkedId: runId,
        at: at,
      );

  bool undoProgrammeSlot(String programmeId, int weekIndex, int weekday, int slotIndex) {
    final key = programmeSlotKey(programmeId, weekIndex, weekday, slotIndex);
    if (programmeProgress.remove(key) == null) return false;
    _persist();
    notifyListeners();
    return true;
  }

  /// Clears completion state for a programme without touching activities or
  /// saved runs.
  void clearProgrammeProgress(String programmeId) {
    final prefix = '$programmeId|';
    final keys = [
      for (final key in programmeProgress.keys)
        if (key.startsWith(prefix)) key,
    ];
    if (keys.isEmpty) return;
    for (final key in keys) {
      programmeProgress.remove(key);
    }
    _persist();
    notifyListeners();
  }

  /// True when a slot has no usable reference, or points at a missing run
  /// session/routine. Missing slots stay readable and can still be settled.
  bool isProgrammeSlotMissing(ProgrammeSlot slot) {
    if (!slot.isValid) return true;
    if (slot.isRun) return intervalTemplateById(slot.runSessionId!) == null;
    return routineById(slot.routineId!) == null;
  }

  Programme? existingProgrammeFor(Programme programme) {
    final byId = programmeById(programme.id);
    if (byId != null) return byId;
    final name = programme.name.trim().toLowerCase();
    if (name.isEmpty) return null;
    for (final existing in programmes) {
      if (existing.name.trim().toLowerCase() == name) return existing;
    }
    return null;
  }

  bool ownsProgramme(Programme programme) => existingProgrammeFor(programme) != null;

  IntervalTemplate? _runSessionByRef(String ref) {
    final needle = ref.trim().toLowerCase();
    for (final template in intervalTemplates) {
      if (template.id.toLowerCase() == needle || template.name.trim().toLowerCase() == needle) {
        return template;
      }
    }
    return null;
  }

  Routine? _routineByRef(String ref) {
    final byId = routineById(ref);
    if (byId != null) return byId;
    final needle = ref.trim().toLowerCase();
    for (final routine in routines) {
      if (routine.id.toLowerCase() == needle ||
          routine.name.trim().toLowerCase() == needle ||
          routineTitle(routine).trim().toLowerCase() == needle) {
        return routine;
      }
    }
    return null;
  }

  /// Missing run-session/routine references for preview, including references
  /// provided by the same pack being imported.
  List<String> missingProgrammeReferences(
    Programme programme, {
    Iterable<String> extraRunRefs = const [],
    Iterable<String> extraRoutineRefs = const [],
  }) {
    final runRefs = {
      for (final template in intervalTemplates) ...[
        template.id.trim().toLowerCase(),
        template.name.trim().toLowerCase(),
      ],
      for (final ref in extraRunRefs) ref.trim().toLowerCase(),
    };
    final routineRefs = {
      for (final routine in routines) ...[
        routine.id.trim().toLowerCase(),
        routine.name.trim().toLowerCase(),
        routineTitle(routine).trim().toLowerCase(),
      ],
      for (final ref in extraRoutineRefs) ref.trim().toLowerCase(),
    };
    final missing = <String>[];
    for (final week in programme.weeks) {
      for (final slots in week.days.values) {
        for (final slot in slots) {
          final ref = slot.isRun ? slot.runSessionId : (slot.isStrength ? slot.routineId : null);
          if (ref == null || ref.trim().isEmpty) continue;
          final known = slot.isRun
              ? runRefs.contains(ref.trim().toLowerCase())
              : routineRefs.contains(ref.trim().toLowerCase());
          if (!known && !missing.contains(ref)) missing.add(ref);
        }
      }
    }
    return missing;
  }

  Programme _resolveProgramme(Programme programme, {required String id, required List<String> missing}) {
    final weeks = <ProgrammeWeek>[];
    for (final week in programme.weeks) {
      final days = <int, List<ProgrammeSlot>>{};
      for (final entry in week.days.entries) {
        final slots = <ProgrammeSlot>[];
        for (final slot in entry.value) {
          if (slot.isRun) {
            final ref = slot.runSessionId!;
            final template = _runSessionByRef(ref);
            if (template != null) {
              slots.add(slot.copyWith(runSessionId: template.id, clearRoutine: true));
            } else {
              if (!missing.contains(ref)) missing.add(ref);
              slots.add(slot);
            }
          } else if (slot.isStrength) {
            final ref = slot.routineId!;
            final routine = _routineByRef(ref);
            if (routine != null) {
              slots.add(slot.copyWith(routineId: routine.id, clearRun: true));
            } else {
              if (!missing.contains(ref)) missing.add(ref);
              slots.add(slot);
            }
          } else {
            slots.add(slot);
          }
        }
        days[entry.key] = slots;
      }
      weeks.add(ProgrammeWeek(phase: week.phase, days: days, targetKm: week.targetKm));
    }
    return Programme(
      id: id,
      name: programme.name,
      notes: programme.notes,
      source: programme.source,
      licence: programme.licence,
      weeks: weeks,
      startDate: programme.startDate,
      familyId: programme.familyId,
      goal: programme.goal,
      level: programme.level,
      setup: programme.setup,
      generatedAt: programme.generatedAt,
      completedAt: programme.completedAt,
    );
  }

  /// Applies parsed programmes after routines and run sessions have been
  /// imported. Re-importing the same fixture replaces the programme by id or
  /// name instead of duplicating it; unresolved references are reported.
  ({int added, int updated, List<String> missing}) applyProgrammes(List<Programme> list) {
    var added = 0;
    var updated = 0;
    String? firstAdded;
    final missing = <String>[];
    for (final programme in list) {
      final existing = existingProgrammeFor(programme);
      final resolved = _resolveProgramme(
        programme,
        id: existing?.id ?? programme.id,
        missing: missing,
      );
      saveProgramme(resolved);
      if (existing == null) {
        added++;
        firstAdded ??= resolved.id;
      } else {
        updated++;
      }
    }
    if (activeProgrammeId.isEmpty && firstAdded != null) setActiveProgramme(firstAdded);
    return (added: added, updated: updated, missing: missing);
  }

  Programme? _programmeForEdit(String id) => programmeById(id);

  bool _updateProgramme(String id, Programme Function(Programme) change) {
    final index = programmes.indexWhere((programme) => programme.id == id);
    if (index < 0) return false;
    var updated = change(programmes[index]);
    if (updated.id == myWeeklyPlanProgrammeId) {
      updated = updated.copyWith(
        name: updated.name.trim().isEmpty ? t.myWeeklyPlanName : updated.name.trim(),
        clearStartDate: true,
        weeks: updated.weeks.length == 1 ? updated.weeks : (updated.weeks.isEmpty ? const [ProgrammeWeek()] : [updated.weeks.first]),
      );
      _syncLegacyFromMyWeeklyPlan(updated);
    }
    programmes[index] = updated;
    _persist();
    notifyListeners();
    return true;
  }

  Programme createBlankProgramme({String? name, DateTime? startDate}) {
    final id = newProgrammeId();
    final day = startDate ?? DateTime.now();
    final programme = Programme(
      id: id,
      name: (name ?? t.programmeNewName).trim().isEmpty ? t.programmeNewName : (name ?? t.programmeNewName).trim(),
      startDate: DateTime(day.year, day.month, day.day),
      weeks: const [ProgrammeWeek(phase: 'Base', days: {})],
    );
    programmes.add(programme);
    _persist();
    notifyListeners();
    return programme;
  }

  void openProgrammeEditor(String id) {
    if (programmeById(id) == null) return;
    editingProgrammeId = id;
    pushRoute('programme-edit');
  }

  void closeProgrammeEditor() {
    editingProgrammeId = null;
    popRoute(fallback: 'programmes');
  }

  bool renameProgramme(String id, String name) {
    final next = name.trim();
    if (next.isEmpty) return false;
    return _updateProgramme(id, (programme) => programme.copyWith(name: next));
  }

  bool setProgrammeNotes(String id, String notes) =>
      _updateProgramme(id, (programme) => programme.copyWith(notes: notes));

  ProgrammeWeek _weekWithSlots(ProgrammeWeek week, int weekday, List<ProgrammeSlot> slots) {
    final days = <int, List<ProgrammeSlot>>{
      for (final entry in week.days.entries) entry.key: List<ProgrammeSlot>.of(entry.value),
    };
    if (slots.isEmpty) {
      days.remove(weekday);
    } else {
      days[weekday] = slots;
    }
    return week.copyWith(days: days);
  }

  bool addProgrammeWeek(String id, {String phase = ''}) {
    final programme = _programmeForEdit(id);
    if (programme == null || programme.isMyWeeklyPlan) return false;
    return _updateProgramme(
      id,
      (programme) => programme.copyWith(weeks: [...programme.weeks, ProgrammeWeek(phase: phase)]),
    );
  }

  bool duplicateProgrammeWeek(String id, int weekIndex) {
    final programme = _programmeForEdit(id);
    if (programme == null || programme.isMyWeeklyPlan || weekIndex < 0 || weekIndex >= programme.weeks.length) {
      return false;
    }
    final source = programme.weeks[weekIndex];
    final copy = ProgrammeWeek(
      phase: source.phase,
      targetKm: source.targetKm,
      days: {
        for (final entry in source.days.entries)
          entry.key: [
            for (final slot in entry.value)
              slot.copyWith(
                plannedOverrides: {
                  for (final override in slot.plannedOverrides.entries) override.key: [...override.value],
                },
                manualTargets: {...slot.manualTargets},
              ),
          ],
      },
    );
    return _updateProgramme(id, (programme) {
      final weeks = [...programme.weeks]..insert(weekIndex + 1, copy);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool deleteProgrammeWeek(String id, int weekIndex) {
    final programme = _programmeForEdit(id);
    if (programme == null || programme.isMyWeeklyPlan || programme.weeks.length <= 1) return false;
    if (weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    return _updateProgramme(id, (programme) {
      final weeks = [...programme.weeks]..removeAt(weekIndex);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool setProgrammeWeekPhase(String id, int weekIndex, String phase) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    return _updateProgramme(id, (programme) {
      final weeks = [...programme.weeks];
      weeks[weekIndex] = weeks[weekIndex].copyWith(phase: phase.trim());
      return programme.copyWith(weeks: weeks);
    });
  }

  bool moveProgrammeWeek(String id, int from, int to) {
    final programme = _programmeForEdit(id);
    if (programme == null || programme.isMyWeeklyPlan) return false;
    if (from < 0 || from >= programme.weeks.length || to < 0 || to >= programme.weeks.length) return false;
    if (from == to) return false;
    return _updateProgramme(id, (programme) {
      final weeks = [...programme.weeks];
      final week = weeks.removeAt(from);
      weeks.insert(to, week);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool addProgrammeSlot(String id, int weekIndex, int weekday, ProgrammeSlot slot, {int? index}) {
    if (weekday < 1 || weekday > 7) return false;
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    return _updateProgramme(id, (programme) {
      final week = programme.weeks[weekIndex];
      final slots = [...week.slotsOn(weekday)];
      if (index == null || index < 0 || index > slots.length) {
        slots.add(slot);
      } else {
        slots.insert(index, slot);
      }
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool removeProgrammeSlot(String id, int weekIndex, int weekday, int slotIndex) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    return _updateProgramme(id, (programme) {
      slots.removeAt(slotIndex);
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool moveProgrammeSlot(String id, int weekIndex, int weekday, int from, int to) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (from < 0 || from >= slots.length || to < 0 || to >= slots.length || from == to) return false;
    return _updateProgramme(id, (programme) {
      final slot = slots.removeAt(from);
      slots.insert(to, slot);
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool assignProgrammeSlotRoutine(
    String id,
    int weekIndex,
    int weekday,
    int slotIndex,
    String routineId, {
    String? label,
  }) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    return _updateProgramme(id, (programme) {
      final old = slots[slotIndex];
      slots[slotIndex] = ProgrammeSlot.routine(routineId, label: label ?? old.label);
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool assignProgrammeSlotRunSession(
    String id,
    int weekIndex,
    int weekday,
    int slotIndex,
    String runSessionId, {
    String? label,
  }) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    return _updateProgramme(id, (programme) {
      final old = slots[slotIndex];
      slots[slotIndex] = ProgrammeSlot.run(runSessionId, label: label ?? old.label);
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool setProgrammeSlotLabel(String id, int weekIndex, int weekday, int slotIndex, String label) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    return _updateProgramme(id, (programme) {
      slots[slotIndex] = slots[slotIndex].copyWith(label: label.trim());
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool setProgrammeSlotPlanned(
    String id,
    int weekIndex,
    int weekday,
    int slotIndex,
    String exerciseId,
    List<PlannedSet> sets, {
    bool manual = true,
  }) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    if (exerciseId.trim().isEmpty) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    return _updateProgramme(id, (programme) {
      final old = slots[slotIndex];
      final overrides = {
        for (final entry in old.plannedOverrides.entries) entry.key: [...entry.value],
      };
      final manualTargets = {...old.manualTargets};
      if (sets.isEmpty) {
        overrides.remove(exerciseId);
        manualTargets.remove(exerciseId);
      } else {
        overrides[exerciseId] = [...sets];
        if (manual) {
          manualTargets.add(exerciseId);
        } else {
          manualTargets.remove(exerciseId);
        }
      }
      slots[slotIndex] = old.copyWith(plannedOverrides: overrides, manualTargets: manualTargets);
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool setProgrammeSlotTargets(
    String id,
    int weekIndex,
    int weekday,
    int slotIndex,
    Map<String, List<PlannedSet>> overrides, {
    Set<String> manualTargets = const {},
  }) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    return _updateProgramme(id, (programme) {
      final clean = <String, List<PlannedSet>>{
        for (final entry in overrides.entries)
          if (entry.key.trim().isNotEmpty && entry.value.isNotEmpty) entry.key: [...entry.value],
      };
      slots[slotIndex] = slots[slotIndex].copyWith(
        plannedOverrides: clean,
        manualTargets: {...manualTargets.where((id) => clean.containsKey(id))},
      );
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  bool clearProgrammeSlotTargets(String id, int weekIndex, int weekday, int slotIndex) =>
      setProgrammeSlotTargets(id, weekIndex, weekday, slotIndex, const {});

  bool clearProgrammeSlotManualTarget(String id, int weekIndex, int weekday, int slotIndex, String exerciseId) {
    final programme = _programmeForEdit(id);
    if (programme == null || weekIndex < 0 || weekIndex >= programme.weeks.length) return false;
    final week = programme.weeks[weekIndex];
    final slots = [...week.slotsOn(weekday)];
    if (slotIndex < 0 || slotIndex >= slots.length) return false;
    final old = slots[slotIndex];
    if (!old.manualTargets.contains(exerciseId)) return false;
    return _updateProgramme(id, (programme) {
      slots[slotIndex] = old.copyWith(manualTargets: {...old.manualTargets}..remove(exerciseId));
      final weeks = [...programme.weeks];
      weeks[weekIndex] = _weekWithSlots(week, weekday, slots);
      return programme.copyWith(weeks: weeks);
    });
  }

  Map<String, dynamic>? programmeAdaptiveState(String programmeId) => programmeAdaptive[programmeId];

  void setProgrammeAdaptiveState(String programmeId, Map<String, dynamic>? state) {
    if (programmeId.isEmpty) return;
    if (state == null || state.isEmpty) {
      if (programmeAdaptive.remove(programmeId) == null) return;
    } else {
      programmeAdaptive[programmeId] = Map<String, dynamic>.from(state);
    }
    _persist();
    notifyListeners();
  }

  ProgrammeWeek _legacyWeeklyPlanWeek() {
    final days = <int, List<ProgrammeSlot>>{};
    for (var day = 1; day <= 7; day++) {
      final main = weeklyPlan[day];
      final ids = <String>[
        if (main != null && main.isNotEmpty) main,
        ...?planExtras[day]?.where((id) => id.isNotEmpty),
      ];
      final seen = <String>{};
      final slots = <ProgrammeSlot>[];
      for (final id in ids) {
        if (seen.add(id)) slots.add(ProgrammeSlot.routine(id));
      }
      if (slots.isNotEmpty) days[day] = slots;
    }
    return ProgrammeWeek(days: days);
  }

  bool get _hasLegacyWeeklyAssignments =>
      weeklyPlan.values.any((id) => id.isNotEmpty) ||
      planExtras.values.any((ids) => ids.any((id) => id.isNotEmpty));

  void _syncLegacyFromMyWeeklyPlan(Programme programme) {
    weeklyPlan.clear();
    planExtras.clear();
    final week = programme.weeks.isEmpty ? const ProgrammeWeek() : programme.weeks.first;
    for (var day = 1; day <= 7; day++) {
      final ids = <String>[];
      for (final slot in week.slotsOn(day)) {
        final id = slot.isStrength ? slot.routineId : null;
        if (id != null && id.isNotEmpty && !ids.contains(id)) ids.add(id);
      }
      if (ids.isEmpty) continue;
      weeklyPlan[day] = ids.first;
      if (ids.length > 1) {
        planExtras[day] = ids.sublist(1);
        multiPlan = true;
      }
    }
    _weeklyPlanMigrated = true;
  }

  void _syncMyWeeklyPlanFromLegacy() {
    final week = _legacyWeeklyPlanWeek();
    final existing = programmeById(myWeeklyPlanProgrammeId);
    if (existing == null && week.days.isEmpty) return;
    final base = existing ?? Programme(id: myWeeklyPlanProgrammeId, name: t.myWeeklyPlanName);
    final updated = base.copyWith(
      name: base.name.trim().isEmpty ? t.myWeeklyPlanName : base.name.trim(),
      clearStartDate: true,
      weeks: [week],
    );
    final index = programmes.indexWhere((programme) => programme.id == myWeeklyPlanProgrammeId);
    if (index < 0) {
      programmes.add(updated);
    } else {
      programmes[index] = updated;
    }
    _weeklyPlanMigrated = true;
    if (activeProgrammeId.isEmpty) activeProgrammeId = myWeeklyPlanProgrammeId;
  }

  /// Runs once after loading/restoring: legacy weekday assignments become the
  /// built-in undated My weekly plan, and existing saved programmes without a
  /// legacy plan mirror back to the weekday storage for existing screens.
  void reconcileWeeklyPlanProgramme() {
    final existing = programmeById(myWeeklyPlanProgrammeId);
    final hasLegacy = _hasLegacyWeeklyAssignments;
    final wasMigrated = _weeklyPlanMigrated;
    if (hasLegacy) {
      final week = _legacyWeeklyPlanWeek();
      final base = existing ?? Programme(id: myWeeklyPlanProgrammeId, name: t.myWeeklyPlanName);
      final updated = base.copyWith(
        name: base.name.trim().isEmpty ? t.myWeeklyPlanName : base.name.trim(),
        clearStartDate: true,
        weeks: [week],
      );
      final index = programmes.indexWhere((programme) => programme.id == myWeeklyPlanProgrammeId);
      if (index < 0) {
        programmes.add(updated);
      } else {
        programmes[index] = updated;
      }
      if (!wasMigrated && activeProgrammeId.isEmpty) {
        activeProgrammeId = myWeeklyPlanProgrammeId;
      }
      _weeklyPlanMigrated = true;
    } else if (existing != null) {
      _syncLegacyFromMyWeeklyPlan(existing);
    } else {
      _weeklyPlanMigrated = true;
    }
  }

  /// Export programme slots with routine references written as routine names,
  /// so the pack can round-trip to another phone where routine ids differ.
  Map<String, dynamic> programmeExportJson(Programme programme) {
    final base = programme.toJson();
    base['weeks'] = [
      for (final week in programme.weeks)
        {
          if (week.phase.trim().isNotEmpty) 'phase': week.phase.trim(),
          if (week.targetKm != null) 'targetKm': week.targetKm,
          'days': {
            for (final entry in week.days.entries)
              '${entry.key}': [
                for (final slot in entry.value)
                  if (slot.isStrength && routineById(slot.routineId!) != null)
                    {
                      ...slot.toJson()..remove('routineId'),
                      'routine': routineTitle(routineById(slot.routineId!)!),
                    }
                  else
                    slot.toJson(),
              ],
          },
        },
    ];
    return base;
  }

  Map<String, dynamic> programmeJson() {
    if (_hasLegacyWeeklyAssignments) _syncMyWeeklyPlanFromLegacy();
    return {
      if (programmes.isNotEmpty ||
          programmeProgress.isNotEmpty ||
          programmeAdaptive.isNotEmpty ||
          _weeklyPlanMigrated)
        'programmeSchema': programmeSchemaVersion,
      if (programmes.isNotEmpty) 'programmes': [for (final p in programmes) p.toJson()],
      if (activeProgrammeId.isNotEmpty) 'activeProgramme': activeProgrammeId,
      if (programmeProgress.isNotEmpty)
        'programmeProgress': {
          for (final entry in programmeProgress.entries) entry.key: entry.value.toJson(),
        },
      if (programmeAdaptive.isNotEmpty) 'programmeAdaptive': programmeAdaptive,
      if (_weeklyPlanMigrated) 'weeklyPlanMigrated': true,
    };
  }

  void _loadProgrammes(Map<dynamic, dynamic> data) {
    programmes.clear();
    activeProgrammeId = '';
    programmeProgress.clear();
    programmeAdaptive.clear();
    _weeklyPlanMigrated = data['weeklyPlanMigrated'] == true;
    final rawList = data['programmes'];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is! Map) continue;
        try {
          final programme = Programme.fromJson(entry.cast<String, dynamic>());
          if (programme.id.isNotEmpty) programmes.add(programme);
        } catch (_) {
          continue;
        }
      }
    }
    final active = data['activeProgramme'];
    if (active is String && active.isNotEmpty) {
      activeProgrammeId = active;
    }
    if (activeProgrammeId.isNotEmpty && programmeById(activeProgrammeId) == null) {
      activeProgrammeId = '';
    }
    final rawProgress = data['programmeProgress'];
    if (rawProgress is Map) {
      for (final entry in rawProgress.entries) {
        final key = entry.key.toString();
        if (entry.value is! Map) continue;
        try {
          programmeProgress[key] =
              ProgrammeCompletion.fromJson((entry.value as Map).cast<String, dynamic>());
        } catch (_) {
          continue;
        }
      }
    }
    final rawAdaptive = data['programmeAdaptive'];
    if (rawAdaptive is Map) {
      for (final entry in rawAdaptive.entries) {
        if (entry.value is! Map) continue;
        programmeAdaptive[entry.key.toString()] =
            (entry.value as Map).map((k, v) => MapEntry(k.toString(), v));
      }
    }
  }

  void _clearProgrammes() {
    programmes.clear();
    activeProgrammeId = '';
    programmeProgress.clear();
    programmeAdaptive.clear();
    _weeklyPlanMigrated = false;
  }
}

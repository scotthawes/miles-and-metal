part of 'fit_state.dart';

mixin ProgrammeState on FitCore, IntervalState, RoutinesState {
  static const programmeSchemaVersion = 1;

  final List<Programme> programmes = [];
  String activeProgrammeId = '';
  final Map<String, ProgrammeCompletion> programmeProgress = {};

  Programme? get activeProgramme => activeProgrammeId.isEmpty ? null : programmeById(activeProgrammeId);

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
    if (programme == null || programme.weeks.isEmpty) return null;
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
    final copy = programme.copyWith(name: programme.name.trim());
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
    final changedActive = activeProgrammeId == id;
    if (changedActive) activeProgrammeId = '';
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
              slots.add(ProgrammeSlot.run(template.id, label: slot.label));
            } else {
              if (!missing.contains(ref)) missing.add(ref);
              slots.add(slot);
            }
          } else if (slot.isStrength) {
            final ref = slot.routineId!;
            final routine = _routineByRef(ref);
            if (routine != null) {
              slots.add(ProgrammeSlot.routine(routine.id, label: slot.label));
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
      weeks.add(ProgrammeWeek(phase: week.phase, days: days));
    }
    return Programme(
      id: id,
      name: programme.name,
      notes: programme.notes,
      source: programme.source,
      licence: programme.licence,
      weeks: weeks,
      startDate: programme.startDate,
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

  /// Export programme slots with routine references written as routine names,
  /// so the pack can round-trip to another phone where routine ids differ.
  Map<String, dynamic> programmeExportJson(Programme programme) {
    final base = programme.toJson();
    base['weeks'] = [
      for (final week in programme.weeks)
        {
          if (week.phase.trim().isNotEmpty) 'phase': week.phase.trim(),
          'days': {
            for (final entry in week.days.entries)
              '${entry.key}': [
                for (final slot in entry.value)
                  if (slot.isStrength && routineById(slot.routineId!) != null)
                    {
                      'routine': routineTitle(routineById(slot.routineId!)!),
                      if (slot.label.trim().isNotEmpty) 'label': slot.label.trim(),
                    }
                  else
                    slot.toJson(),
              ],
          },
        },
    ];
    return base;
  }

  Map<String, dynamic> programmeJson() => {
        if (programmes.isNotEmpty || programmeProgress.isNotEmpty)
          'programmeSchema': programmeSchemaVersion,
        if (programmes.isNotEmpty) 'programmes': [for (final p in programmes) p.toJson()],
        if (activeProgrammeId.isNotEmpty) 'activeProgramme': activeProgrammeId,
        if (programmeProgress.isNotEmpty)
          'programmeProgress': {
            for (final entry in programmeProgress.entries) entry.key: entry.value.toJson(),
          },
      };

  void _loadProgrammes(Map<dynamic, dynamic> data) {
    programmes.clear();
    activeProgrammeId = '';
    programmeProgress.clear();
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
  }

  void _clearProgrammes() {
    programmes.clear();
    activeProgrammeId = '';
    programmeProgress.clear();
  }
}

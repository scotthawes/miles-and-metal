part of 'fit_state.dart';

mixin ProgrammeState on FitCore, IntervalState, RoutinesState {
  static const programmeSchemaVersion = 1;

  final List<Programme> programmes = [];
  String activeProgrammeId = '';
  final Map<String, ProgrammeCompletion> programmeProgress = {};

  Programme? get activeProgramme => activeProgrammeId.isEmpty ? null : programmeById(activeProgrammeId);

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

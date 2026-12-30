import 'dart:convert';

import 'programme_model.dart';

List<Programme> parseProgrammes(String raw) {
  final data = _decode(raw);
  if (data is! Map) return const [];
  final list = _programmeList(data);
  if (list == null) return const [];
  final out = <Programme>[];
  final usedIds = <String>{};
  var n = 0;
  for (final entry in list) {
    if (entry is! Map) continue;
    n++;
    try {
      final map = entry.cast<Object?, Object?>();
      final name = _string(_value(map, const ['name', 'title', 'nombre']));
      final id = _string(_value(map, const ['id']));
      final weeks = _weeks(_value(map, const ['weeks', 'semanas']));
      if (weeks.isEmpty) continue;
      final note = _string(_value(map, const ['notes', 'note', 'notas']));
      final source = _nullable(_value(map, const ['source', 'fuente']));
      final licence = _nullable(_value(map, const ['licence', 'license', 'licencia']));
      final setupRaw = _value(map, const ['setup']);
      final familyId = _string(_value(map, const ['familyid', 'family']));
      final goal = _string(_value(map, const ['goal']));
      final level = _string(_value(map, const ['level']));
      final generatedRaw = _value(map, const ['generatedat', 'generated']);
      // Generated ids must not collide: two same-named programmes in one
      // payload would otherwise share a slug and overwrite each other on save.
      var programmeId = id;
      if (programmeId.isEmpty) {
        programmeId = 'programme-${_slug(name.isEmpty ? '$n' : name)}';
        var suffix = 2;
        while (!usedIds.add(programmeId)) {
          programmeId = 'programme-${_slug(name.isEmpty ? '$n' : name)}-$suffix';
          suffix++;
        }
      } else {
        usedIds.add(programmeId);
      }
      out.add(Programme(
        id: programmeId,
        name: name.isEmpty ? 'Programme $n' : name,
        notes: note,
        source: source,
        licence: licence,
        weeks: weeks,
        startDate: programmeParseDay(_value(map, const ['startdate', 'start'])),
        familyId: familyId,
        goal: goal,
        level: level,
        setup: setupRaw is Map
            ? <String, dynamic>{for (final e in setupRaw.entries) e.key.toString(): e.value}
            : const {},
        generatedAt: generatedRaw is String ? DateTime.tryParse(generatedRaw) : null,
      ));
    } catch (_) {
      continue;
    }
  }
  return out;
}

List<ProgrammeWeek> _weeks(Object? raw) {
  if (raw is! List) return const [];
  final out = <ProgrammeWeek>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final map = entry.cast<Object?, Object?>();
    final phase = _string(_value(map, const ['phase', 'fase', 'name', 'title']));
    final days = _days(_value(map, const ['days', 'dias']));
    if (days.isEmpty) continue;
    final targetRaw = _value(map, const ['targetkm', 'km']);
    out.add(ProgrammeWeek(
      phase: phase,
      days: days,
      targetKm: targetRaw is num ? targetRaw.toDouble() : null,
    ));
  }
  return out;
}

Map<int, List<ProgrammeSlot>> _days(Object? raw) {
  final out = <int, List<ProgrammeSlot>>{};
  void addDay(Object? key, Object? value) {
    final weekday = _weekday(key?.toString() ?? '');
    if (weekday == null) return;
    final slots = _slots(value);
    if (slots.isNotEmpty) out[weekday] = [...?out[weekday], ...slots];
  }

  if (raw is Map) {
    for (final entry in raw.entries) {
      addDay(entry.key, entry.value);
    }
  } else if (raw is List) {
    for (final entry in raw) {
      if (entry is! Map) continue;
      final map = entry.cast<Object?, Object?>();
      addDay(
        _value(map, const ['day', 'weekday', 'dia']),
        _value(map, const ['slots', 'sessions', 'workouts', 'sesiones', 'routines', 'ejercicios']),
      );
    }
  }
  return out;
}

List<ProgrammeSlot> _slots(Object? raw) {
  if (raw is Map) return _slots([raw]);
  if (raw is! List) return const [];
  final out = <ProgrammeSlot>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final map = entry.cast<Object?, Object?>();
    final label = _string(_value(map, const ['label', 'name', 'title', 'note', 'nota']));
    final runRef = _string(
        _value(map, const ['runsessionid', 'run', 'runsession', 'session', 'sessionid']));
    final parsed = ProgrammeSlot.fromJson(
        {for (final e in map.entries) e.key.toString(): e.value});
    if (runRef.isNotEmpty) {
      out.add(ProgrammeSlot(
        runSessionId: runRef,
        label: label,
        plannedOverrides: parsed.plannedOverrides,
        manualTargets: parsed.manualTargets,
      ));
      continue;
    }
    final routineRef = _string(
        _value(map, const ['routineid', 'routine', 'routinename', 'routineref', 'strength']));
    if (routineRef.isNotEmpty) {
      out.add(ProgrammeSlot(
        routineId: routineRef,
        label: label,
        plannedOverrides: parsed.plannedOverrides,
        manualTargets: parsed.manualTargets,
      ));
    }
  }
  return out;
}

List<Object?>? _programmeList(Map<Object?, Object?> data) {
  for (final entry in data.entries) {
    final key = _norm(entry.key);
    if (key != 'programmes' && key != 'programs' && key != 'programas') continue;
    if (entry.value is List) return entry.value as List;
  }
  return null;
}

int? _weekday(String raw) {
  final k = raw
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâä]'), 'a')
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[íìîï]'), 'i')
      .replaceAll(RegExp(r'[óòôö]'), 'o')
      .replaceAll(RegExp(r'[úùûü]'), 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
  final n = int.tryParse(k);
  if (n != null && n >= 1 && n <= 7) return n;
  for (final entry in _weekdayNames.entries) {
    if (entry.value.contains(k) || (k.length >= 3 && entry.value.any((name) => name.startsWith(k)))) {
      return entry.key;
    }
  }
  return null;
}

const _weekdayNames = {
  1: ['monday', 'mon', 'lunes', 'lun', 'segunda', 'lunedi', 'montag', 'mo'],
  2: ['tuesday', 'tue', 'tues', 'martes', 'mar', 'terca', 'martedi', 'dienstag', 'di'],
  3: ['wednesday', 'wed', 'miercoles', 'mie', 'quarta', 'mercoledi', 'mittwoch', 'mi'],
  4: ['thursday', 'thu', 'thur', 'thurs', 'jueves', 'jue', 'quinta', 'giovedi', 'donnerstag', 'do'],
  5: ['friday', 'fri', 'viernes', 'vie', 'sexta', 'venerdi', 'freitag', 'fr'],
  6: ['saturday', 'sat', 'sabado', 'sab', 'sabato', 'samstag', 'sa'],
  7: ['sunday', 'sun', 'domingo', 'dom', 'domenica', 'sonntag', 'so'],
};

String _norm(Object? key) => key.toString().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

Object? _value(Map<Object?, Object?> map, List<String> keys) {
  for (final key in keys) {
    for (final entry in map.entries) {
      if (_norm(entry.key) == key) return entry.value;
    }
  }
  return null;
}

String _string(Object? value) {
  if (value is String) return value.trim();
  if (value is num) return '$value';
  return '';
}

String? _nullable(Object? value) {
  final text = _string(value);
  return text.isEmpty ? null : text;
}

String _slug(String text) {
  final slug = text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'x' : slug;
}

Object? _decode(String raw) {
  for (final text in _candidates(raw)) {
    try {
      final data = jsonDecode(text);
      if (data is Map) return data;
    } catch (_) {
      continue;
    }
  }
  return null;
}

List<String> _candidates(String raw) {
  final text = raw.trim();
  final out = [text];
  final fenced = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(text);
  if (fenced != null) out.add(fenced.group(1)!.trim());
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start >= 0 && end > start) out.add(text.substring(start, end + 1));
  return out;
}

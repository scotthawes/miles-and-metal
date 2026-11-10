import 'dart:convert';

import 'interval_model.dart';

List<IntervalTemplate> parseIntervalTemplates(String raw) {
  final data = _decode(raw);
  if (data is! Map) return const [];
  final list = _list(data);
  if (list == null) return const [];
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final out = <IntervalTemplate>[];
  for (var i = 0; i < list.length; i++) {
    final entry = list[i];
    if (entry is! Map) continue;
    try {
      final map = <String, dynamic>{...entry.cast<String, dynamic>()};
      final id = map['id'];
      map['id'] = id is String && id.isNotEmpty ? id : 'import-$stamp-$i';
      final template = IntervalTemplate.fromJson(map);
      if (template.isValid) out.add(template);
    } catch (_) {
      continue;
    }
  }
  return out;
}

List<Object?>? _list(Map<Object?, Object?> data) {
  for (final entry in data.entries) {
    final key = entry.key.toString().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (key != 'intervaltemplates' && key != 'intervals') continue;
    if (entry.value is List) return entry.value as List;
  }
  return null;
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

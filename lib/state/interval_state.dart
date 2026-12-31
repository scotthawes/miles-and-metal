part of 'fit_state.dart';

mixin IntervalState on FitCore {
  final List<IntervalTemplate> intervalTemplates = [];

  IntervalTemplate? intervalTemplateById(String id) {
    for (final template in intervalTemplates) {
      if (template.id == id) return template;
    }
    return null;
  }

  String newIntervalTemplateId() {
    var id = 'i${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    while (intervalTemplateById(id) != null) {
      id = '${id}x';
    }
    return id;
  }

  void saveIntervalTemplate(IntervalTemplate template) {
    final copy = template.copyWith(name: template.name.trim());
    final index = intervalTemplates.indexWhere((existing) => existing.id == copy.id);
    if (index < 0) {
      intervalTemplates.add(copy);
    } else {
      intervalTemplates[index] = copy;
    }
    _persist();
    notifyListeners();
  }

  void deleteIntervalTemplate(String id) {
    intervalTemplates.removeWhere((template) => template.id == id);
    _persist();
    notifyListeners();
  }

  void _loadIntervalTemplates(Object? raw) {
    intervalTemplates
      ..clear()
      // Salvage per entry, and drop duplicate ids (first wins, matching
      // intervalTemplateById/saveIntervalTemplate semantics): a duplicated
      // entry would otherwise persist stale forever alongside the live one.
      ..addAll(_dedupById(salvageListOf(raw, IntervalTemplate.fromJson)));
  }

  static List<IntervalTemplate> _dedupById(List<IntervalTemplate> templates) {
    final seen = <String>{};
    return [for (final t in templates) if (seen.add(t.id)) t];
  }

  List<Map<String, dynamic>> intervalTemplatesJson() =>
      [for (final template in intervalTemplates) template.toJson()];
}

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
      ..addAll([
        for (final entry in raw as List? ?? const [])
          if (entry is Map) IntervalTemplate.fromJson(entry.cast<String, dynamic>()),
      ]);
  }

  List<Map<String, dynamic>> intervalTemplatesJson() =>
      [for (final template in intervalTemplates) template.toJson()];
}

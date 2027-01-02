part of 'fit_state.dart';

mixin ShoeState on FitCore {
  final List<RunningShoe> shoes = [];

  List<RunningShoe> get activeShoes => [
    for (final shoe in shoes)
      if (!shoe.retired) shoe,
  ];

  RunningShoe? shoeById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final shoe in shoes) {
      if (shoe.id == id) return shoe;
    }
    return null;
  }

  String? get defaultShoeId {
    if (shoes.isEmpty) return null;
    final mileage = shoeMileageById(TrainingLog.instance.runs);
    RunningShoe? latest;
    DateTime? latestAt;
    for (final shoe in activeShoes) {
      final at = mileage[shoe.id]?.lastRun;
      if (at != null && (latestAt == null || at.isAfter(latestAt))) {
        latest = shoe;
        latestAt = at;
      }
    }
    return (latest ?? activeShoes.firstOrNull)?.id;
  }

  ShoeMileage shoeMileageOf(String shoeId) =>
      shoeMileageFor(shoeId, TrainingLog.instance.runs);

  bool shoePastRetirement(RunningShoe shoe) =>
      shoe.retireM != null && shoeMileageOf(shoe.id).distanceM >= shoe.retireM!;

  String addShoe(String name) {
    var id = 'shoe${DateTime.now().microsecondsSinceEpoch}';
    while (shoes.any((s) => s.id == id)) {
      id = '${id}x';
    }
    final clean = name.trim();
    if (clean.isEmpty) return '';
    shoes.add(RunningShoe(id: id, name: clean));
    _persist();
    notifyListeners();
    return id;
  }

  void renameShoe(String id, String name) {
    final i = shoes.indexWhere((s) => s.id == id);
    final clean = name.trim();
    if (i < 0 || clean.isEmpty) return;
    shoes[i] = shoes[i].copyWith(name: clean);
    _persist();
    notifyListeners();
  }

  void setShoeRetired(String id, bool retired) {
    final i = shoes.indexWhere((s) => s.id == id);
    if (i < 0 || shoes[i].retired == retired) return;
    shoes[i] = shoes[i].copyWith(retired: retired);
    _persist();
    notifyListeners();
  }

  void setShoeRetireKm(String id, double? km) {
    final i = shoes.indexWhere((s) => s.id == id);
    if (i < 0) return;
    final metres = km == null || km <= 0 ? null : (km * 1000).round();
    shoes[i] = metres == null
        ? shoes[i].copyWith(clearRetireM: true)
        : shoes[i].copyWith(retireM: metres);
    _persist();
    notifyListeners();
  }

  VoidCallback? removeShoe(String id) {
    final i = shoes.indexWhere((s) => s.id == id);
    if (i < 0) return null;
    final gone = shoes.removeAt(i);
    _persist();
    notifyListeners();
    return () {
      shoes.insert(i.clamp(0, shoes.length), gone);
      _persist();
      notifyListeners();
    };
  }

  void goShoes() => pushRoute('shoes');

  void backFromShoes() => popRoute(fallback: 'settings');

  void _loadShoes(Map<String, dynamic> data) {
    shoes.clear();
    final raw = data['shoes'];
    if (raw is List) {
      shoes.addAll(
        salvageListOf(
          raw,
          RunningShoe.fromJson,
        ).where((s) => s.id.isNotEmpty && s.name.isNotEmpty),
      );
    }
  }
}

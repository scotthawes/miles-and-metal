class GeoFix {
  const GeoFix({
    required this.lat,
    required this.lon,
    required this.ms,
    this.eleM,
    this.accuracyM = 0,
    this.speedMps,
  });

  final double lat;
  final double lon;
  final int ms;
  final double? eleM;
  final double accuracyM;
  final double? speedMps;

  GeoFix shifted({required double lat, required double lon, required int ms}) =>
      GeoFix(lat: lat, lon: lon, ms: ms, eleM: eleM, accuracyM: accuracyM, speedMps: speedMps);
}

abstract class LocationSource {
  Stream<GeoFix> get fixes;

  Future<void> start();

  Future<void> stop();

  void setInterval(Duration interval);

  bool get denied => false;
}

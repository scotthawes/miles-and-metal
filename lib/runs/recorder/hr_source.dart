import '../model/run_session.dart';

enum HrLinkState { off, searching, connected, reconnecting, failed }

class HrDevice {
  const HrDevice({required this.id, required this.name, this.battery});

  final String id;
  final String name;
  final int? battery;

  Map<String, Object?> toJson() => {'id': id, 'name': name, if (battery != null) 'battery': battery};

  factory HrDevice.fromJson(Map<String, Object?> json) => HrDevice(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    battery: (json['battery'] as num?)?.toInt(),
  );
}

abstract class HrTransport {
  Stream<HrSample> get samples;

  Stream<Object> get drops;

  Stream<HrDevice> get found;

  Future<void> startScan();

  Future<void> stopScan();

  Future<HrDevice?> connect({String? deviceId});

  Future<void> disconnect();
}

abstract class HrSource {
  Stream<HrSample> get samples;

  Stream<HrLinkState> get states;

  HrLinkState get state;

  HrDevice? get device;

  Future<bool> connect();

  Future<void> disconnect();
}

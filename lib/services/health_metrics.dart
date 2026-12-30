import 'dart:io';

import 'package:flutter/services.dart';

enum HealthGroup { heart, vitals, sleep, activity }

enum HealthMetric {
  restingHr(HealthGroup.heart),
  heartRate(HealthGroup.heart),
  hrv(HealthGroup.heart),
  spo2(HealthGroup.vitals),
  respiration(HealthGroup.vitals),
  bloodPressure(HealthGroup.vitals),
  temperature(HealthGroup.vitals),
  sleep(HealthGroup.sleep),
  distance(HealthGroup.activity),
  floors(HealthGroup.activity),
  elevation(HealthGroup.activity),
  activeKcal(HealthGroup.activity);

  const HealthMetric(this.group);

  final HealthGroup group;

  bool get daily => switch (this) {
        restingHr || heartRate || distance || floors || elevation || activeKcal => true,
        _ => false,
      };

  bool get summed => switch (this) {
        sleep || distance || floors || elevation || activeKcal => true,
        _ => false,
      };
}

class HealthMetrics {
  const HealthMetrics._();

  static const _channel = MethodChannel('gymmane/health');

  static Future<Set<HealthMetric>> granted() async {
    if (!Platform.isAndroid) return {};
    try {
      final keys = await _channel.invokeListMethod<String>('metricsGranted') ?? const [];
      final byName = HealthMetric.values.asNameMap();
      return {for (final k in keys) ?byName[k]};
    } on PlatformException {
      return {};
    } on MissingPluginException {
      return {};
    }
  }

  static Future<bool> request(Iterable<HealthMetric> metrics) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestMetrics', {
            'metrics': [for (final m in metrics) m.name],
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<Set<String>> grantedKeys() async {
    if (!Platform.isAndroid) return {};
    try {
      return {...?await _channel.invokeListMethod<String>('metricsGranted')};
    } on PlatformException {
      return {};
    } on MissingPluginException {
      return {};
    }
  }

  static Future<bool> requestKeys(List<String> keys) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestMetrics', {'metrics': keys}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> writeWorkout({
    required String id,
    required DateTime start,
    required DateTime end,
    required String type,
    required String title,
    String notes = '',
    bool manual = false,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('writeWorkout', {
            'id': id,
            'start': start.millisecondsSinceEpoch,
            'end': end.millisecondsSinceEpoch,
            'type': type,
            'title': title,
            'notes': notes,
            'manual': manual,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> writeRun({
    required String id,
    required DateTime start,
    required DateTime end,
    required String type,
    required String title,
    required double distanceM,
    bool manual = false,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('writeRun', {
            'id': id,
            'start': start.millisecondsSinceEpoch,
            'end': end.millisecondsSinceEpoch,
            'type': type,
            'title': title,
            'distance': distanceM,
            'manual': manual,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> deleteRun(String id) async {
    try {
      return await _channel.invokeMethod<bool>('deleteRun', {'id': id}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> deleteWorkout(String id) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('deleteWorkout', {'id': id}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<List<List<double>>?> read(HealthMetric metric, DateTime from, DateTime to) =>
      readKey(metric.name, from, to);

  static Future<List<List<double>>?> readKey(String key, DateTime from, DateTime to) async {
    if (!Platform.isAndroid) return null;
    try {
      final rows = await _channel.invokeListMethod<Object?>('readMetric', {
        'metric': key,
        'from': from.millisecondsSinceEpoch,
        'to': to.millisecondsSinceEpoch,
      });
      if (rows == null) return null;
      return [
        for (final r in rows)
          if (r is List && r.length >= 2) [for (final v in r) (v as num).toDouble()],
      ];
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Map<String, List<double>> byDay(HealthMetric metric, List<List<double>> rows) {
    if (metric == HealthMetric.sleep) {
      final best = <String, List<double>>{};
      for (final row in rows) {
        if (row.length < 2) continue;
        final end = DateTime.fromMillisecondsSinceEpoch(row[0].round());
        final key = dayKey(end);
        final minutes = row[1];
        final current = best[key];
        if (current == null || minutes > current.first) best[key] = [minutes, row[0]];
      }
      return best;
    }
    final sums = <String, List<double>>{};
    final counts = <String, List<int>>{};
    for (final r in rows) {
      if (r.length < 2) continue;
      final t = DateTime.fromMillisecondsSinceEpoch(r[0].round());
      final key = dayKey(t);
      final values = r.sublist(1);
      final acc = sums.putIfAbsent(key, () => [for (var i = 0; i < values.length; i++) 0.0]);
      final seen = counts.putIfAbsent(key, () => [for (var i = 0; i < values.length; i++) 0]);
      // A later row may carry columns the first row of the day lacked (e.g.
      // a blood-pressure row with only systolic): grow the accumulator and
      // count each column over the rows that actually carry it.
      while (acc.length < values.length) {
        acc.add(0);
        seen.add(0);
      }
      for (var i = 0; i < values.length; i++) {
        acc[i] += values[i];
        seen[i]++;
      }
    }
    if (metric.daily || metric.summed) return sums;
    return {
      for (final e in sums.entries)
        e.key: [for (var i = 0; i < e.value.length; i++) e.value[i] / counts[e.key]![i]],
    };
  }

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

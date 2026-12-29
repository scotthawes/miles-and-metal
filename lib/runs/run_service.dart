import 'package:flutter/services.dart';

class RunService {
  RunService._();

  static const _channel = MethodChannel('gymmane/run');

  static void Function(String action)? onAction;

  static bool _listening = false;

  static Future<void> start({
    required String title,
    required String detail,
    required String pause,
    required String resume,
    required String lap,
    required String stop,
    bool paused = false,
  }) async {
    _listen();
    try {
      await _channel.invokeMethod<void>('start', {
        'title': title,
        'detail': detail,
        'pause': pause,
        'resume': resume,
        'lap': lap,
        'stop': stop,
        'paused': paused,
      });
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  static Future<void> update({required String detail, required bool paused, required String lap}) async {
    try {
      await _channel.invokeMethod<void>('update', {'detail': detail, 'paused': paused, 'lap': lap});
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  static void _listen() {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'action') onAction?.call(call.arguments as String? ?? '');
    });
  }
}

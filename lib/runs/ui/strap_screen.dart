import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../l10n/l10n.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/ui_kit.dart';
import '../model/run_session.dart';
import '../recorder/ble_hr_transport.dart';
import '../recorder/hr_link.dart';
import '../recorder/hr_source.dart';

class StrapScreen extends StatefulWidget {
  const StrapScreen({super.key, this.transport});

  final HrTransport? transport;

  @override
  State<StrapScreen> createState() => _StrapScreenState();
}

class _StrapScreenState extends State<StrapScreen> {
  late final HrTransport _transport = widget.transport ?? BleHrTransport();
  final List<HrDevice> _found = [];
  StreamSubscription<HrDevice>? _foundSub;
  StreamSubscription<HrLinkState>? _stateSub;
  StreamSubscription<HrSample>? _beatSub;
  StreamSubscription<Object>? _dropSub;
  HrLink? _link;
  HrLinkState _state = HrLinkState.off;
  HrDevice? _device;
  int? _bpm;
  bool _scanning = false;
  String? _drop;

  @override
  void initState() {
    super.initState();
    _foundSub = _transport.found.listen(_onFound);
    _dropSub = _transport.drops.listen((reason) {
      if (!mounted || (reason != 'permission' && reason != 'scan')) return;
      setState(() {
        _scanning = false;
        _drop = reason is String ? reason : 'scan';
      });
    });
    final id = fit.hrStrapId;
    if (id != null) _open(id);
  }

  @override
  void dispose() {
    _foundSub?.cancel();
    _dropSub?.cancel();
    _stateSub?.cancel();
    _beatSub?.cancel();
    _link?.dispose();
    if (_transport case final BleHrTransport ble) ble.dispose();
    super.dispose();
  }

  void _onFound(HrDevice device) {
    if (!mounted) return;
    setState(() {
      final index = _found.indexWhere((d) => d.id == device.id);
      if (index < 0) {
        _found.add(device);
      } else {
        _found[index] = device;
      }
    });
  }

  void _open(String id) {
    _stateSub?.cancel();
    _beatSub?.cancel();
    _link?.dispose();
    final link = HrLink(transport: _transport, deviceId: id);
    _link = link;
    _state = link.state;
    _bpm = null;
    _stateSub = link.states.listen((state) {
      if (!mounted) return;
      setState(() => _state = state);
      final device = link.device;
      if (state == HrLinkState.connected && device != null) {
        fit.setHrStrap(device.id, device.name);
        setState(() => _device = device);
      }
    });
    _beatSub = link.samples.listen((sample) {
      if (!mounted) return;
      setState(() => _bpm = sample.bpm);
    });
    link.connect();
  }

  void _choose(HrDevice device) {
    fit.setHrStrap(device.id, device.name);
    setState(() {
      _device = device;
      _drop = null;
    });
    _open(device.id);
  }

  void _forget() {
    fit.clearHrStrap();
    _link?.disconnect();
    setState(() {
      _device = null;
      _bpm = null;
      _state = HrLinkState.off;
    });
  }

  void _toggleScan() {
    if (_scanning) {
      _transport.stopScan();
    } else {
      setState(() {
        _found.clear();
        _drop = null;
      });
      _transport.startScan();
    }
    setState(() => _scanning = !_scanning);
  }

  String get _stateLabel => switch (_state) {
    HrLinkState.off => t.hrStrapOff,
    HrLinkState.searching => t.hrStrapSearching,
    HrLinkState.connected => t.hrStrapConnected,
    HrLinkState.reconnecting => t.hrStrapReconnecting,
    HrLinkState.failed => t.hrStrapFailed,
  };

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final paired = fit.hrStrapId != null;
    final name = _device?.name ?? fit.hrStrapName ?? t.hrStrapOff;
    return RiseScope(
      id: 'strap',
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          clipBehavior: Clip.none,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: riseAll([
              Row(
                children: [
                  RoundAction(
                    label: t.back,
                    onTap: fit.popRoute,
                    child: Icon(PhosphorIconsBold.caretLeft, size: 16, color: gc.text),
                  ),
                  const Spacer(),
                  RoundAction(
                    label: _scanning ? t.hrStrapStopScan : t.hrStrapScan,
                    onTap: _toggleScan,
                    child: Icon(
                      _scanning ? PhosphorIconsBold.x : PhosphorIconsBold.magnifyingGlass,
                      size: 16,
                      color: gc.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                t.hrStrapTitle,
                style: AppTheme.f(
                  32,
                  weight: FontWeight.w800,
                  color: gc.text,
                  letterSpacing: -0.9,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t.hrStrapHint,
                style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary),
              ),
              if (_drop case final reason?) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(20)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    Row(children: [
                      Icon(PhosphorIconsRegular.bluetooth, size: 18, color: gc.warn),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          reason == 'permission' ? t.hrStrapPermission : t.hrStrapBluetoothOff,
                          style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text, height: 1.35),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 10),
                    Pill(
                      label: t.settings,
                      bg: gc.emberSoft,
                      fg: gc.text,
                      fontSize: 12,
                      onTap: () => AppSettings.openAppSettings(
                        type: reason == 'permission' ? AppSettingsType.settings : AppSettingsType.bluetooth,
                      ),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(PhosphorIconsRegular.heartbeat, size: 20, color: gc.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                          ),
                        ),
                        Text(
                          _stateLabel,
                          style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.textSecondary),
                        ),
                      ],
                    ),
                    if (_device?.battery != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          t.hrStrapBattery(_device!.battery!),
                          style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textTertiary),
                        ),
                      ),
                    if (_bpm != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          t.hrStrapBpm(_bpm!),
                          style: AppTheme.f(30, weight: FontWeight.w800, color: gc.accent),
                        ),
                      ),
                    if (paired)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _forget,
                          child: Text(
                            t.hrStrapForget,
                            style: AppTheme.f(13, weight: FontWeight.w600, color: gc.danger),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_scanning || _found.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(
                  t.hrStrapFound.toUpperCase(),
                  style: AppTheme.f(
                    10.5,
                    weight: FontWeight.w700,
                    color: gc.textTertiary,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                if (_found.isEmpty)
                  Text(
                    t.hrStrapEmptyScan,
                    style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary),
                  )
                else
                  Container(
                    decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
                    child: Column(
                      children: [
                        for (final device in _found)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _choose(device),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      device.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text),
                                    ),
                                  ),
                                  if (device.battery != null)
                                    Text(
                                      t.hrStrapBattery(device.battery!),
                                      style: AppTheme.f(
                                        12.5,
                                        weight: FontWeight.w500,
                                        color: gc.textTertiary,
                                      ),
                                    ),
                                  const SizedBox(width: 8),
                                  Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

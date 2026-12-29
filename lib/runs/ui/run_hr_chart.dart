import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../analysis/zones.dart';
import '../model/run_session.dart';

class RunHrChart extends StatelessWidget {
  const RunHrChart({super.key, required this.samples, required this.model});

  final List<HrSample> samples;
  final ZoneModel model;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final low = samples.map((sample) => sample.bpm).reduce(math.min);
    final high = samples.map((sample) => sample.bpm).reduce(math.max);
    return Semantics(
      label: '${t.hrTitle} $low–$high ${t.hrBpm}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 132,
          color: gc.bgRaised,
          child: CustomPaint(
            painter: _HrPainter(samples, model, gc, appLanguage),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _HrPainter extends CustomPainter {
  _HrPainter(this.samples, this.model, this.gc, this.language);

  final List<HrSample> samples;
  final ZoneModel model;
  final GymColors gc;
  final String language;

  static const _padY = 12.0;
  static const _padLeft = 26.0;
  static const _padRight = 30.0;
  static const _gapMs = 10000;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2) return;
    final firstMs = samples.first.ms;
    final lastMs = samples.last.ms;
    if (lastMs <= firstMs) return;

    final lowBpm = samples.map((sample) => sample.bpm).reduce(math.min);
    final highBpm = samples.map((sample) => sample.bpm).reduce(math.max);
    final spread = math.max(highBpm - lowBpm, 20).toDouble();
    final lo = lowBpm - spread * 0.15 - 2;
    final hi = highBpm + spread * 0.15 + 2;
    final span = hi - lo;
    final plotW = math.max(size.width - _padLeft - _padRight, 1.0);

    double y(num bpm) => size.height - _padY - (bpm - lo) / span * (size.height - _padY * 2);
    double x(int ms) => _padLeft + (ms - firstMs) / (lastMs - firstMs) * plotW;

    if (model.reserve > 0) {
      final edges = [lo, for (final cut in model.bounds) cut.toDouble().clamp(lo, hi), hi];
      for (var zone = 0; zone < ZoneModel.zoneCount; zone++) {
        final top = y(edges[zone + 1]);
        final bottom = y(edges[zone]);
        if (bottom - top < 3) continue;
        canvas.drawRect(
          Rect.fromLTRB(_padLeft, top, _padLeft + plotW, bottom),
          Paint()..color = gc.accent.withValues(alpha: 0.04 + zone * 0.035),
        );
        _text(canvas, t.hrZoneShort(zone + 1), Offset(_padLeft + plotW + 7, (top + bottom) / 2),
            color: gc.textTertiary, size: 8.5, weight: FontWeight.w700, centreY: true);
      }
    }

    _text(canvas, '${highBpm.round()}', Offset(0, y(highBpm)),
        color: gc.textTertiary, size: 8.5, weight: FontWeight.w600, centreY: true);
    _text(canvas, '${lowBpm.round()}', Offset(0, y(lowBpm)),
        color: gc.textTertiary, size: 8.5, weight: FontWeight.w600, centreY: true);
    _text(canvas, clockLabel(((lastMs - firstMs) / 1000).round()), Offset(_padLeft + plotW - 34, size.height - 9),
        color: gc.textTertiary, size: 8.5, weight: FontWeight.w600);

    final path = Path();
    var drawn = false;
    for (var i = 0; i < samples.length; i++) {
      final point = Offset(x(samples[i].ms), y(samples[i].bpm));
      if (i > 0 && samples[i].ms - samples[i - 1].ms > _gapMs) drawn = false;
      if (drawn) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
        drawn = true;
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = gc.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  void _text(Canvas canvas, String text, Offset at,
      {required Color color,
      required double size,
      required FontWeight weight,
      bool centreY = false}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: AppTheme.f(size, weight: weight, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, centreY ? Offset(at.dx, at.dy - painter.height / 2) : at);
  }

  @override
  bool shouldRepaint(_HrPainter old) =>
      old.samples != samples ||
      old.model.maxHr != model.maxHr ||
      old.model.restingHr != model.restingHr ||
      old.gc.accent != gc.accent ||
      old.gc.textTertiary != gc.textTertiary ||
      old.language != language;
}

class RunZoneBars extends StatelessWidget {
  const RunZoneBars({super.key, required this.seconds});

  final List<int> seconds;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final values = [
      for (var zone = 0; zone < ZoneModel.zoneCount; zone++)
        zone < seconds.length && seconds[zone] > 0 ? seconds[zone] : 0,
    ];
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total <= 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.hrZones.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
        const SizedBox(height: 8),
        for (var zone = 0; zone < ZoneModel.zoneCount; zone++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(
                width: 32,
                child: Text(t.hrZoneShort(zone + 1),
                    style: AppTheme.f(11.5, weight: FontWeight.w700, color: gc.textSecondary)),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Stack(children: [
                    Container(height: 9, color: gc.bgRaised2),
                    FractionallySizedBox(
                      widthFactor: values[zone] / total,
                      child: Container(
                        height: 9,
                        color: gc.accent.withValues(alpha: 0.35 + zone * 0.12),
                      ),
                    ),
                  ]),
                ),
              ),
              SizedBox(
                width: 58,
                child: Text(clockLabel(values[zone]),
                    textAlign: TextAlign.end,
                    style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textTertiary)),
              ),
            ]),
          ),
      ],
    );
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  RunSession base() => RunSession(
        id: 'run-1',
        start: DateTime.utc(2026, 11, 8, 8),
        end: DateTime.utc(2026, 11, 8, 8, 30),
        sport: RunSport.run,
        type: RunType.free,
        name: 'Tempo',
        elapsedSec: 1800,
        movingSec: 1800,
        distanceM: 5000,
        source: RunSource.gps,
        avgHr: 150,
        maxHr: 172,
      );

  test('withInterval keeps the run and carries the snapshot', () {
    final snapshot = {
      'templateId': 'tpl',
      'steps': [
        {'kind': 'work', 'plannedSec': 300, 'actualSec': 300},
      ],
    };

    final run = base().withInterval(snapshot);

    expect(run.interval, snapshot);
    expect(run.id, 'run-1');
    expect(run.name, 'Tempo');
    expect(run.distanceM, 5000);
    expect(run.avgHr, 150);
    expect(run.maxHr, 172);
  });

  test('the snapshot survives the run JSON', () {
    final run = base().withInterval({
      'templateId': 'tpl',
      'steps': [
        {'kind': 'work', 'plannedSec': 300, 'actualSec': 290, 'zone': 4},
      ],
    });

    final back = RunSession.fromJson(run.toJson());

    expect((back.interval!['steps'] as List).single['actualSec'], 290);
  });
}

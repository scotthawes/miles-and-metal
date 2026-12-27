import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/runs/programmes/programme_model.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    await fit.resetAllData();
  });

  Programme sample() => const Programme(
        id: 'p1',
        name: 'Autumn marathon',
        notes: 'Base then marathon build',
        source: 'GymMane fixture',
        licence: 'Original structure',
        weeks: [
          ProgrammeWeek(phase: 'base', days: {
            1: [
              ProgrammeSlot.run('r-easy', label: 'AM'),
              ProgrammeSlot.routine('routine-a', label: 'PM lift'),
            ],
            3: [ProgrammeSlot.routine('routine-b')],
          }),
          ProgrammeWeek(phase: 'build', days: {
            7: [ProgrammeSlot.run('r-long')],
          }),
        ],
      );

  test('a programme round-trips weeks, phases and multiple slots per day', () async {
    fit.saveProgramme(sample());
    fit.setProgrammeStartDate('p1', DateTime(2026, 12, 28, 15, 30));
    fit.persistNow();
    fit.loadFromStore();

    final loaded = fit.programmeById('p1')!;
    expect(loaded.name, 'Autumn marathon');
    expect(loaded.notes, 'Base then marathon build');
    expect(loaded.source, 'GymMane fixture');
    expect(loaded.licence, 'Original structure');
    expect(loaded.weeks, hasLength(2));
    expect(loaded.weeks[0].phase, 'base');
    expect(loaded.weeks[1].phase, 'build');
    expect(loaded.weeks[0].slotsOn(1), hasLength(2));
    expect(loaded.weeks[0].slotsOn(1)[0].runSessionId, 'r-easy');
    expect(loaded.weeks[0].slotsOn(1)[0].label, 'AM');
    expect(loaded.weeks[0].slotsOn(1)[1].routineId, 'routine-a');
    expect(loaded.weeks[0].slotsOn(3).single.routineId, 'routine-b');
    expect(loaded.weeks[1].slotsOn(7).single.runSessionId, 'r-long');
    expect(loaded.startDate, DateTime(2026, 12, 28));
  });

  test('active programme selection and start date survive reload and are cleaned up on delete', () async {
    fit.saveProgramme(sample());
    fit.saveProgramme(sample().copyWith(name: 'Autumn marathon v2'));
    expect(fit.programmes, hasLength(1));
    expect(fit.programmeById('p1')!.name, 'Autumn marathon v2');

    fit.setActiveProgramme('missing');
    expect(fit.activeProgrammeId, '');
    fit.setActiveProgramme('p1');
    expect(fit.activeProgramme?.id, 'p1');

    fit.persistNow();
    fit.loadFromStore();
    expect(fit.activeProgrammeId, 'p1');

    fit.setProgrammeStartDate('p1', null);
    expect(fit.programmeById('p1')!.startDate, isNull);

    fit.sessions.add(LoggedSession(DateTime(2026, 12, 28, 18), 1800, const []));
    fit.markProgrammeSlotDone(
      programmeId: 'p1',
      weekIndex: 0,
      weekday: 1,
      slotIndex: 0,
      at: DateTime(2026, 12, 28, 7),
    );
    fit.deleteProgramme('p1');

    expect(fit.programmes, isEmpty);
    expect(fit.activeProgrammeId, '');
    expect(fit.programmeProgress, isEmpty);
    expect(fit.sessions, hasLength(1), reason: 'deleting a programme does not touch activities');
  });

  test('completion links a saved run once and can be undone', () {
    fit.saveProgramme(sample());
    final at = DateTime(2026, 12, 28, 7, 30);

    expect(fit.isProgrammeSlotDone('p1', 0, 1, 0), isFalse);
    expect(
      fit.linkRunToProgrammeSlot(
        programmeId: 'p1',
        weekIndex: 0,
        weekday: 1,
        slotIndex: 0,
        runId: 'run-1',
        at: at,
      ),
      isTrue,
    );
    var done = fit.programmeCompletionFor('p1', 0, 1, 0)!;
    expect(done.linkedId, 'run-1');
    expect(done.completedAt, at);

    // Editing/saving the same run again must not duplicate or rewrite the slot.
    expect(
      fit.linkRunToProgrammeSlot(
        programmeId: 'p1',
        weekIndex: 0,
        weekday: 1,
        slotIndex: 0,
        runId: 'run-1',
        at: at.add(const Duration(minutes: 5)),
      ),
      isFalse,
    );
    expect(fit.programmeProgress, hasLength(1));
    expect(fit.programmeCompletionFor('p1', 0, 1, 0)!.completedAt, at);
    expect(
      fit.linkRunToProgrammeSlot(
        programmeId: 'p1',
        weekIndex: 0,
        weekday: 1,
        slotIndex: 0,
        runId: 'different-run',
      ),
      isFalse,
      reason: 'a linked completion is not overwritten by another run',
    );

    expect(fit.undoProgrammeSlot('p1', 0, 1, 0), isTrue);
    expect(fit.isProgrammeSlotDone('p1', 0, 1, 0), isFalse);
    expect(fit.undoProgrammeSlot('p1', 0, 1, 0), isFalse);

    // A manual mark can later be linked to its saved activity, keeping time.
    final manualAt = DateTime(2026, 12, 28, 18);
    expect(
      fit.markProgrammeSlotDone(
        programmeId: 'p1',
        weekIndex: 0,
        weekday: 1,
        slotIndex: 1,
        at: manualAt,
      ),
      isTrue,
    );
    expect(
      fit.linkRunToProgrammeSlot(
        programmeId: 'p1',
        weekIndex: 0,
        weekday: 1,
        slotIndex: 1,
        runId: 'routine-session-1',
        at: manualAt.add(const Duration(hours: 1)),
      ),
      isTrue,
    );
    done = fit.programmeCompletionFor('p1', 0, 1, 1)!;
    expect(done.linkedId, 'routine-session-1');
    expect(done.completedAt, manualAt);

    fit.clearProgrammeProgress('p1');
    expect(fit.programmeProgress, isEmpty);
  });

  test('completion state survives reload, backup and restore', () async {
    fit.saveProgramme(sample());
    fit.setActiveProgramme('p1');
    final at = DateTime(2026, 12, 29, 8);
    fit.linkRunToProgrammeSlot(
      programmeId: 'p1',
      weekIndex: 1,
      weekday: 7,
      slotIndex: 0,
      runId: 'run-long',
      at: at,
    );
    fit.persistNow();
    fit.loadFromStore();

    var done = fit.programmeCompletionFor('p1', 1, 7, 0)!;
    expect(done.linkedId, 'run-long');
    expect(done.completedAt, at);

    final backup = fit.toJson();
    expect(backup['programmeSchema'], 1);
    expect(backup.containsKey('programmes'), isTrue);
    expect(backup['activeProgramme'], 'p1');
    expect((backup['programmeProgress'] as Map), hasLength(1));

    await fit.resetAllData();
    expect(fit.programmes, isEmpty);
    expect(fit.activeProgrammeId, '');
    expect(fit.programmeProgress, isEmpty);

    fit.applyBackup(backup);
    expect(fit.programmeById('p1'), isNotNull);
    expect(fit.activeProgrammeId, 'p1');
    done = fit.programmeCompletionFor('p1', 1, 7, 0)!;
    expect(done.linkedId, 'run-long');
    expect(done.completedAt, at);
  });

  test('missing run and routine references load and settle without crashing', () {
    fit.saveProgramme(const Programme(
      id: 'missing-refs',
      name: 'Missing refs',
      weeks: [
        ProgrammeWeek(phase: 'base', days: {
          2: [
            ProgrammeSlot.run('gone-run-session'),
            ProgrammeSlot.routine('gone-routine'),
            ProgrammeSlot(),
          ],
        }),
      ],
    ));
    fit.persistNow();
    fit.loadFromStore();

    final programme = fit.programmeById('missing-refs')!;
    final slots = programme.weeks.single.slotsOn(2);
    expect(slots, hasLength(3));
    expect(fit.isProgrammeSlotMissing(slots[0]), isTrue);
    expect(fit.isProgrammeSlotMissing(slots[1]), isTrue);
    expect(fit.isProgrammeSlotMissing(slots[2]), isTrue);
    expect(fit.isProgrammeSlotMissing(const ProgrammeSlot.run('r-easy')), isTrue,
        reason: 'no such run session exists in this store');

    expect(
      fit.markProgrammeSlotDone(
        programmeId: 'missing-refs',
        weekIndex: 0,
        weekday: 2,
        slotIndex: 0,
      ),
      isTrue,
    );
    expect(fit.isProgrammeSlotDone('missing-refs', 0, 2, 0), isTrue);
  });
}

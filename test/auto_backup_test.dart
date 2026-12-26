
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/training_log.dart';
import 'package:gymmane/services/auto_backup.dart';

void main() {
  test('only a new activity in workout mode triggers a backup', () {
    expect(
      AutoBackup.shouldBackupAfterActivity(before: 2, after: 3, mode: AutoBackupMode.workout),
      isTrue,
    );
    expect(
      AutoBackup.shouldBackupAfterActivity(before: 3, after: 3, mode: AutoBackupMode.workout),
      isFalse,
    );
    expect(
      AutoBackup.shouldBackupAfterActivity(before: 3, after: 2, mode: AutoBackupMode.workout),
      isFalse,
    );
    expect(
      AutoBackup.shouldBackupAfterActivity(before: 2, after: 3, mode: AutoBackupMode.daily),
      isFalse,
    );
  });

  test('the auto-backup digest changes when only a run changes', () {
    final gym = {'sessions': [], 'profile': {'name': 'Scott'}};
    final before = AutoBackup.digestCrc(gym, TrainingLog().digest);
    final withRun = AutoBackup.digestCrc(gym, 'run-1:1790400000000:1800:5000');
    expect(withRun, isNot(before));
  });
}

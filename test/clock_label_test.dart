import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/widgets/timer_panel.dart';

void main() {
  test('under an hour, minutes:seconds as before', () {
    expect(clockLabel(0), '0:00');
    expect(clockLabel(65), '1:05');
    expect(clockLabel(3599), '59:59');
  });

  test('at and past an hour, hours roll over', () {
    expect(clockLabel(3600), '1:00:00');
    expect(clockLabel(3661), '1:01:01');
    expect(clockLabel(7200), '2:00:00');
  });

  test('negative clamps to zero', () {
    expect(clockLabel(-5), '0:00');
  });
}

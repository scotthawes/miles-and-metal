import '../../runs/ui/run_screen.dart' show paceText;
import '../../state/fit_state.dart';

const String absentValue = '—';

String distanceText(num? metres) =>
    metres == null ? absentValue : fit.distanceLabel(metres.toDouble() / 1000);

String volumeText(num? kg) => kg == null ? absentValue : fit.volumeLabel(kg.toDouble());

String paceTextOf(num? metres, int seconds) => metres == null || metres == 0 || seconds == 0
    ? absentValue
    : paceText(seconds / (metres.toDouble() / 1000));

const Duration kMovingSample = Duration(seconds: 1);
const Duration kStillSample = Duration(seconds: 5);
const double kMovingSpeedMps = 0.5;

Duration sampleIntervalFor(double? speedMps) =>
    speedMps == null || speedMps > kMovingSpeedMps ? kMovingSample : kStillSample;

# Mission: GPS filtering and running distance

## Why

Scott is building the running feature in his GymMane fork and wants the distance
and pace numbers to survive comparison with a watch or Strava. The goal is
judgement, not trivia: be able to change `lib/runs/recorder/distance.dart` and
say exactly why the number moved.

## Success looks like

- Explain, without notes, why raw GPS over-reports distance when stationary and
  under-reports it across a dropout.
- Choose a jitter gate and a gap threshold for a given sampling rate, and
  justify both numbers.
- Diagnose a real run where two apps disagree, and say which is more likely
  wrong.
- Read a GPS trace and predict what the filter will do to it before running it.

## Constraints

- One sitting per lesson; printable; renders offline with no CDN.
- Questions are kept to a minimum — the ZPD interview was dismissed, so infer
  from the code and revise when evidence appears.
- Learning is tied to the fork: lessons should end in a decision about real code.

## Out of scope

- Kalman filtering, map matching, and smoothing splines until the gate/gap model
  is solid.
- Heart rate, zones, and the rest of the running feature.

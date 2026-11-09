# Last night's sleep on Today and Progress

Ticket: `docs/plans/running/issues/10-sleep-card.md` · spec:
`docs/plans/running/spec.md` ("Sleep | last-night card on Today + row in
Progress, from `READ_SLEEP`").

## Why

Health Connect already carries last night's sleep and the app already shows a
sleep metric in the recap, but Today and Progress do not answer "how did I
sleep before this session". The data is one read away; the ticket asks for the
two surfaces and the night rule that makes them honest.

## What changes

- **`lib/services/health_metrics.dart`** — sleep keeps one value per **wake-up
  day**: the longest record that ends that day. The day keeps `[minutes,
  wakeMs]`, so the card can show the bedtime and the wake time. The generic
  `byDay` summed every record, which let a nap inflate the night.
- **`lib/widgets/sleep_card.dart`** — a compact card: moon, "Sleep", the
  duration as `h:mm`, and `bedtime → wake` when the wake time is known. It
  renders nothing without the sleep permission, without data, or when the
  user has not enabled the metric.
- **`lib/screens/home_screen.dart`** — the card sits under the Today hero and
  above the week card.
- **`lib/log/ui/progress/progress_page.dart`** — a sleep row with the 7-day and
  30-day averages, hidden on the same conditions.

## Decisions

- **Night attribution is the wake-up day.** A record is bucketed by its end
  timestamp, so a 23:30–06:45 night belongs to the morning it ended, and the
  card logically precedes a 06:00 run. A timezone change moves the key with the
  local end time; epoch ordering keeps the bucket stable.
- **A nap never replaces the main sleep.** Same wake-up day: the longest record
  wins. A day with only a nap shows the nap, because it is all that was
  recorded.
- **No new storage.** The existing `healthByDay` map carries the two values; no
  schema, no new preference. A sync prunes the series of any metric that is no
  longer granted (`pruneUngranted`), so revoking the permission hides the card
  instead of leaving stale nights on screen.
- **Last night means the night that ended today.** The card reads today's wake
  day, not the newest key in the map; a dataset that stopped syncing three days
  ago shows nothing rather than an old night as if it were last night.
- **Stages are not shown.** The bridge returns end and duration only; asking for
  stages is a bridge change with no consumer yet, and the ticket marks stages
  optional.
- **The value is read through a typed accessor.** `fit.sleepLastNight` returns
  `(minutes, wake)` and `fit.sleepAvailable` is the one visibility rule; the
  widget does not decode the stored list.
- **The Progress average is over recorded nights**, labelled `7 days` and
  `30 days`; a missing night is not counted as a zero.
- **No reminders, scoring or plan adjustment**, as the ticket's out-of-scope
  list says.

## Tests

- `test/sleep_by_day_test.dart`: the longest record wins over a nap; the sleep
  belongs to the wake-up day; a nap-only day keeps the nap.
- `test/sleep_card_test.dart`: hidden without permission; with today's data it
  shows the duration and `bedtime – wake` in 24-hour test media; data from an
  older day is not shown as last night.
- `test/sleep_by_day_test.dart` also covers the permission prune.
- Full `flutter test` and `flutter analyze`.

## Follow-ups

- Sleep stages once the bridge exposes them.
- `HealthMetric.sleep.summed` still says summed; the sleep branch now owns the
  rule, and the flag only drives the recap's zero handling.
- A device pass against real Health Connect data, including the revoked
  permission case.

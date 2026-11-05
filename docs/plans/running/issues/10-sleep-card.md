# 10 — Sleep card from Health Connect

**Blocked by:** none
**Size:** S

## Outcome

See last night's sleep next to today's session, so "should I do the threshold
run or move it" stops being guesswork.

## Scope

- Read last night's sleep from Health Connect (`READ_SLEEP` already requested):
  duration, bedtime, wake time, and stages when present.
- Today: a compact card with duration and bedtime/wake, hidden when no data or
  permission not granted.
- Progress: a sleep row alongside training load, 7/30-day average.
- Night attribution: sleep belongs to the wake-up day; a run at 06:00 belongs to
  that same day, so the card precedes the run logically.
- No reminders, no readiness scoring, no plan adjustment.

## Out of scope

Bedtime scheduling, sleep coaching, HRV readiness, notifications.

## Acceptance

- With HC sleep data, Today shows the correct last night; with none, the card is
  absent (not an empty box).
- A nap does not replace last night's main sleep.
- Timezone change does not double-count or shift the night.
- Revoking the permission hides the card without errors.

## Tests

Unit: night attribution across midnight and DST; nap filtering. Widget: card
with/without data.

## Touch points

`lib/services/health_metrics.dart`, `lib/state/health_state.dart`,
`lib/screens/home_screen.dart`, `lib/screens/progress_screen.dart`.

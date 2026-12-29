# Programme clarity follow-ups

Status: implemented 2026-12-28 (ticket #34). Follow-up to
[`programme-ui-simplify.md`](programme-ui-simplify.md), keeping the same
start-to-finish flow and adding only decision/feedback context.

## Scope

- **Choose plan:** add a compact distance choice for Running / Both
  (Base / 5K / 10K / Half / Marathon), rank families with it and pass it to the
  wizard; rewrite the three research family summaries as distinct "best for"
  lines.
- **Adaptive feedback:** store scale-change metadata in running adaptive
  history and a lift-adjustment marker in programme adaptive state. The active
  plan summary shows a compact note for the latest run scale adjustment and/or
  lift target update. A missed-week note says missed sessions stay on their
  planned day.
- **Event context:** `Programme.eventDate` reads the setup snapshot. Preview
  shows the event date when set; the active plan summary shows event date and
  weeks to go when set, and nothing otherwise.
- **Strings/tests:** add the six new strings across all 17 locales; extend
  wizard, browse and adaptive widget tests.

## Verification

- `flutter analyze --no-pub` — clean.
- Targeted programme tests — green.
- Full `flutter test --no-pub --timeout 60s` suite — 1487 passed, 3 skipped.

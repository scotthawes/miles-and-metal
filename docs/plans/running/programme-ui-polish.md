# Programme UI polish

Status: implemented 2026-12-28 (ticket #32). Follow-up to
[`programme-tailoring.md`](programme-tailoring.md) (ticket #32). No model or
generation rules change; this is a layout/usability pass on the programme
screens.

## Scope

- **Programmes screen** — segmented **My plan / Browse** control at the top.
  Default to My plan when any programme is saved, otherwise Browse. My plan
  keeps the saved picker/detail and New blank programme; Browse keeps goal /
  distance filters and family cards. Empty copy now points at the catalogue as
  well as import.
- **Plan preview** — phase overview card at the top, followed by warnings,
  source notes and collapsible week cards (first week expanded). Sticky footer
  holds **Edit setup** and **Save and activate**, so actions stay reachable on
  long plans. The deterministic no-op Regenerate button is removed.
- **Programme editor** — one selected week at a time with previous/next and
  **Week n of total**. Structural actions (add / duplicate / delete) stay
  available; only the selected week's seven days render. Slot rows are
  tap-to-edit with 40px+ targets; move up, move down and remove live in the
  slot sheet. The target editor preserves existing warm-up sets and applies
  uniform reps/weight to working sets, with a note when varied working sets
  will be normalised.
- **Wizard small fixes** — event-date empty label is None; race time and
  distance validate as a pair and show derived pace; a subtle note appears
  when values were prefilled from history. Single-page layout stays.

Explicitly deferred: full multi-step wizard, localising generated content
(phase/warning/session names), full per-set target editing, unifying My weekly
plan with the programme Today card, and catalogue search/filtering.

## Changes by file

- `lib/screens/programme_screen.dart` — tab state and layouts; preserve week
  navigation and selected programme on My plan; switch to My plan after saving.
- `lib/screens/programme_wizard_sheet.dart` — sticky preview footer,
  collapsible weeks, phase overview, race pair validation/pace, history note,
  None label, remove Regenerate.
- `lib/screens/programme_editor_screen.dart` — selected-week state and
  navigator, tap-to-edit slot rows, slot-sheet move/remove actions, warm-up
  preserving target editor with working-set labels/notes.
- `lib/l10n/app_*.arb` — new/replaced strings across all locales; run
  `flutter gen-l10n`.
- `test/programme_tailoring_ui_test.dart`,
  `test/programme_editor_test.dart` — update and extend widget coverage for
  every item above.

## Verification

- `flutter analyze --no-pub` — clean.
- Targeted programme widget tests — green.
- Full `flutter test --no-pub --timeout 60s` suite — 1482 passed, 3 skipped.

# Programme UI simplification and lifecycle

Status: implemented 2026-12-28 (ticket #33). Builds on the approved HTML
prototype in `docs/prototypes/programmes/` and tightens the path from
[`programme-ui-polish.md`](programme-ui-polish.md).

## Outcome

Programmes are something you **start, follow and finish**, not something you
edit or swap constantly. The default surface shows one active plan, one current
week and today's session. Plan switching, import, blank programmes and early
finish live in a secondary menu.

## Scope

- **Lifecycle**
  - `No active plan`: compact “Start a plan” card with one `Choose a plan`
    action; saved (non-finished) plans remain reachable below when present.
  - `Active plan`: one summary card with name, week/phase or repeating label,
    weekly run target/progress when present, today's session or rest row, and
    a quiet `View schedule` / `Edit weekly plan` row. No `Change plan` or
    `Edit plan` buttons.
  - `Complete`: shown when the active dated programme has passed its last week
    or was finished early. Summary stats + `Start next plan` / `Done` (`Done`
    clears the active slot; the plan stays saved).
  - Overflow menu (`···`): `Switch plan`, `New blank programme`,
    `Import pack`, and `Finish plan` (confirmed; hidden for My weekly plan).
  - Add optional `Programme.completedAt` persisted/exported for early finish;
    `activeProgrammeForDay` returns null once completed. Date-based completion is
    derived at render time.
  - `Switch plan` / `Choose a plan` browse screen keeps one Gym / Running /
    Both choice, top three recommendations, `Show all`, and any saved inactive
    plans; `Switch plan` carries the replacement hint.
- **Setup wizard**
  - Up front: Goal (applicable Gym/Running/Both), Distance when relevant,
    Experience, Days per week. Subtle history-prefill line stays.
  - Collapsed **More options**: weekly run km + lift days, recent race fields +
    derived pace, preferred weekdays/long/strength days, max session,
    equipment, start and event dates.
  - Sticky `Preview plan` footer. Existing validation kept.
- **Preview**
  - Compact summary card: eyebrow plan length, title, per-week runs/lifts,
    horizontal phase strip, training-suggestion disclaimer.
  - Warnings stay visible; source notes move behind `About this plan`.
  - First week expanded; remaining weeks behind `Show all N weeks`.
  - Sticky `Edit setup` / `Start plan` footer.
- **Schedule screen (formerly editor)**
  - Title `Schedule`; Plan settings (name, notes, start date, activate, share,
    delete) collapsed by default.
  - Week-at-a-time view; only days with sessions shown; single `Add session`
    button opens a day picker then the session picker.
  - Existing slot sheet keeps contextual move/remove, targets and routine edit;
    editing an existing slot shows one `Change session` action that reveals the
    picker lists instead of dumping them inline.
- **Library cards**
  - Programme families gain a short summary and days-per-week range; cards show
    name, one-line summary, days/week only.
- **Strings/tests**
  - New/changed strings across all 17 locales; generated localizations
    refreshed.
  - Update programme screen/wizard/editor tests and add lifecycle/state/compact
    layout coverage. Full analyzer and suite green.

## Deferred

- Plan history / completed-plan archive UI.
- Generator content localisation (phase/session/warning names).
- Full per-set target editor.
- Unifying My weekly plan with the programme Today card.
- Reworking Adaptive/Progress screens.

## Verification

- `flutter analyze --no-pub` — clean.
- Targeted programme/i18n tests — green.
- Full `flutter test --no-pub --timeout 60s` suite — 1486 passed, 3 skipped.

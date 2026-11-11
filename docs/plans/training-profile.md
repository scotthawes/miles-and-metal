# Training profile: disciplines and an aim

ADR: `docs/adr/0008-training-profile-decides-what-leads.md` · glossary:
`GLOSSARY.md` (training profile, discipline, aim).

## Why

The app leads with a gym focus whatever the user does. Running and riding are
now recorded, and the owner wants the app to follow the user's decision.

## What changes

- **`lib/state/training_state.dart`** (a `fit_state` part) — the disciplines,
  the aim and the helpers that read them; persisted in the settings blob.
- **Onboarding** — one step after places and gear: what you do, and what you
  are working toward.
- **Settings** — a Training row that opens the same choices.
- **Home** — the hero follows the aim: routine or focus for strength, this
  week's distance for distance, the strength hero plus a running card for both,
  consistency for health. The muscle focus is not offered unless lifting is a
  discipline.
- **Plan surfaces** — strength templates only for lifters, run and ride entry
  points only when chosen.
- **Progression** — adaptive strength targets when lifting is chosen, running
  blocks when running or cycling is.

## Decisions

- **At least one discipline.** The step does not let the user deselect the last
  one; everything off has no lead to show.
- **The aim is filtered by the disciplines** but never changes by itself.
- **Defaults are lifting and build strength**, which is the app as it stands.
- **The lead is presentation only.** Engines follow disciplines, so a
  distance-led lifter still progresses their routine targets.

## Tests

- State: defaults, persistence through a reload, the last discipline cannot be
  removed, the aim falls back when its discipline is removed.
- Home: a distance-led user sees the run hero and no muscle focus; a lifter
  sees the focus; both sees the strength hero with the running card.
- Onboarding and Settings: both write the same state.

## Sequencing

1. State and persistence.
2. Strings, the shared picker, Settings.
3. The onboarding step.
4. Home hero.
5. Running blocks and the weekly distance card (the adaptive plan's step 3).

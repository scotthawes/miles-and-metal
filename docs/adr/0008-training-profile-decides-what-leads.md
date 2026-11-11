# ADR 0008 — The training profile decides what the app leads with

Status: proposed 2026-11-11
Context: the app is gym-first. Home suggests a push/pull/legs focus, the plan
templates are all strength splits, and `autoProgress` assumes a bar. The fork
adds recorded distance work (run and ride), and the owner wants the app to
follow the user's decision instead of assuming lifting.

## Decision

- **The user states disciplines and an aim.** Disciplines are lifting, running
  and cycling, at least one. The aim is one of build strength, build distance,
  both, or general health. Both are asked once in onboarding and changeable in
  Settings.
- **Disciplines decide what exists.** Lifting enables routines, the muscle
  focus, strength templates and adaptive routine targets. Running and cycling
  enable recording, intervals and weekly distance blocks. A discipline that is
  not chosen is not offered as a lead, but nothing is removed.
- **The aim decides what Home leads with.** Strength leads with today's
  routine or muscle focus; distance leads with the week's distance; both keeps
  the strength hero and puts the running card beneath it; health leads with
  consistency and shows both without a progression emphasis.
- **The aim is filtered by the disciplines.** Distance is offered only when
  running or cycling is chosen, strength only when lifting is.
- **The default is lifting and build strength**, so an existing user sees the
  app they already have until they choose otherwise.
- **Progression follows disciplines, not the aim.** Adaptive strength targets
  run when lifting is chosen; running blocks run when running or cycling is.
  The aim reorders what leads, it does not disable an engine.

## Why

- The owner asked for the app to adapt to the user rather than to one sport.
- Two answers are enough to place every surface: what you do says which
  engines exist, what you are working toward says what deserves the top of
  Home.
- Keeping the lead separate from capability means a runner still logs a gym
  session when they want to, and nothing they already recorded disappears.

## Consequences

- A user who picks running still sees the gym entry points, just below the
  run.
- Changing the aim reorders Home immediately and does not touch recorded data
  or routine targets.
- A hybrid user gets both engines and both cards; the weekly measures are
  days and distance, tracked separately.
- The aim list is closed. A named goal with a deadline remains the per-exercise
  goal feature, not this.

## Alternatives considered

- **A single mode switch (strength / cardio / both)**: simpler, but it cannot
  express "I do both and I am working on running this month".
- **Infer from history**: no question to answer, but a new user has no history
  and the first day is exactly when the lead matters most.
- **Per-plan choice only**: the lead would change per routine, so Home has no
  stable answer.
- **A free-text goal**: good for motivation, but it cannot order surfaces or
  pick an engine.

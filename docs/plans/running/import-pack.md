# Importing running sessions with a plan

Ticket: this is the gap the owner named: "as a runner I need strength and
conditioning but also running workouts … find material online that I can
import".

## Why

A plan import already brings in routines and schedules them. Running sessions
have no import path: they exist only as interval templates built by hand, so an
external plan can only be typed in. The owner also has no ready content to
import for runner-specific strength work.

## What changes

- **`lib/runs/intervals/interval_import.dart`** — `parseIntervalTemplates(raw)`
  reads an `intervalTemplates` (or `intervals`) array from the same JSON as the
  routines. A malformed entry is skipped rather than thrown, a missing id is
  generated, and an invalid template is dropped.
- **`lib/screens/plan_import_sheet.dart`** — parses both lists, shows the
  template count in the preview, saves only valid templates with the routines,
  and reports the saved count (no new key: the label composes
  `t.intervalTitle`).
- **`docs/plans/running/import-pack/runner-sessions.json`** — three strength
  sessions in a `Runner S&C` folder and four running sessions (tempo, cruise
  intervals, 5 × 1000 m, easy with strides).
- **`docs/plans/running/import-pack/README.md`** — what is in the pack, how to
  import it, the evidence behind the sessions, and the cautions.

## Decisions

- **One file, two kinds.** A single import carries the strength routines and
  the running sessions; the user picks the file once.
- **Every exercise comes from the catalogue.** A test resolves each item by name
  against the app's catalogue, so the pack cannot ship an exercise the importer
  would silently miss.
- **The running sessions are structures, not paces.** The app has HR zones but
  no VDOT calculator; the templates set duration or distance and a zone, and the
  README says how to pick paces from a recent race.
- **The evidence is cited.** Heavy strength and combined methods improve running
  economy and time-trial performance (Blagrove 2018; 2022 and 2024
  meta-analyses), plyometrics work combined with resistance (2023 meta-analysis;
  Balsalobre-Fernández 2016), and the run sessions follow Daniels' intensities.
  The pack is original structure, not copied text, and the README carries a
  not-medical-advice caution.
- **Content lives under `docs/`, not in the app.** It is an importable artefact;
  built-in templates would make the app opinionated about someone's training.

## Tests

- `test/runner_pack_test.dart`: the pack parses to three routines and four valid
  templates; every routine exercise resolves in the catalogue; a JSON without
  intervals parses to none.
- `test/i18n_test.dart` for the new key.
- Full `flutter test` and `flutter analyze`.

## Not included

- VDOT pace calculation in the app.
- Scheduling running sessions on the weekly plan; the start sheet lists the
  templates and the user chooses one per run.

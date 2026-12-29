# Coding Standards

Judgement calls only. Mechanical rules (formatting, banned APIs, import shapes) belong to a check (linter/formatter/CI), not this file. A rule earns its place here when review raises the same judgement call repeatedly.

`flutter_lints` plus `analysis_options.yaml` already own formatting, quoting and lint
behaviour; this file is for the calls those tools cannot make.

## Verification

- `flutter pub get` — resolves dependencies; the release job in CI runs it with `--enforce-lockfile`, so `pubspec.lock` must be committed alongside any dependency change.
- `flutter analyze --no-fatal-infos` — the exact gate CI runs before anything is built.
- `flutter test` — the whole suite; `flutter test test/session_test.dart` runs one file.
- `dart format .` — CONTRIBUTING's `dart format`, at the 110-column page width configured under `formatter:` in `analysis_options.yaml`.

## Privacy and the offline promise

### A feature that needs a server is not a feature GymMane will have

CONTRIBUTING calls this one of the "two rules that never bend": no accounts, no logins,
no remote user data, and no network. Anything that keeps working in flight mode is fair
game; anything that requires talking to a backend is out of scope, however small the
server. Treat a proposed dependency or API change that needs connectivity as a design
rejection, not an implementation detail.

### Do not widen the permission surface to make a feature work

The release manifest (`android/app/src/main/AndroidManifest.xml`) carries no `INTERNET`
permission — it only appears in the generated `debug`/`profile` manifests — and README
sells exactly that. When a plugin asks for a new permission, the question is whether the
feature can be done without it; adding the permission is a product decision that belongs
in an issue, not a silent consequence of a `pubspec.yaml` edit.

## User-facing text

### New copy lands in `app_en.arb` and is reached through `t.<key>`

CONTRIBUTING: text the user can read **always** goes through `t.<key>` and an ARB entry,
never a literal in a widget. A test scans `lib/screens`, `lib/widgets` and `lib/app` for
literal `Text(`, `label:`, `hintText:` and `title:` strings and fails on them, so the
interesting judgement is the key itself: name it for the concept, not the sentence, and
put the English wording in `app_en.arb` first. Other languages may fall back to English
(TRANSLATING.md), so do not block a change on translating all 17 ARB files.

### Dates and units are asked for, not formatted inline

`i18n_test.dart` also fails any screen that hard-codes `Monday`…`Dec`. Ask `t.longDate`,
`t.shortDate` or `t.weekdayInitial` instead of building a date string locally, and let the
phone decide the calendar, months and weekdays. The same instinct applies to kg/lb and
measurement formatting: they are locale decisions, not widget decisions.

## State and data

### `FitState` stays the single source of truth

CONTRIBUTING: `FitState` lives in `state/fit_state.dart`, is split into `part` files by
area, and `fit` is its one global instance. Add behaviour to the area part file that owns
it (`workout_state.dart`, `stats_state.dart`, …) rather than introducing a second holder
or a screen-local copy of durable data. If a value needs to survive a restart, it belongs
on `FitState`; if it is genuinely ephemeral, it belongs nowhere near persistence.

### New state must survive the backup round-trip

`test/backup_complete_test.dart` and `test/backup_roundtrip_test.dart` exist because
"delete everything" and "restore everything" are promises. When you add a field to
`FitState` or a model, wire it through `toJson`/`fromJson`, the local store and the ZIP
backup in the same change, and extend the round-trip test. A field that persists locally
but vanishes on restore is data loss with extra steps.

### Statistics come from logged sets

CONTRIBUTING: statistics must be computed from real logged sets, never estimated or
faked. `test/stats_realdata_test.dart` builds its assertions from a seeded backup rather
than hand-picked numbers, which is the pattern to copy: derive the expected value from
the same source data the app reads. Demo numbers, placeholder curves and "close enough"
strength estimates are the failure mode this rule exists to prevent.

## Code shape

### No comments

CONTRIBUTING is explicit: no comments, because names and structure carry the meaning and
the reason for a change goes in the commit message. The tree matches it — there are no
`//` or `///` lines anywhere under `lib/`. If you feel the urge to explain a block,
rename the thing or extract the function instead; if you need to record *why*, that is
commit-message and issue territory.

### Prefer small widgets and pure functions

CONTRIBUTING's house style asks for this because the suite is plain `flutter_test` and
fast. A widget that can be built from plain values is a widget that can be pumped in a
test without a store, a timer or a plugin; the pure helper behind it needs no binding at
all. When a screen method grows branches that do not touch the framework, move the
branches out and leave the screen to lay out the result.

## Catalogue data

### Adding an exercise means adding its alias line

The catalogue is `catalog/exercise_catalog.dart`, and `catalog/exercise_aliases.dart` is
the flat map that lets someone find an exercise by the name another app gives it —
CONTRIBUTING asks for one line per exercise there. Ids and names must stay unique and
every exercise needs a real muscle, equipment and difficulty, so pick the stable id first
and let the display name follow. Import paths (Hevy, Strong, Lyfta, FitNotes, openGym)
depend on those aliases, which makes this cheap to do and expensive to retrofit.

## Tests

### Every change ships a test

CONTRIBUTING: "Add a test with your change." The suite is plain `flutter_test` with no
golden-image pipeline, so the cost of a test is genuinely low and the habit is what keeps
350+ assertions passing as the app grows. Prefer asserting observable behaviour — a
logged set, a formatted string, a screen that pumps without an exception — over asserting
internal wiring that no user can see.

### A test must pass in CI, not just on your machine

`test/fixtures/` is gitignored, and the suite acknowledges it: `stats_realdata_test.dart`
skips when `test/fixtures/seed_backup.json` is absent. Do not add a test whose only path
to green depends on a local fixture, a developer's `doc-personal/` or `tool/` directory,
or a checked-out media file. If a test cannot run without unpublished data, it has to
skip loudly and the behaviour it covers needs a synthetic counterpart.

## Releases

### The release build is reproducible; do not adjust it casually

The CI workflow pins `FLUTTER_VERSION` and says why: F-Droid extracts that exact value so
its build matches upstream, and the release job builds with `--split-debug-info` while
deliberately *not* passing `--build-name` or `--build-number` so the version comes from
`pubspec.yaml` alone. Changing the Flutter pin, the build flags or the version scheme is
a coordinated decision with the F-Droid recipe, not a drive-by fix. If a change seems to
need one of those knobs, raise it in the issue first.

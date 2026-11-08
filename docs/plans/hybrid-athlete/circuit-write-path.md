# Circuit write path through the training log

Spec: `docs/plans/hybrid-athlete/spec.md` (Repository — "The repository owns
every write for both kinds … Callers stop touching either store") · ADR:
`docs/adr/0004-upstream-boundary-is-delegation.md` · seam:
`docs/plans/one-training-log.md`.

## Why

`logCircuit` in `lib/state/circuit_state.dart` still wrote the gym store
directly: it appended to `sessions`, sorted, saved health data and ran its own
tail. The live session finish already went through the training log. So a
circuit was the last single-session caller touching the store behind the
repository's back, and it did not get the same after-save work.

## What changes

- **`lib/state/workout_state.dart`** — `fileSession` becomes the private
  `_storeSession`: add, sort, health save, persist, refresh widgets, sync the
  train reminder, refresh awards, notify once. The live extras (rotation, filed
  session, photos, summary highlights, level-up offer) move into `finishSession`
  itself, before it calls the seam. `fileSession` disappears; it had no other
  caller.
- **`lib/state/fit_state.dart`** — wires `saveSession: _storeSession`.
- **`lib/state/circuit_state.dart`** — `logCircuit` builds the session and calls
  `TrainingLog.instance.saveSession(entry)`. Its private tail goes away.

## Decisions

- **One adapter, not two.** The live extras are state updates for the session
  screen, not a different store write, so they belong to `finishSession`; the
  repository keeps a single plain session save. A second adapter named
  "finished session" hid the difference and let a caller reach the wrong one.
- **The circuit must not take the live extras.** They write `levelSeen` (the
  level-up hint) and the summary fields. A circuit has no summary screen, so
  taking them would mark a hint as shown without showing it. A test now asserts
  `filedSession` and `summaryPrs` stay untouched.
- **Order.** Before this change the live path added the session, then ran the
  extras, then persisted. The extras now run before the add. This is equivalent:
  `_computeSummaryHighlights` and `_offerLevelUp` both skip the entry by
  identity, and no extra persists or notifies on its own. The single persist and
  the single notification stay in `_storeSession`'s tail.
- **The circuit gains the shared tail.** Its old tail omitted
  `syncTrainReminder`; the shared one includes it, matching every other saved
  session.
- **The import path stays the explicit merge.** `importParsedSessions` keeps its
  own store write because it merges a set and knows the provenance.
- **Left as follow-ups, not this slice:** `saveSession` is still void and does
  not reject a second strength activity at the same start (the spec's `save`
  contract; the same gap exists for the live finish), and the restore path at
  `fit_state.dart:1386` still writes `sessions` directly. The live path also
  still sets the summary fields before the persist, so a failed persist would
  leave a summary for an unsaved session.

## Tests

- `test/circuit_test.dart`: the existing shape/grouping cases; a seam case that
  swaps `TrainingLog.instance` for a recording plain-save adapter and asserts
  the adapter received the entry; a real-wiring case that logs a circuit,
  reloads from the store and finds it; a case that a circuit leaves
  `filedSession` and `summaryPrs` untouched.
- `test/log/writes_test.dart` keeps its single `saveSession` delegation case.
- Full `flutter test` and `flutter analyze`.

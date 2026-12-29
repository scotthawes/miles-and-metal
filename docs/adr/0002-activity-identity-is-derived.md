# ADR 0002 — An activity is identified by its kind and start

Status: accepted 2026-11-07
Context: the hybrid-athlete spec (`docs/plans/hybrid-athlete/spec.md`) and
ADR 0001 (two stores, one seam).

## Decision

An Activity is identified by `kind:startMs` — `strength:1793987409383` or
`cardio:1793987409383` — and no identifier is written to either store. A run's
stored id (`run-<startMs>`) stays on its payload for file access; a session's
start is already derivable as its date minus its duration.

## Why

The spec fixes both on-disk formats: runs are files named by id, sessions are an
array in the preferences blob with no id field. Writing a generated id into both
would mean a schema migration on each store, a second migration to roll it back,
and a change to data the running feature promised not to touch (spec invariant
3). Deriving the identity keeps the migration a move between in-memory models.

The trade-off is that identity is not opaque: two activities of the same kind
that start at the same millisecond are the same activity. That is acceptable
because the app creates at most one activity per start instant — a run's id is
already its start time, and two sessions cannot share a start without sharing an
end and a duration.

## Consequences

- Summaries can key on identity without loading a payload.
- Renaming an activity does not change its identity; deleting and recreating it
  at the same start would, which is the intended meaning of "the same activity".
- A future stored-id migration remains possible, but is not needed for the
  unified model and is out of scope here.
- Any import path must refuse two activities of the same kind with the same
  start, or merge them explicitly.

## Alternatives considered

- **Persist a generated id**: cleaner identity, but changes both schemas and the
  migration becomes destructive, against the spec's "old stores readable for a
  release".
- **Bare start timestamp without kind**: collides silently between a run and a
  session that start together, which is exactly the case this model exists to
  represent.

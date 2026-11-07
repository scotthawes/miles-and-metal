---
id: 09-upstream-boundary
title: "Upstream boundary and the shared-file edit budget"
type: grilling
state: open
assignee:
blocked_by: []
---
## Question

Decide which files may change and which must stay upstream-shaped for the hybrid
model to remain upstreamable: new modules versus edits to `fit_state.dart`,
`stats_state.dart`, `home_screen.dart`, `progress_screen.dart`,
`history_screen.dart`, `models/workout.dart`.

Say what happens when a shared screen must render a hybrid summary: adapter in a
new folder, a one-line delegation from the shared screen, or a fork-local
replacement. The answer is a file-level boundary the plan can be checked
against.

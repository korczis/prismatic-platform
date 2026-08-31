# Milestone

Mix tasks of the milestone execution protocol (`mix milestone.*`). They are thin CLIs over
`Prismatic.Milestones`; nothing here talks to GitLab directly.

_Path: `apps/prismatic/lib/mix/tasks/milestone`_

## Navigation

- **Parent**: [tasks/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Modules

- `Mix.Tasks.Milestone.Validate` — `mix milestone.validate <key>`: findings, DAG, ready work, autonomy verdict
- `Mix.Tasks.Milestone.Inspect` — `mix milestone.inspect <key> [--remote]`: status, issues, dependencies,
  execution candidates, evidence gaps, drift
- `Mix.Tasks.Milestone.Sync` — `mix milestone.sync <key> [--apply]`: dry-run plan or idempotent projection
- `Mix.Tasks.Milestone.New` — `mix milestone.new <key>`: spec skeleton
- `Mix.Tasks.Milestone.Shared` — bootstrap without booting the platform, loading, text rendering

Usage guide: `docs/architecture/milestones/README.md`.

[Up to prismatic](../../../../README.md)

# prismatic_dev/lib/prismatic_dev/validation

> Internal modules of the canonical validation graph (EPIC 1).

- `node.ex` — `Node`: id, profile, requires/supersedes, applicability, command, class
- `profiles.ex` — `Profiles`: THE registry; the only place profile meaning is defined
- `graph.ex` — `Graph`: registry validation, deterministic topo order, scope-aware plan
- `scope.ex` — `Scope`: changed files → owning apps → reverse-closure affected apps
- `executor.ex` — `Executor`: sequential run, blocking/advisory, dependency skips
- `evidence.ex` — `Evidence`: schema-versioned JSON run records (native `JSON`)
- `port_runner.ex` — `PortRunner`: subprocess execution with hard deadlines
- `git_env.ex` — `GitEnv`: scrubbing of the GIT_DIR leak class (#1929)

Parent: [`../README.md`](../README.md)

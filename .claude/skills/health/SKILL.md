---
name: health
description: Check production/staging system health, read and pattern-match Fly.io application logs, and debug stuck Epistemic Investigation runs (RunCoordinator, phase/status mismatches). Use for diagnosing a live-system problem, not for local dev-environment setup (see env-check for that).
argument-hint: [status | logs | investigation <run-id>]
---

# /health — System Health & Diagnostics Hub

Single entry point for runtime health checks, log analysis, and investigation-run
debugging on staging/production. Absorbs the former `log-analyze` and
`debug-investigation` skills.

## Subcommand routing

| Input | Action |
|-------|--------|
| `/health` or `/health status` | Run STATUS checks below |
| `/health logs [--errors\|--crashes]` | Run LOG ANALYSIS below |
| `/health investigation <run-id>` | Run INVESTIGATION DEBUG below |

---

## STATUS

```bash
mix health.score               # human-readable platform health score
mix health.score --json        # JSON output for dashboards
mix health.score --min 60      # non-zero exit if score < 60 (CI gating)

mix production.health          # one-time production health check
mix production.health --watch --interval 10   # continuous monitoring
mix production.health --verbose                # detailed component status

just production-status         # smoke check against production (scripts/validate-production.sh smoke)
just smoke-test staging        # same, against staging
```

Real HTTP health endpoints (`apps/prismatic_web/lib/prismatic_web/router.ex`):

| Endpoint | Purpose |
|----------|---------|
| `GET /health` | `ApiController.health` — deployment monitoring, relaxed rate limit |
| `GET /health.json` | `HealthController.index` — JSON health payload |
| `GET /health/live` | `HealthController.live` — Kubernetes-style liveness probe |
| `GET /health/ready` | `HealthController.ready` — readiness probe |

```bash
curl -sf https://prismatic-platform.com/health | jq .
curl -sf https://prismatic-platform.com/health/ready
fly status --app prismatic-prod
```

Supervision-tree health (see `supervisor-ops` for full detail):

```bash
mix supervisor.tier2 status      # Tier-2 critical-service health
mix supervisor.tier2 score       # platform health score from supervision layer
```

---

## LOG ANALYSIS

```bash
fly logs --app prismatic-prod                    # live production logs
fly logs --app prismatic-staging                 # staging logs
fly logs --app prismatic-prod --instance <id>     # filter by machine
fly logs --app prismatic-prod --no-tail | grep -i "<pattern>"
```

### Error categories to grep for

| Category | Pattern | Severity |
|----------|---------|----------|
| Crash | `** (EXIT)`, `GenServer terminating` | Critical |
| DB error | `Postgrex.Error`, `DBConnection.ConnectionError` | High |
| Timeout | `timeout`, `Task.await/2` | High |
| HTTP error | `500`, `502`, `503` | High |
| Warning | `[warning]`, `[warn]` | Medium |
| Deprecation | `deprecated`, `will be removed` | Low |

### Pattern detection worth doing manually

- **Recurring errors** — same message > 3 times in the window; grep + count, don't eyeball.
- **Error storms** — spike vs. baseline; compare `fly logs` volume across two windows.
- **Connection exhaustion** — repeated DB pool timeout lines.
- **N+1 queries** — near-identical `Postgrex` query lines in a tight sequence.

For each error found, report: type/message, stack trace (file:line), frequency,
first/last occurrence, affected module, and the smallest viable fix.

Key paths: `config/config.exs` (Logger section), `apps/prismatic_telemetry/`.

---

## INVESTIGATION DEBUG (Epistemic Investigation runs)

Debug stuck or crashing Epistemic Investigation runs — `RunCoordinator`, MCP context, or
agent-orchestration failures. Real modules:
`apps/prismatic/lib/prismatic/investigations/run_coordinator.ex`,
`apps/prismatic/lib/prismatic/investigations/epistemic_run.ex`.

```bash
# 1. Machine up?
fly status --app prismatic-prod
fly machine start <machine-id> --app prismatic-prod

# 2. Supervisor/coordinator alive?
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  IO.inspect(Process.whereis(Prismatic.Investigations.Supervisor), label: :supervisor)
  IO.inspect(Process.whereis(Prismatic.Investigations.RunCoordinator), label: :coordinator)
"'

# 3. Find the run
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  run = Prismatic.Repo.get(Prismatic.Investigations.EpistemicRun, \"<run-id>\")
  IO.puts(\"Status: #{run.status}\")
"'

# 4. Start / resume it
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  Prismatic.Investigations.RunCoordinator.start_run(\"<full-run-id>\")
"'
```

### Phase -> status mapping

RunCoordinator drives 8 phases into the `Ecto.Enum` `status` field: `:init`/`:agent_selection`
-> `:initializing`, `:osint_collection` -> `:collecting`, `:ir_analysis` -> `:analyzing`,
`:quality_validation` -> `:validating`, `:report_synthesis` -> `:synthesizing`,
`:completion`/`:cleanup` -> `:completed`. Valid status values: `pending`, `initializing`,
`collecting`, `analyzing`, `validating`, `synthesizing`, `completed`, `failed`, `cancelled`.

### Known failure classes

- **`FunctionClauseError` in `phase_to_status/1` or `mcp_topic_for_phase/1`** — a phase
  used by `RunCoordinator` has no matching clause; add it in `epistemic_run.ex` /
  `mcp_context_manager.ex`.
- **`Ecto.ChangeError` for status** — a phase mapped to an invalid enum value; fix the
  mapping, not the schema.
- **`update_run_progress/4` `FunctionClauseError`** — caller passed a `run_id` string
  where a `%EpistemicRun{}` struct was expected; use `Storage.update_run_progress/4`
  instead, which accepts the string form.
- **`#Ecto.Association.NotLoaded<...>`** — missing `preload:` in the query.
- **PubSub `unknown registry`** — wrap the broadcast in `try/rescue` if PubSub isn't
  guaranteed to be running in that context.

Success criteria: machine started and healthy, supervisor processes alive, run
transitions to a real `status` other than `pending`, no new errors in `fly logs`.

---

## Rules

- Always start with `fly status` — a stopped machine explains most "stuck run" reports.
- Prefer `mix production.health --verbose` over eyeballing raw logs for a first pass.
- Escalate CRITICAL log findings before investigating individual runs.
- This skill diagnoses running systems; it does not deploy or roll back (see `deploy`).

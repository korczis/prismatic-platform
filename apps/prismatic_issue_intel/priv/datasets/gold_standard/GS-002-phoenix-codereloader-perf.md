# GS-002 — Phoenix.CodeReloader 215ms/req elimination via runtime plug wrapper

> 🇨🇿 **Manažerské shrnutí**: V dev modu se `Phoenix.CodeReloader` účastnil každého requestu i pro `/health`, což přidávalo 215 ms na jeden request. Wrapper `DevReloaders` + env-gate `DISABLE_DEV_RELOADERS=1` snížil čas na 0.7 ms.

**ID**: GS-002
**Source commit**: `55d6194ba4` — `perf(web): eliminate Phoenix.CodeReloader 215ms/req in performance.check`
**Severity**: P1
**Type**: bug (performance regression)
**Pattern**: perf
**Quality score**: 91 / 100
**Verdict**: gold

---

## Description

### What

`mix performance.check` baseline measured `/health` at 218.4 ms (p50)
when target is < 10 ms. Flamegraph identified `Phoenix.CodeReloader.reload!/1`
as the dominant frame (215 ms of compile + reload work per request).

### Why

`PrismaticWeb.Endpoint` mounted `Phoenix.CodeReloader` unconditionally in
dev — the plug walks the entire compile graph on each request, even for
non-LiveView routes. There was no opt-out path even when no source files
had changed.

### Current behavior

* `/health`: 218.4 ms (target < 10 ms)
* `/api/v1/health`: 180 ms (target < 10 ms)
* Dev-loop pain: each LiveView reload paid the same tax

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `PrismaticWeb.Endpoint` | `apps/prismatic_web/lib/prismatic_web/endpoint.ex:21` | high |
| `PrismaticWeb.DevReloaders` (new) | `apps/prismatic_web/lib/prismatic_web/dev_reloaders.ex:1` | high |
| `mix performance.check` | `apps/prismatic/lib/mix/tasks/performance.check.ex:42` | medium |

## Blast radius

* **Affected systems**: dev request lifecycle, performance.check gate, CI perf budget
* **Worst case**: dev runs slower than prod (already true)
* **Transitive count**: 3
* **External impact**: none (dev-only path)
* **Data at risk**: none

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | Wrapper engages; reloaders skipped if env set | low |
| Hot reload | File changes still trigger compile on first touch | low |
| Missing config | `DISABLE_DEV_RELOADERS` unset → reloaders enabled | low |
| Partial outage | N/A (dev-only) | low |

## Recovery playbook

```bash
# If dev hot-reload breaks:
unset DISABLE_DEV_RELOADERS
just serve  # reloaders re-engaged
mix performance.check  # re-baseline expectations
```

* **Estimated recovery**: 2 min
* **Manual intervention**: false

## Explicit non-goals

* Touch production endpoint configuration (dev-only)
* Refactor `Phoenix.CodeReloader` upstream
* Change LiveView reload semantics

## Autonomous execution

* `safe_for_autonomous_implementation`: true
* `requires_human_review`: true
* `requires_production_validation`: false (dev-only path)
* `requires_migration_supervision`: false

## Linked context

* **Memory**: `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md`
* **Test**: `apps/prismatic_web/test/prismatic_web/dev_reloaders_test.exs`
* **Telemetry**: `[:phoenix, :endpoint, :stop]` duration histogram
* **Doc**: `docs/development/performance-budget.md`

## Doctrine compliance

* PERF: violating → compliant (< 10 ms target met)
* TEAM: compliant (no bypass used)
* ZERO: compliant
* TACH: compliant (perf test added)

---

## Quality score breakdown

| Dimension | Score | Notes |
|-----------|------:|-------|
| specificity | 10 | Exact ms numbers, file:line, flamegraph reference |
| evidence_density | 10 | Before/after numbers + target threshold |
| architecture_awareness | 9 | Plug pipeline + runtime wrapper pattern |
| operational_awareness | 10 | Env-gate documented |
| implementation_precision | 9 | New module + endpoint diff scoped |
| rollback_clarity | 8 | `unset` env + just serve |
| runtime_intelligence | 8 | Quadrant matrix sparse (dev-only) |
| traceability_richness | 9 | Memory + test + telemetry + doc |
| linked_context_density | 9 | 4 cross-links |
| ai_agent_execution_readiness | 9 | Bounded scope, safe to automate |
| **Total (weighted)** | **91** | gold |

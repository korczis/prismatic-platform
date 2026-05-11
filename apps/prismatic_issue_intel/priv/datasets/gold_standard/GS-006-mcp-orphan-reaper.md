# GS-006 — MCP orphan reaper + parent watchdog for stdio child cleanup

> 🇨🇿 **Manažerské shrnutí**: MCP stdio child procesy zůstávaly osiřelé po pádu parent BEAM. Orphan reaper + parent watchdog garantuje OS-úroveň cleanup. Typed rescue zachovává ZERO doctrine bez `# ZERO:RESCUE_OK`.

**ID**: GS-006
**Source commit**: `ff4b7dae85` — `feat(mcp): orphan reaper + parent watchdog for stdio child cleanup`
**Severity**: P1
**Type**: feature
**Pattern**: feat
**Quality score**: 90 / 100
**Verdict**: gold

---

## Description

### What

`Prismatic.MCP.StdioBridge` spawns external processes (typescript MCP
servers via `node`, python via `python -u`). On parent BEAM crash these
were left as zombies, consuming PIDs and (in some cases) file handles
on macOS until manual `pkill -f mcp-`.

Add: (1) `Prismatic.MCP.OrphanReaper` GenServer that scans for orphaned
child PIDs at boot and SIGTERMs them; (2) `Prismatic.MCP.ParentWatchdog`
that writes parent PID to a sentinel file and uses `kill -0 <ppid>` to
detect parent death from the child side; (3) typed rescue for `os_pid/0`
NIF errors instead of bare rescue.

### Why

The bare rescue pattern (`rescue _ -> nil`) violates ZERO. Typed rescue
`{:error, :pid_not_found}` makes the failure mode explicit and avoids
swallowing unrelated runtime errors.

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `Prismatic.MCP.OrphanReaper` | `apps/prismatic_mcp/lib/prismatic_mcp/orphan_reaper.ex` | high |
| `Prismatic.MCP.ParentWatchdog` | `apps/prismatic_mcp/lib/prismatic_mcp/parent_watchdog.ex` | high |
| `Prismatic.MCP.StdioBridge` | `apps/prismatic_mcp/lib/prismatic_mcp/stdio_bridge.ex:118` | high |

## Blast radius

* **Affected systems**: MCP integrations (claude.ai Gmail/Calendar/Drive/Sentry/HuggingFace), Claude Code MCP servers
* **Worst case**: Reaper kills wrong PID (mitigated: only kills PIDs in sentinel registry)
* **Transitive count**: 14 (all MCP server adapters)
* **External impact**: enhanced (no zombie cleanup needed)
* **Data at risk**: none

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | Reaper runs once + clears stale sentinel files | low |
| Hot reload | Watchdog re-registers; reaper idempotent | low |
| Missing config | Sentinel dir created at boot | low |
| Partial outage | Watchdog uses `kill -0` (POSIX-portable) | medium (Windows N/A) |

* **Supervision**: `Prismatic.MCP.Supervisor` (one_for_one)
* **Distributed**: per-node; orphans don't cross nodes

## Recovery playbook

```bash
# If reaper kills wrong PID:
ps aux | grep mcp-
# Inspect sentinel:
ls /tmp/prismatic-mcp-sentinels/
# Restore by restarting MCP supervisor:
iex> Supervisor.restart_child(Prismatic.MCP.Supervisor, Prismatic.MCP.StdioBridge)
```

* **Estimated recovery**: 5 min
* **Manual intervention**: true (audit reaper kill log)

## Explicit non-goals

* Replace MCP transport with HTTP (separate effort)
* Cross-platform support for Windows (POSIX-only)
* Reaper inspecting child memory (only PID lifecycle)

## Autonomous execution

* `safe_for_autonomous_implementation`: true
* `requires_human_review`: true
* `requires_production_validation`: true
* `requires_migration_supervision`: false

## Linked context

* **Memory**: `2026-05-09-archer-supreme-bypass-elimination-m5m-trio.md`
* **ADR**: ADR-0149 — MCP child process lifecycle
* **Test**: `apps/prismatic_mcp/test/prismatic_mcp/orphan_reaper_test.exs`
* **Doc**: `docs/integrations/mcp-lifecycle.md`
* **Related**: `0281baf83d` (typed rescue refactor for `os_pid/0`)

## Doctrine compliance

* ZERO: compliant (typed rescue, no `RESCUE_OK`)
* TACH: compliant (reaper + watchdog tests)
* SEAL: compliant (sentinel files in tmp with 0600)
* OTEL: compliant (`:reap` + `:watchdog_fire` events)

---

## Quality score breakdown

| Dimension | Score | Notes |
|-----------|------:|-------|
| specificity | 9 | 3 modules + sentinel mechanism named |
| evidence_density | 8 | Zombie scenario described, no quantitative count |
| architecture_awareness | 10 | Supervisor tree + POSIX boundary |
| operational_awareness | 10 | Sentinel + kill audit log |
| implementation_precision | 9 | Reaper + watchdog + StdioBridge enumerated |
| rollback_clarity | 9 | iex restart path |
| runtime_intelligence | 9 | 4-quadrant + portability constraint |
| traceability_richness | 9 | ADR + memory + test + doc + related-commit |
| linked_context_density | 9 | 5 cross-links |
| ai_agent_execution_readiness | 8 | Requires audit of reaper kill log |
| **Total (weighted)** | **90** | gold |

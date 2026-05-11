# TX-001-after — Bypass APIShield analysis for /api/v1/health* (180ms → 5ms)

> 🇨🇿 **Manažerské shrnutí**: APIShield middleware spotřebovává 175 ms per request pro neškodný health endpoint. Exact + sub-path bypass snižuje latenci z 180 ms na 5 ms při zachování bezpečnostní analýzy pro všechny ostatní cesty.

**Source commit (transformed)**: `0764f7eaa4` — `perf(api): bypass APIShield analysis for /api/v1/health* (180ms → 5ms)`
**Severity**: P1
**Type**: bug (performance regression)
**Pattern**: perf
**Quality score**: 88 / 100
**Verdict**: acceptable→gold

---

## Description

### What

`PrismaticApi.Plugs.APIShield` runs full request-body inspection +
header-shape analysis + rate-limiting state lookup for every request
including `/api/v1/health*`. Total cost: 175 ms p50 on warm node.

### Why

APIShield was introduced as a blanket middleware for OWASP top-10
mitigations. The health endpoint:
* Returns a static JSON payload
* Has no body to inspect
* Has no auth header to verify
* Is called by upstream LB at 1 Hz per node

There is no security benefit; only operational cost.

### Current behavior

* `/api/v1/health`: 180 ms p50 (target < 10 ms)
* APIShield consumes 175 ms (97% of request)
* LB marks node unhealthy if 3 consecutive checks exceed 1 s

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `PrismaticApi.Plugs.APIShield` | `apps/prismatic_api/lib/prismatic_api/plugs/api_shield.ex:42` | high |
| `PrismaticApi.HealthBypass` (new) | `apps/prismatic_api/lib/prismatic_api/health_bypass.ex:1` | high |
| `PrismaticApi.Router` | `apps/prismatic_api/lib/prismatic_api/router.ex:18` | high |

## Blast radius

* **Affected systems**: API request lifecycle, LB health probes, telemetry baseline
* **Worst case**: Health bypass over-matches and skips APIShield for non-health paths
* **Mitigation**: tighten bypass to exact + sub-paths only (see follow-up commit `1fa0a647cb`)
* **Transitive count**: 4
* **External impact**: enhanced (LB stability)
* **Data at risk**: none

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | Bypass evaluated at request time; no warmup | low |
| Hot reload | Stateless plug | low |
| Missing config | Default `["/api/v1/health"]` bypass list | low |
| Partial outage | If APIShield crashes, health still responds | low |

## Recovery playbook

```bash
git revert 0764f7eaa4
mix performance.check  # confirm 180 ms baseline returns
flyctl status -a prismatic-api  # check LB sees node healthy
```

* **Estimated recovery**: 3 min
* **Manual intervention**: false

## Explicit non-goals

* Disable APIShield globally (it protects all other routes)
* Add new auth-aware bypass paths (separate ADR)
* Performance-tune individual APIShield rules

## Autonomous execution

* `safe_for_autonomous_implementation`: true
* `requires_human_review`: true (security boundary)
* `requires_production_validation`: true
* `requires_migration_supervision`: false

## Linked context

* **Follow-up commit**: `1fa0a647cb` (tighten exact + sub-paths only)
* **ADR**: ADR-0145 — APIShield bypass policy
* **Test**: `apps/prismatic_api/test/prismatic_api/health_bypass_test.exs`
* **Telemetry**: `[:phoenix, :endpoint, :stop]` histogram per route
* **Doc**: `docs/operations/api-performance-budget.md`

## Doctrine compliance

* PERF: violating → compliant (< 10 ms target met)
* SEAL: compliant (bypass scope-limited)
* TACH: compliant (regression test added)
* OTEL: compliant (route-tagged telemetry)

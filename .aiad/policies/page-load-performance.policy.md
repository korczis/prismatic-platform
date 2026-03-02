# Page Load Performance Policy

**Version**: 1.0.0
**Last Updated**: 2026-03-01
**Authority**: NO MERCY, NO DOUBTS - P0 ABSOLUTE
**Enforcement**: BLOCKING - merge rejected on violation

---

## Performance Budgets

ALL pages served by the Prismatic Platform MUST meet these non-negotiable thresholds:

| Metric | Hard Limit | Measurement | Enforcement |
|--------|-----------|-------------|-------------|
| **Total page load** | < 250ms | End-to-end server response | BLOCKING |
| **Server-side render** | < 100ms | Phoenix dispatch time | BLOCKING |
| **LiveView mount** | < 150ms | Initial mount callback | BLOCKING |
| **LiveView handle_event** | < 50ms | Event handler execution | BLOCKING |
| **Health check** | < 10ms | `/api/v1/health` endpoint | BLOCKING |

## Enforcement Chain

### Pre-Commit (Phase 4.5)

- **Tool**: `mix performance.check --quick`
- **Scope**: 5 critical routes (health, dashboard, perimeter, osint, academy)
- **Timeout**: 45 seconds
- **Enforcement**: BLOCKING (commit rejected on violation)

### CI/CD Pipeline

- **Tool**: `scripts/ci/performance-gate.sh`
- **Scope**: All 24 monitored routes
- **Timeout**: 120 seconds
- **Enforcement**: BLOCKING (merge rejected on violation)
- **Evidence**: `.aiad/evidence/performance_gate_evidence.json`

### Production Monitoring

- **Tool**: Telemetry events via `PrismaticWeb.Plugs.PerformanceMonitor`
- **Events**: `[:prismatic_web, :request, :duration]`
- **Alert**: P95 > 200ms triggers investigation
- **Enforcement**: ALERTING (production rollback at P99 > 500ms)

## Baseline Management

### Saving Baselines

```bash
mix performance.check --save-baseline
```

Persists current measurements to `.aiad/evidence/performance_baseline.json`.

### Regression Detection

```bash
mix performance.check --check-regression
```

Compares current measurements against baseline. Routes that have degraded
by more than 20% are flagged as regressions.

## Quick Mode

```bash
mix performance.check --quick
```

Tests only the 5 most critical routes for fast pre-commit validation:
1. `/api/v1/health` (10ms budget)
2. `/` (100ms budget)
3. `/perimeter` (100ms budget)
4. `/osint/toolbox` (100ms budget)
5. `/academy` (100ms budget)

## Monitored Routes (24 total)

| Category | Routes | Budget |
|----------|--------|--------|
| **Health** | `/api/v1/health` | 10ms |
| **Dashboard** | `/`, `/dashboard`, `/home` | 100ms |
| **Perimeter** | `/perimeter`, `/perimeter/assets`, `/perimeter/compliance`, `/perimeter/easm` | 100ms |
| **DD** | `/hub/dd`, `/hub/dd/cases`, `/hub/dd/investigate`, `/hub/dd/entities` | 100ms |
| **OSINT** | `/osint/toolbox`, `/osint/toolbox/czech`, `/osint/toolbox/global` | 100ms |
| **Platform** | `/agents`, `/blackboard`, `/mcp`, `/kernel` | 100ms |
| **Learning** | `/labs`, `/academy` | 100ms |
| **Tools** | `/prompts`, `/ide-revamped`, `/llm` | 100ms |

## Violation Levels

| Level | Threshold | Action |
|-------|-----------|--------|
| **V1** | 100-150ms | WARNING - logged, non-blocking |
| **V2** | 150-250ms | ALERT - investigation required |
| **V3** | 250-500ms | BLOCK MERGE - fix required |
| **V4** | >500ms | REJECT + ROLLBACK in production |

## Measurement Methodology

1. Application started via `mix app.start`
2. Global warmup: all routes hit once to initialize lazy-loaded subsystems
3. Per-route warmup: single additional request for stabilization
4. Measurement: single `Phoenix.ConnTest.dispatch` timed via `:timer.tc`
5. Results compared against per-route budget

## Exceptions

None. The 250ms budget applies to ALL routes without exception.

If a route cannot meet the budget:
1. Profile and optimize the route
2. Add caching (ETS, database query optimization)
3. Defer heavy computation to async processes
4. Simplify the LiveView template

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

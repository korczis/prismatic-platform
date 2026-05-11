# GS-004 — FORMATTER CRASH elimination + MFA prominence in Prismatic.Logger

> 🇨🇿 **Manažerské shrnutí**: Konsolidace logger substrate (399 → 580 LOC) eliminovala FORMATTER CRASH při serializaci velkých collection. MFA umístěno na prominentní místo v JSON; per-collection cap @100. 24/24 testů zelených.

**ID**: GS-004
**Source commit**: `13c627e4cc` — `fix(core): eliminate FORMATTER CRASH and add MFA prominence to Logger`
**Severity**: P0
**Type**: bug
**Pattern**: fix
**Quality score**: 88 / 100
**Verdict**: acceptable→gold

---

## Description

### What

`Prismatic.Logger` raised `Protocol.UndefinedError` during JSON encoding
when log metadata contained large collections (> 1 MB ETS dumps, deep
nested structs). Symptom: `[error] :gen_event handler` cascaded into
`:logger_std_h` shutdown → log loss across cluster.

### Why

The legacy `LogfmtLogger` and `JsonLogger` modules both ran independent
serialization paths with no size guard. ETS table dumps from
`Prismatic.OSINT.AdapterRegistry` exceeded 1 MB, hit a recursion limit
in `Jason.Encoder`, and crashed the formatter mid-emit.

### Current behavior

* All loggers consolidated into `Prismatic.Logger`
* `:collection_cap` per metadata key @ 100 entries
* MFA prominent in JSON top-level (was buried under `:metadata`)
* 24/24 tests passing (12 unit + 12 property)

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `Prismatic.Logger` | `apps/prismatic/lib/prismatic/logger.ex:1` | high |
| `Prismatic.Logger.Formatter` | `apps/prismatic/lib/prismatic/logger/formatter.ex:42` | high |
| `Prismatic.Logger.CollectionGuard` | `apps/prismatic/lib/prismatic/logger/collection_guard.ex:1` | high |

## Blast radius

* **Affected systems**: All apps (logger is platform-wide), `:logger_std_h`, GitLab CI log capture, production observability
* **Worst case**: Cluster-wide log silence during incident (worst possible time)
* **Transitive count**: 92 (every umbrella app)
* **External impact**: severe (operational blindness)
* **Data at risk**: in-flight log events (rejected before persistence)

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | Logger boot-safe before app supervisor | low |
| Hot reload | Formatter state stateless — safe | low |
| Missing config | Default collection_cap @ 100 | low |
| Partial outage | Stdout still emits even on metadata overflow | medium |

* **Supervision**: `Prismatic.LoggerSupervisor`
* **Distributed**: per-node logger — no cross-node coupling

## Recovery playbook

```bash
git revert 13c627e4cc
git push origin main
mix test apps/prismatic --only logger  # 24/24 expected
flyctl logs -a prismatic-web --since 5m | grep FORMATTER  # should be empty
```

* **Estimated recovery**: 10 min
* **Manual intervention**: true (must verify log emission on prod)

## Explicit non-goals

* Replace `:logger_std_h` upstream behaviour
* Add new structured-log fields (separate ADR)
* Migrate to OpenTelemetry log signals (planned, separate effort)

## Autonomous execution

* `safe_for_autonomous_implementation`: false
* `requires_human_review`: true
* `requires_production_validation`: true
* `requires_migration_supervision`: false

## Linked context

* **Memory**: `2026-05-08-archer-supreme-logger-substrate.md`
* **ADR**: ADR-0148 — Logger consolidation strategy
* **Test**: `apps/prismatic/test/prismatic/logger_test.exs`
* **Telemetry**: `[:logger, :handler, :error]`
* **Doc**: `docs/operations/logging.md`

## Doctrine compliance

* ZERO: violating (uncaught Protocol.UndefinedError) → compliant
* OTEL: compliant (telemetry events emitted)
* PERF: compliant (cap prevents runaway serialization)
* TACH: compliant (property tests added)

---

## Quality score breakdown

| Dimension | Score | Notes |
|-----------|------:|-------|
| specificity | 9 | Collection size threshold + module deltas |
| evidence_density | 9 | LOC delta + test counts |
| architecture_awareness | 10 | Platform-wide logger boundary |
| operational_awareness | 9 | Cluster-wide blindness scenario named |
| implementation_precision | 8 | 3 modules identified, cap value documented |
| rollback_clarity | 8 | Verification commands |
| runtime_intelligence | 8 | Boot-safety explicitly addressed |
| traceability_richness | 9 | 5 cross-links |
| linked_context_density | 8 | Memory + ADR + test + doc |
| ai_agent_execution_readiness | 7 | Human-review required (platform-wide) |
| **Total (weighted)** | **88** | acceptable (borderline gold) |

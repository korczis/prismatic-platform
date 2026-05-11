# GS-001 — KuzuDB SIGSEGV eradication via env-gate + fallback path

> 🇨🇿 **Manažerské shrnutí**: Transmute-induced use-after-free v KuzuDB NIF způsoboval SIGSEGV během smoke testů. Oprava nasazena přes env-gate `KUZU_ENABLED` + `transaction/3` fallback head clause. 5/5 stress run zelený, 14 timeoutů → 0.

**ID**: GS-001
**Source commit**: `f06e786a2f` — `fix(storage): eliminate KUZU SIGSEGV via env-gate + fallback path`
**Severity**: P0
**Type**: bug
**Pattern**: fix
**Quality score**: 93 / 100
**Verdict**: gold

---

## Description

### What

`Prismatic.Storage.KUZU.Adapter.transaction/3` segfaulted intermittently
during `KUZU_ENABLED=false` smoke runs. Crash originated in `kuzu_nif`
`transmute_session_handle/1` reading freed `:erl_nif` resource.

### Why

`fallback_mode: true` branch never short-circuited the NIF call — the
session handle was still passed to native code after the session had been
purged. Result: use-after-free SIGSEGV under hot-reload + stress.

### Current behavior

* `mix test apps/prismatic_storage_kuzu` produced 14 timeouts in 5 runs
* `dmesg` showed `beam.smp[<pid>]: segfault at 0x18 ip ...kuzu_nif.so`
* `KUZU_ENABLED != "true"` should already disable the path; it didn't

---

## Affected modules

| Module | File | Confidence |
|--------|------|-----------|
| `Prismatic.Storage.KUZU.Adapter` | `apps/prismatic_storage_kuzu/lib/prismatic_storage_kuzu/adapter.ex:118` | high |
| `Prismatic.Storage.KUZU.Session` | `apps/prismatic_storage_kuzu/lib/prismatic_storage_kuzu/session.ex:47` | high |
| `:kuzu_nif` (Rustler) | `native/kuzu_nif/src/lib.rs:212` | medium |

## Blast radius

* **Potentially affected systems**: KUZU graph queries, DD entity persistence, ContractTest harness, CI test stage
* **Worst case**: BEAM-wide SIGSEGV mid-test → silent test data corruption + flaky CI
* **Transitive module count**: 7
* **External consumer impact**: degraded (DD investigation pipelines)
* **Data at risk**: ETS-cached graph nodes (re-readable from PG)

## Runtime state

| Scenario | Expected | Risk |
|----------|----------|------|
| Cold startup | `KUZU_ENABLED=false` → no NIF load | low |
| Hot reload | Session handles invalidated cleanly | high (regression site) |
| Missing config | Fallback path engages | high (current bug) |
| Partial outage | Graph queries return `{:fallback, nil, true}` | medium |

* **Supervision impact**: `Prismatic.Storage.KUZU.Supervisor`
* **Distributed**: per-node isolation; no split-brain (single-node by design)

## Recovery playbook

```bash
# Failure mode: fix re-introduces hot-reload SIGSEGV
git revert f06e786a2f
git push origin main
mix test apps/prismatic_storage_kuzu --only stress  # verify 5/5 green
flyctl status -a prismatic-api
```

* **Estimated recovery**: 6 min
* **Manual intervention**: false

## Explicit non-goals

* Rewrite `kuzu_nif` Rustler shim (working as designed)
* Migrate KUZU storage to a different graph engine
* Add KUZU to default CI matrix (still opt-in)

## Autonomous execution

* `safe_for_autonomous_implementation`: false
* `requires_human_review`: true
* `requires_production_validation`: true
* `requires_migration_supervision`: false

## Linked context

* **Doc**: `docs/stabilization/2026-05-08-kuzu-sigsegv.md`
* **ADR**: ADR-0142 — KUZU as opt-in storage adapter
* **Test**: `apps/prismatic_storage_kuzu/test/kuzu_stress_test.exs`
* **Memory**: `2026-05-08-archer-supreme-kuzu-sigsegv-eradication.md`
* **Telemetry event**: `[:prismatic, :storage, :kuzu, :transaction]`

## Doctrine compliance

* ZERO: violating → compliant (env-gate eliminates path)
* TACH: compliant (5/5 stress added)
* SEAL: compliant
* PERF: compliant
* RDME: compliant (CHANGELOG updated)

---

## Quality score breakdown

| Dimension | Score | Notes |
|-----------|------:|-------|
| specificity | 10 | Exact crash site, commit ID, ip address |
| evidence_density | 10 | dmesg + mix test output + 5/5 stress |
| architecture_awareness | 9 | NIF boundary + supervisor impact |
| operational_awareness | 9 | env-gate documented |
| implementation_precision | 9 | Specific fallback head clause |
| rollback_clarity | 9 | git revert + verification commands |
| runtime_intelligence | 10 | Full 4-quadrant matrix |
| traceability_richness | 10 | ADR + doc + memory + test |
| linked_context_density | 9 | 5 cross-links |
| ai_agent_execution_readiness | 8 | Marked `requires_human_review` |
| **Total (weighted)** | **93** | gold |

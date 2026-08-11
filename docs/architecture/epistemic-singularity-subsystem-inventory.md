# Epistemic Singularity — Deep Subsystem Inventory

> Produced 2026-07-15 by an 8-agent read-only orchestration (disjoint scopes). Complements the
> [equivalence matrix](./epistemic-singularity-equivalence-matrix.md) and
> [evidence ledger](./epistemic-singularity-consolidation-evidence.md) with per-subsystem depth.
> Claim level (§31): all rows OBSERVED via file:line (agents traced call sites); dispositions INFERRED.

## 1. Headline — the platform runs SEVERAL parallel autonomy stacks, mostly dead or fake

| Stack | Wiring | Reality |
|-------|--------|---------|
| `ErrorIntelligence` + `Singularity.{RemediationRegistry,LessonsLearned,SupervisionIntrospector}` | **LIVE, supervised** | The real self-healing loop. Canonical survivor (ADR-025). |
| `Auto.*` pipeline | LIVE but **idle** (`application_supervisor.ex:308-309`, no flag) | Real intake/report; **no-op implement** (`coordinator.ex:247`); unsafe `git add -A`. |
| `Autoevolve.*` (24 mod) | **UNSUPERVISED / dead-as-wired** | Only `QualityGates` has a live caller. Rest = `:rand`/`:simulated` theater. |
| `SEADF.*` (17 mod) | **gated-DEAD** (`seadf_enabled=false`, never set true; off in test) | Legacy shell that itself boots the newer `Autonomous.*` stack. |
| `Evolution.*` (35 mod) | mostly on-demand (mix/web), few supervised | `Unified.fix_*` = detection-reported-as-fixes; 3 always-success stubs. |
| `Epistemic.*` (verdict/FP/invariants) | **dead island** (no prod callers) | Some standalone fns reusable for Finding confidence / Verifier. |
| `AutoHealing` (890 ln) | **not supervised** | 3 callers; 2 are hard web deps (`/autoheal` UI+API). |
| `Autonomous.*` (development_engine, evolution_coordinator, learning_memory_server, trigger_engine) | partly LIVE | Newer stack SEADF delegates to — separate follow-up inventory. |

**Consequence:** most "autonomy" is dead code or fabricated results. Deleting/quarantining it is the
mission's entropy win; the real loop (`ErrorIntelligence`) is small and already canonical.

## 2. Fake-work catalog (§26 remove; §49 adversarial-review targets)

Detection-reported-as-remediation / `:rand`-as-metrics / `:simulated` / always-success stubs — all with
active or supervised reachability, so they can report false success:

| Kind | Location (file:line) |
|------|----------------------|
| counts-as-fixes | `evolution/unified.ex:122,388,404,420,437,482-489,504-510,521-524,543-549,563,573` |
| always-success stubs (plan/validate/apply) | `evolution/{planner,validator,applicator}.ex` (chained at `autonomous_engine.ex:445-447`) — **validator always `valid: true`** |
| `:rand`-as-metrics | `autoevolve/cross_domain_evolver.ex:644`, `autoevolve/acceleration_core.ex:460-561`, `autoevolve/meta_evolution/genetic_operations.ex:439-441`, `.../level1.ex:422`, `.../orchestrator.ex:199`, `seadf/self_mod/evolution_engine.ex:624+`, `seadf/cross_domain_innovator.ex:751,760` |
| `:simulated` outcomes | `autoevolve/meta_evolution/level2.ex:131,141`, `level3.ex:99`; `autoevolve/gitlab_writeback.ex:551,586,594`; `autoevolve/coverage_enforcement.ex:698,765` |
| stubs returning canned data | `autoevolve/meta_evolution/{genetics.ex:12,mycelial.ex:12}`, `autoevolve/scoring_model.ex:856`, `seadf/pipeline.ex:531-556` |
| coherence theater (dead) | `singularity.ex:246,282,480` (hardcoded 0.95/0.85); `singularity_live.ex` (`:rand`) |
| hardcoded probabilities | `seadf/level3_self_healing.ex` (0.95/0.90, `last_quality_score: 100.0`) |
| **silent no-op timeout** | `auto/executor.ex:106,125` — `System.cmd(..., timeout: @test_timeout)` — `System.cmd/3` has **no `:timeout` option** (ignored), so the runner is NOT bounded and the `rescue RuntimeError` "timeout" clauses (`:115-119,:135-139`) are dead code. Corrected by the shared `Singularity.TestRunner` (async_nolink + real bound). |

Ironic: `autoevolve/reality_artifacts.ex:7-8` defines "AXIOM: NO FAKE SUCCESS / EVIDENCE MUST BE NON-SIMULATED".

## 3. Scheduler consolidation (§15 — one owner per responsibility)

~35 independent periodic triggers found. Major duplicate fan-out to collapse:

| Responsibility | Duplicate schedulers | → canonical owner |
|----------------|----------------------|-------------------|
| evolution cycle | `autonomous_coordinator:519` (300s), `mycelium/node:837` (30min), `living/self_evolution:678` (10min), `living/living_intelligence:354` (15min), `living/mendel_ir_evolution:482` (5min), `autoevolve/realtime_adapter:997` (60s), `mendel:429` (5s) | autonomous_coordinator (already health-gated) |
| health check | `autonomous_coordinator:515`, `health_monitor:360`, `mycelial_hub:341`, `societies/runtime/coordinator:544`, `agent_society:315`, `autoevolve/realtime_adapter:993` (all ~30s) | health_monitor |
| coherence | `singularity:100` + `mycelium/epistemic_graph/coherence_loop:262` (both 30s) | one loop |
| MCP health | `mcp_coordinator:402` (5m) + `mcp_bridge:238` (30s) | one |
| cleanup/maintenance | `disk_janitor:226`, `logging:653`, `hypergraph/engine:969` + `temporal_memory:911` (both 1h) | one janitor |
| repair dispatch | `societies/repair_queue:404` (60s) + `societies/orchestrator:649` (5s) | one |
| Oban config | 3 divergent `config :prismatic, Oban` blocks (`config.exs:200`, `performance_optimizations.exs:87`, `database_performance_revolution.exs:54`) | one config |

## 4. Doctrine enforcement discrepancies (§24 → findings)

`core.hooksPath=.githooks`; canonical engine `mix check.doctrines` (`doctrines.ex`, `@all_pillars`=20, raises on any fail — **no advisory tier in code**). Key discrepancies:

1. **Advisory/blocking two-tier is documented but does not exist** — `pre-commit.d/README.md:13-39` claims 12 blocking + 5 advisory; code raises on any (`doctrines.ex:137-139`). OTEL/GITL/KNOW/M5M/NLLB labeled "advisory" but blocking in CI.
2. **DOCS pre-commit gap** — hook comment + README claim DOCS in pre-commit; `check.precommit` (`mix.exs:521`) lists 8 pillars, omits `docs` (CI-only).
3. **8 vs 17 pre-commit-vs-CI mismatch** — NWB/FLLM/OTEL/M5M/NCLB/GITL/KNOW/NLLB/DOCS CI-only.
4. **~30 orphaned `pre-commit.d/*` scripts** never run (live hook calls only `mix` + `44/47-burl/48`). README claims a fallback loop that doesn't exist.
5. **commit-msg.d not dispatched** — `10-gitl-issue-linkage`/`20-worktree-tag-suggest` never run.
6. **MLOC registered nowhere** — module+policy+hook exist, absent from `@all_pillars` → dead enforcement.
7. **NMSC/ORCH/TEAM in `@all_pillars` but excluded** from both precommit+ci lists → only bare `mix check.doctrines` runs them (nothing does).
8. **ORCH enforcement-without-policy**; **SCTX policy+hook exist but unwired**.
9. **CZE/BURL/CDUP live outside the canonical engine** (bash-only, divergent from single-source design).
10. **Pillar-count drift**: README "18", moduledoc "17", `@all_pillars` 20 — three inconsistent counts.

## 5. Reuse map — what feeds the canonical loop (composition, not rewrite)

| Loop step | Reuse (existing, real) |
|-----------|------------------------|
| observe/normalize (runtime) | `ErrorIntelligence.IngestionServer`+`PatternTracker`+`SupervisionIntrospector`; `Auto.Picker` (GitLab intake) |
| observe (code/test) | `Adapters.Test` (new, Phase 5); `evolution/analyzer.ex` (real compile/credo/test detector); `Auto.Executor` runner |
| classify/confidence | `epistemic/false_positive_detector` sparsity scoring; `epistemic/observer_models.get_weights/1` |
| authorize/gate | `epistemic/invariants.check_output_safety/1` (map clause → emit/downgrade/suppress) |
| execute (real file mutation) | `evolution/autonomous_pattern_applicator.ex` (read→regex→write→rollback) |
| verify | `Auto.Executor` (compile/test/doctrine runner); `epistemic/verdict_artifact_enforcer.{validate_evidence_chain,required_evidence_count}/*` (standalone); `seadf/quality_guardian` |
| record/outcome | `ErrorIntelligence.Remediation` (durable); `Auto.GitLabSync` (reporter) |
| learn | `Singularity.LessonsLearned` |
| telemetry | reuse `[:prismatic, <domain>, <subject>, <verb>]` convention (error_intelligence/healing) |

## 6. Deletion ledger (updated — measurable entropy reduction, §9)

**DELETE (dead + fake, no live caller)**: `singularity.ex` coherence (490), `singularity/epistemic_layers.ex` (705), `autoevolve/{acceleration_core,cross_domain_evolver,meta_evolution/{genetic_operations,genetics,mycelial}}`, `evolution/{telemetry,performance,coordination,parameter_genome,evolution_rate_controller,gen15_mycelial_network,pattern_library}.ex`, `evolution/{planner,validator,applicator}.ex` (always-success stubs), `seadf/self_mod/evolution_engine`, `seadf/{cross_domain_innovator,file_watcher}`.

**QUARANTINE (dead/test-only, decide later)**: most `autoevolve/meta_evolution/*`, `autoevolve/{prediction_engine,realtime_adapter,invariant_enforcer,formal_types,reality_artifacts}`, `evolution/mechanisms/{darwinian,mendelian,mycelial}`, `evolution/{autonomous_engine,platform_evolution}`, `seadf/self_mod/{safety_validator,test_generator}`.

**BLOCKED-DELETE (migrate callers first)**: `AutoHealing` (web `/autoheal` UI+API), `singularity_live.ex` (route).

**KEEP/WRAP→adapter**: `Autoevolve.QualityGates`, `SEADF.QualityGuardian`+`CodeGenerator`, `evolution/{analyzer,executor,autonomous_pattern_applicator,invariant_engine}`, `Auto.{Picker,GitLabSync,WorkItem,Executor-runner}`.

**Rough deletable/quarantinable footprint**: 40+ modules across autoevolve/seadf/evolution/singularity — a large entropy reduction once the canonical loop absorbs the ~8 real reusable pieces above.

## 7. Next (per CONTINUE.md)

This inventory feeds Phase 6 (collapse) and Phase 9 (deletion). The immediate bounded step remains the
Phase 5 wedge closure (Verifier → Executor → ControlLoop → e2e), NOT bulk deletion — delete only after
the canonical loop demonstrably replaces a subsystem (§28, §42 strangulation).

# Safety Enforcement Inventory

A per-module classification of `apps/prismatic_safety/lib/` into **enforcing**, **advisory** and
**unwired**, as required by [ADR-0111](../adrs/ADR-0111-authority-boundary-for-self-modifying-subsystems.md)
decision 6. Every row is backed by a `path:line` citation that a reader can check without trusting
this table.

Extensive safety code that enforces nothing is worse than no safety code, because it is trusted:
it appears on architecture diagrams, it answers the question "is this guarded?", and it terminates
the investigation that would otherwise have found the gap.

Measured at commit `64a765163f` on 2026-08-28.

## The ladder

ADR-0111 distinguishes five rungs, and a module can occupy a high one while providing no
enforcement at all:

| Rung | Means |
|---|---|
| DOCUMENTED | A moduledoc, README or ADR says the control exists. |
| IMPLEMENTED | The check is written and would produce a correct verdict. |
| SUPERVISED | Some supervisor starts the process, so the check can answer. |
| CALLED | A reachable call site in `lib/` consults it before the action it guards. |
| AUTHORIZED | The caller stops when the answer is a denial, and stops when there is no answer. |

Only AUTHORIZED is enforcement. The three buckets below collapse the ladder into the question that
matters operationally.

## Method

Three facts were established for every module, and the answer was assumed to be "no" until a grep
produced evidence otherwise.

1. **Supervised?** — is the module a child in a supervisor's children list? Searched across every
   `application.ex` and `*supervisor*.ex` in `apps/*/lib`, then repo-wide for the module name.
2. **Called?** — does anything in `lib/` outside the module's own file reference it? Fully-qualified
   references, single `alias` lines, multi-alias `alias Foo.{A, B}` blocks and `alias …, as: X`
   forms were all resolved, and each aliasing file was then re-grepped for `ShortName.` to
   distinguish an actual call from an unused alias. **A mention inside a `@moduledoc`, a comment, a
   doctest or a `test/` file is not a caller** and was excluded explicitly; this repository has a
   documented history of detectors that matched their own documentation.
3. **Does the failure branch deny?** — the call site was read, not inferred. A `rescue`, `catch
   :exit` or `else` arm that yields a permissive value means the answer is no.

Three operational rules were needed to classify consistently, and are stated here so the table is
reproducible rather than a matter of judgement:

- **Process-backed modules that no supervisor starts are UNWIRED**, regardless of how many call
  sites they have. `GenServer.call/3` to an unregistered name exits `:noproc`; the module can never
  answer, so every caller takes its unavailable branch. Supervision is marked `n/a` for pure modules,
  where only the caller test applies.
- **A caller only counts if the calling function is itself reachable.** `ImmutableCore` is called
  from `mycelial_safety_brake.ex:826`, but only from inside `pre_execution_check/2`, which has no
  callers anywhere in `lib/` — so that call site does not rescue `ImmutableCore` from UNWIRED.
- **A module whose whole body delegates to an unstarted process is UNWIRED too**, since it inherits
  the unreachability of its target.

## Summary

| Bucket | Count | Meaning |
|---|---|---|
| ENFORCING | 1 | Called from reachable code in `lib/`, and the denial branch actually prevents the guarded operation. |
| ADVISORY | 8 | Started and called, but the result is logged, broadcast, recorded or scored; nothing is prevented. |
| UNWIRED | 49 | No supervisor starts it, or no reachable caller in `lib/` consults it. Exists only as source. |
| **Total** | **58** | Every `.ex` file under `apps/prismatic_safety/lib/`. |

The 58 files declare exactly 58 modules (one `defmodule` each), so file count and module count agree.

Of the 58, **8 modules appear in any supervisor children list**
(`apps/prismatic_safety/lib/prismatic_safety/application.ex:31,45,48,51,54,57,60,63`), and **7 of
those 8 are behind the `:guardians_enabled` flag** (`application.ex:42`). Only
`Prismatic.Safety.SafetyAuditLog` (`application.ex:31`) starts in every environment.

## Per-module table

Verdict abbreviations: **E** = enforcing, **A** = advisory, **U** = unwired.

| Module | Supervised? | Callers in `lib/` | Failure branch denies? | Verdict |
|---|---|---|---|---|
| `PrismaticSafety` | n/a (pure) | none | n/a — body is `hello/0` returning `:world` (`prismatic_safety.ex:15-17`) | U |
| `PrismaticSafety.Application` | is the app callback, `mix.exs:31` | OTP | No — a failed tree start logs at `:debug` and returns `{:ok, pid}` for a 2-child fallback (`application.ex:97-132`) | A |
| `PrismaticSafety.AtomSafety` | n/a (pure) | 17 sites in `prismatic_web` + `prismatic_osint_sources`, e.g. `controllers/api/perimeter_controller.ex:567`, `live/perimeter/assets_live.ex:58` | Yes — unlisted string never becomes an atom (`atom_safety.ex:346-349`, `:376-381`) | **E** |
| `PrismaticSafety.CrossAppIntegrationMapper` | No | via delegate from `prediction/quality_prediction_engine.ex:1066`; `mix/tasks/integration.map.ex:119` | Unreachable — no supervisor starts it | U |
| `PrismaticSafety.Dependency.AlertSystem` | No | none | n/a | U |
| `PrismaticSafety.Dependency.DependencyQuantifier` | n/a (pure) | none | n/a | U |
| `PrismaticSafety.Dependency.InteractionAnalyzer` | No | aliased at `dependency/metrics_exporter.ex:70`, never called | n/a | U |
| `PrismaticSafety.Dependency.MetricsExporter` | No | none | n/a | U |
| `PrismaticSafety.Dependency.NeuralPatternRecognizer` | No | none | n/a — also aliases the nonexistent `PrismaticSafety.ImmutableCore` (`dependency/neural_pattern_recognizer.ex:54`) | U |
| `PrismaticSafety.NI12MetaEpistemicCircuitBreaker` | No | none — its collaborators are commented out (`ni_12_meta_epistemic_circuit_breaker.ex:159,164`) | n/a | U |
| `PrismaticSafety.TestGeneration.AstAnalyzer` | n/a (pure) | `test_generation/test_generator.ex:85` and `test_templates.ex:301`, both themselves unreachable | n/a | U |
| `PrismaticSafety.TestGeneration.TestGenerator` | n/a (pure) | none in `lib/`; only `test/…/test_generator_test.exs` | n/a | U |
| `PrismaticSafety.TestGeneration.TestTemplates` | n/a (pure) | `test_generation/test_generator.ex:188`, itself unreachable | n/a | U |
| `Prismatic.Safety.AgentChannelRestrictions` | No | `nmnd_coordinator.ex:1004` | No — the call is `GenServer.call` (`agent_channel_restrictions.ex:545-547`) to an unstarted process; the enclosing `rescue` lists only `RuntimeError, ArgumentError, ErlangError` (`nmnd_coordinator.ex:963-964`) and does not catch the `:exit` | U |
| `Prismatic.Safety.AuthorizedWeaponization` | No | none | n/a | U |
| `Prismatic.Safety.AutohealAutoevolveSafetyLimits` | No | `prismatic/autonomous_coordinator.ex:844,859` | Partly — `{:rejected, _}` does block (`autonomous_coordinator.ex:627`), but `:unavailable` returns `:ok` (`:818-821`) and the process is never started, so the block is unreachable | U |
| `Prismatic.Safety.BuildIntelligence` | No | aliased at `trinity_gate_enhanced.ex:53`, never called | n/a | U |
| `Prismatic.Safety.CrossAppIntegrationMapper` (delegate) | n/a (pure) | `prediction/quality_prediction_engine.ex:1066`; `mix/tasks/integration.map.ex:119` | No — delegates to an unstarted GenServer (`prismatic/safety/cross_app_integration_mapper.ex:10-20`) | U |
| `Prismatic.Safety.EnhancedQualityGuardian` | No | `trinity_gate_enhanced.ex:1048,1155,1275,1480`, all unreachable | n/a | U |
| `Prismatic.Safety.EpistemologicalGuardrails` | No | `mycelial_safety_brake.ex:875`, `human_in_the_loop.ex:456` — both inside unreachable functions | n/a | U |
| `Prismatic.Safety.EvolutionaryImmunity` | No | none | n/a | U |
| `Prismatic.Safety.Gen15RollbackCoordinator` | No | none | n/a | U |
| `Prismatic.Safety.Gen16AutonomousEvolutionEngine` | Yes (`application.ex:60`, guardians only) | none — self-triggers hourly (`gen16_autonomous_evolution_engine.ex:780`) | No — its gate call fails open (`:477-481`) and its evolution step is `:rand.uniform/1` (`:487-489`) | U |
| `Prismatic.Safety.Gen16ConsciousnessPipeline` | Yes (`application.ex:57`, guardians only) | `gen16_autonomous_evolution_engine.ex:570` (`get_status/0`) | No — crash yields `%{pipeline_state: :ready}` (`:572-575`) | A |
| `Prismatic.Safety.Gen16OmegaPointTrinityGate` | Yes (`application.ex:54`, guardians only) | `gen16_autonomous_evolution_engine.ex:472,580` | No — see "The near miss" below; input is a compile-time constant and `:exit` scores as `{:ok, :passed}` (`:477-481`) | A |
| `Prismatic.Safety.Gen16UnifiedAxioms` | n/a (pure) | none | n/a | U |
| `Prismatic.Safety.Gen19TwelveLayerConsciousnessTrinityGate` | No | none | n/a | U |
| `Prismatic.Safety.Gen20.ConsciousnessAPI` | n/a (pure) | none | n/a | U |
| `Prismatic.Safety.Gen20.ConsciousnessPipeline` | No | none | n/a | U |
| `Prismatic.Safety.Gen20.EvolutionSafetyBoundaries` | n/a (pure) | `gen20/consciousness_api.ex:403`, itself unreachable | n/a | U |
| `Prismatic.Safety.Gen20.FederationNode` | No | none | n/a | U |
| `Prismatic.Safety.Gen20.FederationRegistry` | No | named at `gen20/federation_node.ex:271,564`, itself unwired | n/a | U |
| `Prismatic.Safety.Gen20.TrinityGate` | No | `gen20/consciousness_api.ex:417,504`, itself unreachable | n/a | U |
| `Prismatic.Safety.HumanInTheLoop` | No | aliased at `mycelial_safety_brake.ex:82` and `weaponization_incident_response.ex:113`; **called from neither** | n/a | U |
| `Prismatic.Safety.ImmutableCore` | No | `mycelial_safety_brake.ex:826`, `weaponization_prevention.ex:176`, `human_in_the_loop.ex:452`, `authorized_weaponization.ex:218,244`, `epistemological_guardrails.ex:387,414` — every one inside an unreachable function | n/a | U |
| `Prismatic.Safety.InfluenceLoopDetector` | No | none | n/a | U |
| `Prismatic.Safety.MendelEvolutionConstraints` | No | aliased at `nmnd_coordinator.ex:84`, never called | n/a | U |
| `Prismatic.Safety.MycelialSafetyBrake` | Yes (`application.ex:51`, guardians only) | `activate_emergency_brake/3` from `singularity_monitor.ex:513`, `transcendent_trinity_gate.ex:1350`, `gen16_omega_point_trinity_gate.ex:1089`, `gen19_12_layer_consciousness_trinity_gate.ex:1419,1619`, `gen20/federation_node.ex:788`, `live/admin/safety_proofs_live.ex:153`; `notify_event/2` from `autoheal_autoevolve_safety_limits.ex:1666`, `agent_channel_restrictions.ex:1654`, `weaponization_incident_response.ex:1587,1598`. **`pre_execution_check/2` has zero callers in `lib/`** | No — the brake records a map entry and logs (`mycelial_safety_brake.ex:430-470`); `state.active_brakes` is read only by `release_brake` and status (`:482`, `:546`) | A |
| `Prismatic.Safety.NMNDCoordinator` | Yes (`application.ex:48`, guardians only) | `register_threat/2` from `singularity_monitor.ex:539,565,901`, `gen15_rollback_coordinator.ex:1019`, `gen16_omega_point_trinity_gate.ex:977,1280`, `transcendent_trinity_gate.ex:1392,1414`, `gen20/federation_node.ex:803,887`; `emergency_shutdown/1` from `gen16_omega_point_trinity_gate.ex:1080`, `gen19_…:1383,1609`, `transcendent_trinity_gate.ex:1339` | No — `register_threat/2` is a `cast` (`:148-150`); `execute_emergency_shutdown/2` hardcodes `success: true` (`:830`), reports `status: :halted` for modules that are not running (`:897`), and returns a fabricated firewall result (`:1016-1021`) | A |
| `Prismatic.Safety.NormalizaceUcinkuDetection` | No | aliased at `nmnd_coordinator.ex:84`, never called | n/a | U |
| `Prismatic.Safety.Prediction.QualityPredictionEngine` | Yes (`application.ex:63`, guardians only) | `graphql/intelligence/data_source.ex:49-105`; `mix/tasks/quality.predict.ex:126` | No — read-only forecasting; `data_source.ex:358` guards with `Process.whereis/1` and returns unavailable | A |
| `Prismatic.Safety.QualityFloorGuardian` | Yes (`application.ex:45`, guardians only) | `get_status/0` from `evolutionary_immunity.ex:437`, `enhanced_quality_guardian.ex:670`, `trinity_gate_enhanced.ex:1119,1263`, `gen16_…engine.ex:560`, `gen16_omega_…:951`, `gen19_…:1442`, `prediction/quality_prediction_engine.ex:998`, `self_healing/self_healing_coordinator.ex:1023`, `graphql/intelligence/data_source.ex:117` | No — see "What the guardian blocks" below; `run_quality_gates/0` returns `%{score: 100}` unmeasured in a release (`quality_floor_guardian.ex:538-546`), and `emergency_block/1` has no caller in `lib/` | A |
| `Prismatic.Safety.RealityTestingFramework` | No | aliased at `nmnd_coordinator.ex:84`, never called | n/a | U |
| `Prismatic.Safety.RegressionTestEnforcer` | n/a (pure) | none | n/a | U |
| `Prismatic.Safety.SafetyAuditLog` | **Yes, in every environment** (`application.ex:31`) | `quality_floor_guardian.ex:1168`; `regression_test_enforcer.ex:349` (unreachable); `live/admin/safety_proofs_live.ex:217-218` | No, by design — it is a record. Its caller swallows failures (`quality_floor_guardian.ex:1175-1178`) | A |
| `Prismatic.Safety.SelfHealing.CircuitBreakerRegistry` | No — parent supervisor is never started | `self_healing/self_healing_coordinator.ex:997` | Unreachable | U |
| `Prismatic.Safety.SelfHealing.Coordinator` | No — same | `prediction/quality_prediction_engine.ex:1122`; `graphql/intelligence/data_source.ex:162-202` | Unreachable | U |
| `Prismatic.Safety.SelfHealing.FailurePatternEngine` | No — same | `self_healing/self_healing_coordinator.ex:707,715,822,910,932,1008`; `data_source.ex:214-246` | Unreachable | U |
| `Prismatic.Safety.SelfHealing.HealingStrategyEngine` | No — same | `self_healing/self_healing_coordinator.ex:771` | Unreachable | U |
| `Prismatic.Safety.SelfHealing.Supervisor` | **No — nothing starts it anywhere in the repo** | none | n/a | U |
| `Prismatic.Safety.SingularityMonitor` | No | `gen15_rollback_coordinator.ex:706`, itself unwired | n/a | U |
| `Prismatic.Safety.TranscendentTrinityGate` | No | `gen15_rollback_coordinator.ex:1031`, `singularity_monitor.ex:497` — both unwired | n/a | U |
| `Prismatic.Safety.TrinityGateEnhanced` | No | none | n/a | U |
| `Prismatic.Safety.WeaponizationIncidentResponse` | No | `nmnd_coordinator.ex:1135` | Unreachable | U |
| `Prismatic.Safety.WeaponizationPrevention` | No | `mycelial_safety_brake.ex:857`, `human_in_the_loop.ex:454`, `authorized_weaponization.ex:384` — all unreachable | n/a | U |
| `Mix.Tasks.Integration.Map` | n/a (task) | operator | No — `{:ok, status} = CrossAppIntegrationMapper.get_status()` (`mix/tasks/integration.map.ex:119`) against a process no supervisor starts | U |
| `Mix.Tasks.Quality.Predict` | n/a (task) | operator | No — `Application.ensure_all_started(:prismatic_safety)` (`mix/tasks/quality.predict.ex:85`) does not start the engine when `:guardians_enabled` is `false` | U |
| `Mix.Tasks.SelfHeal` | n/a (task) | operator | No — targets the self-healing GenServers, whose supervisor is never started | U |

## The enforcing ones

**One module.**

### `PrismaticSafety.AtomSafety`

It is the only module in `apps/prismatic_safety/lib/` where a call site in `lib/` consults it before
a specific operation and the denial branch prevents that operation from happening.

The guarded operation is **atom creation from untrusted input**. `String.to_atom/1` on a
request parameter is an unbounded resource leak: the atom table is never garbage collected and its
exhaustion halts the VM. `AtomSafety` replaces that call with a lookup against a compile-time
allowlist of 15 domains (`atom_safety.ex:46`). `safe_to_atom/2` returns `{:error, {:not_allowed, s}}`
when the string is absent (`atom_safety.ex:346-349`) and `{:error, {:unknown_domain, d}}` when the
domain is (`:444-449`); `safe_to_atom!/3` substitutes the caller-supplied default (`:376-381`).
No path through the module reaches `String.to_atom/1`.

It has 17 call sites in `lib/` across two applications — `prismatic_web` and
`prismatic_osint_sources` — all of them on the boundary where external strings arrive:
`controllers/api/perimeter_controller.ex:567,692`, `controllers/api/evo_stats_controller.ex:398,435`,
`live/perimeter/assets_live.ex:58,65`, `live/perimeter/easm_dashboard_live.ex:86`,
`live/perimeter/compliance_live.ex:62`, `live/tracking/dashboard_live.ex:77`,
`live/metrics_intelligence_live.ex:87,92`, `live/evo_stats_live.ex:601`,
`metrics/history_manager.ex:807,1083`, `metrics/nabla_infinity_engine.ex:958`,
`intelligence/formatters/llm_optimized.ex:974`,
`prismatic_osint_sources/integration/blackboard_publisher.ex:428`.

**The input that trips it:** `GET /perimeter/assets?type=<any string not in the `:asset_types`
allowlist>` reaches `assets_live.ex:58` and produces `:all` rather than a new atom. Requesting a
million distinct values creates zero atoms. This is a real, demonstrable refusal, and it is why
the module is in a different bucket from everything else here.

**What it does not do:** `safe_to_atom!/3` returns a default rather than rejecting the request, so
a malformed parameter is silently normalised instead of producing a 4xx. That is a deliberate
degradation on a parsing path, not an authorization path, and ADR-0111 decision 2 permits it.

## What the advisory ones actually do

### The near miss — `Gen16OmegaPointTrinityGate`

This is the only module that is supervised in production, called from a supervised process, and
has a denial branch that would propagate. It still enforces nothing, for three independent reasons,
each of which alone is sufficient:

1. **The input is a compile-time constant.** `validate_with_trinity_gate/1` builds a fixed map with
   `human_oversight_active: true`, `consciousness_integrity: 0.999`, `safety_bounded: true` and
   discards its `_opts` argument (`gen16_autonomous_evolution_engine.ex:448-469`). Nothing about the
   evolution actually being attempted is passed to the gate. There is no input that trips it,
   because there is no input.
2. **Unavailability scores as approval.** `catch :exit, _ -> {:ok, :passed}`
   (`gen16_autonomous_evolution_engine.ex:479-480`). In dev and test, where `:guardians_enabled` is
   `false`, this is the only branch that can ever execute.
3. **The one synchronous denial is unreachable.** `handle_call({:validate_full, …})` replies
   `{:halt, :emergency_state_active}` only when `state.emergency_state` is true
   (`gen16_omega_point_trinity_gate.ex:339-340`). That field is initialised `false` (`:319`) and set
   `true` only by `handle_call({:emergency_halt, …})` (`:432`) — and nothing in `lib/` calls
   `Gen16OmegaPointTrinityGate.emergency_halt/2`.

### What the guardian blocks — `QualityFloorGuardian`

Its `@moduledoc` advertises "Pre-commit Hooks: Commit blocking enforcement"
(`quality_floor_guardian.ex:46`). The mechanism is `activate_emergency_block/2`, which writes
`.quality_emergency_block` with the comment "CREATE GIT HOOK INTEGRATION: Write emergency block file
for pre-commit hooks" (`:879-897`).

**Nothing reads that file.** A repo-wide search finds it in exactly four places: the two writes and
one invariant string in this module, one telemetry id in
`apps/prismatic_telemetry/lib/prismatic_telemetry/platform_health_aggregator.ex:563`, and
`.gitignore:717`. No hook in `.githooks/`, no script in `scripts/`, no `justfile` or `Makefile`
recipe consults it. The block is a file nobody opens.

Separately, `emergency_block/1` (`:207`) has no caller in `lib/` at all, and `run_quality_gates/0`
returns `%{score: 100}` without running a check whenever mix is unavailable — which is the normal
condition in a release (`:538-546`). The one environment where this module is started is the one
environment where its score is not a measurement.

### The brake that records — `MycelialSafetyBrake`

`activate_emergency_brake/3` inserts a map into `state.active_brakes`, appends to
`brake_history`, emits telemetry and logs a warning (`mycelial_safety_brake.ex:430-470`). It does not
signal, kill, or set a flag that any operation consults: `active_brakes` is read only by
`release_brake` (`:482`) and by status reporting (`:546`). The `/admin/safety-proofs` halt button
reaches this function (`live/admin/safety_proofs_live.ex:153`) and — to that page's credit — now
reports honestly whether the process was even reachable (`:209-216`), but what it reaches still only
writes a record.

The module's real gate, `pre_execution_check/2`, is fail-closed since ADR-0111 decision 2: its three
constituent checks return `{:error, {:safety_check_unavailable, _}}` on `rescue`/`catch :exit`
(`:836,838,867,869,886,888`), and `calculate_safety_score/1` penalises anything that is not
`:compliant`/`:safe` (`:1022-1032`). This corrects the fail-open behaviour described in ADR-0111's
Context section. It changes nothing operationally, because `pre_execution_check/2` still has **zero
callers in `lib/`** — 25 references, all in `test/`.

### The nuclear option — `NMNDCoordinator.emergency_shutdown/1`

`execute_emergency_shutdown/2` (`nmnd_coordinator.ex:804`) returns `success: true` as a literal
(`:830`) and composes a summary from five steps that mostly do not do what they report:

- `halt_all_evolution_processes/1` returns `status: :halted, halted_modules: 4` (`:896-901`) even
  when every target is `:not_running` (`:907-909`). Two of the four targets, `Prismatic.Autoevolve`
  and `Prismatic.Autoheal`, are not modules that exist in this repository.
- `lockdown_external_apis/0` returns `%{status: :blocked, block_type: :firewall_rule}` and executes
  nothing (`:1016-1021`).
- `lockdown_agent_channels/1` gates on `%{initialized: true}` (`:1001`), where `initialized: true`
  means only that `Code.ensure_loaded/1` succeeded (`:421`, `:432`) — that is, that the file
  compiled, not that a process is running.

**The input that trips it, in the wrong direction:** calling `emergency_shutdown/1` at all. Because
`initialized` is true for `AgentChannelRestrictions`, line `:1004` issues
`AgentChannelRestrictions.configure/1`, which is `GenServer.call` to a process no supervisor starts
(`agent_channel_restrictions.ex:545-547`). The enclosing `rescue` catches only
`RuntimeError, ArgumentError, ErlangError` (`nmnd_coordinator.ex:963-964`) and does not catch an
`:exit`, and `handle_call({:emergency_shutdown, …})` has no `try` (`:232-238`). The coordinator
crashes instead of shutting anything down, and its four callers sit inside `catch :exit` blocks that
log and continue. The platform's designated last resort fails by killing itself, quietly.

### The honest records

`SafetyAuditLog` is the one module here that does exactly what its name says and is started in every
environment (`application.ex:31`). It is DETS-backed with a SHA-256 hash chain
(`safety_audit_log.ex:246-278`) and a `verify_chain/0`. It is advisory because recording is all it
claims: nothing consults it before an action.

`Prediction.QualityPredictionEngine` and `Gen16ConsciousnessPipeline` are likewise read-only
observers surfaced through GraphQL and LiveView. `PrismaticSafety.Application` is listed as advisory
because its own failure mode is advisory: if the full tree cannot start, it logs at `:debug` and
returns `{:ok, pid}` for a two-child fallback (`application.ex:97-132`), so "the safety application
started" is not evidence that any guardian is running.

## Two name mismatches that guarantee the unavailable branch

Both were found by resolving aliases rather than by reading the code's intent.

1. `apps/prismatic_3nl/lib/prismatic_3nl/layers/l1_authority_guard.ex:328` and
   `apps/prismatic_3nl/lib/prismatic_3nl/integration/ni12_circuit_breaker.ex:51,634` reference
   **`PrismaticSafety.NMNDCoordinator`**. No such module exists — the coordinator is
   `Prismatic.Safety.NMNDCoordinator` (`nmnd_coordinator.ex:1`). `GenServer.whereis/1` therefore
   returns `nil` unconditionally, both call sites log "not available" and continue, and the safety
   alert is never delivered even when the coordinator is running.
2. `apps/prismatic_safety/lib/prismatic_safety/prediction/quality_prediction_engine.ex:1064,1092`
   guard with `Process.whereis(Prismatic.Safety.CrossAppIntegrationMapper)` — the delegate namespace
   module (`prismatic/safety/cross_app_integration_mapper.ex:1`). The GenServer registers under
   `PrismaticSafety.CrossAppIntegrationMapper` (`cross_app_integration_mapper.ex:128`). Even if the
   mapper were started, this guard would still be false and the engine would still return the
   neutral `1.0`.

A third, harmless instance: `dependency/neural_pattern_recognizer.ex:54` aliases
`PrismaticSafety.ImmutableCore`, which also does not exist. It is never called, so it produces only
an unused-alias warning.

## Why `:guardians_enabled` makes every row above a production-only claim

`config :prismatic_safety, :guardians_enabled, false` appears at **`config/dev.exs:595`** and
**`config/test.exs:287`**. The default is `true` (`application.ex:163`), so production and staging
get the seven-guardian tree and dev and test get two children: a `Task.Supervisor` and
`SafetyAuditLog` (`application.ex:26-32`, `:65-72`).

The reason is legitimate and documented at `application.ex:34-40`: the guardians spawn `mix`
subprocesses that hold the `_build` lock and deadlock Phoenix's code reloader.

The consequence for this inventory is specific and must not be softened:

- **No test in this repository has ever executed against the supervision topology that production
  uses.** Every assertion about the seven guardian modules is derived from source, not from an
  observed run. The eight rows marked "Yes (guardians only)" are the least-verified rows in the
  table.
- The dev/test topology is *strictly weaker*: in those environments the seven guardians join the 49
  UNWIRED modules, because `GenServer.whereis/1` returns `nil` for all of them. Under
  `MIX_ENV=test`, the measured counts would be **1 enforcing / 2 advisory / 55 unwired**.
- Conversely, no test can currently *fail* if a guardian's refusal path is broken, because no test
  starts a guardian. ADR-0111 anticipates this: a module reclassified as enforcing needs a test that
  exercises its denial, which requires separating the enforcement processes from the
  subprocess-spawning ones.
- Read the empty results in the table accordingly. "No caller" was established by grep over source
  and is environment-independent. "Denial unreachable" was established by reading branches and is
  also environment-independent. Only "supervised" varies by environment, and it varies in the
  direction that makes things worse, never better.

## How to re-run this

All commands are run from the repository root. They are deliberately plain `grep` so that the result
does not depend on this document being correct.

**1. The module list (58 files, 58 modules — verify both agree):**

```bash
find apps/prismatic_safety/lib -name '*.ex' | wc -l
grep -rn "^defmodule" apps/prismatic_safety/lib --include=*.ex | wc -l
grep -rn "^defmodule" apps/prismatic_safety/lib --include=*.ex \
  | sed 's/^\([^:]*\):[0-9]*:defmodule \([A-Za-z0-9_.]*\).*/\2 \1/' > /tmp/safety-modules.txt
```

**2. Supervision — who starts what:**

```bash
grep -rn "Prismatic\.Safety\.\|PrismaticSafety\." --include=application.ex --include='*supervisor*.ex' apps/*/lib
grep -rn "SelfHealing.Supervisor" --include=*.ex apps          # expect: definition only, no starter
grep -n "guardians_enabled" config/*.exs                       # expect: dev.exs and test.exs, both false
```

**3. Callers — for every module, every reference outside its own file:**

```bash
while read -r mod file; do
  echo "=== $mod"
  grep -rn --include=*.ex -F "$mod" apps/*/lib | grep -v "^$file:" || echo "  (none)"
done < /tmp/safety-modules.txt
```

**4. Separate a real caller from an alias, a moduledoc or a comment.** This is the step that
matters. For each file that appeared above with an `alias` line, grep that file for the short name
followed by a dot, excluding the alias line itself:

```bash
# example: is ImmutableCore actually called in the file that aliases it?
grep -n "\bImmutableCore\." apps/prismatic_safety/lib/prismatic_safety/mendel_evolution_constraints.ex \
  | grep -v ": *alias "
```

Multi-alias blocks are invisible to a fully-qualified grep and must be expanded first:

```bash
grep -rn --include=*.ex "alias Prismatic\.Safety\.{\|alias PrismaticSafety\.{" apps/*/lib
grep -rn --include=*.ex "alias .*Safety.*, as:" apps/*/lib
```

**5. Confirm the two headline absences directly:**

```bash
# the designated pre-execution gate: expect test/ hits only
grep -rn "pre_execution_check" --include=*.ex --include=*.exs apps \
  | grep -v "lib/prismatic_safety/mycelial_safety_brake.ex"

# the commit-blocking file: expect writer, telemetry id and .gitignore only, no reader
grep -rn "quality_emergency_block" . \
  --exclude-dir=.git --exclude-dir=_build --exclude-dir=deps --exclude-dir=node_modules --exclude-dir=garden
```

**6. Check for dynamic dispatch before trusting any "no caller" row.** A module can be reached
without its name appearing as an alias:

```bash
grep -rn --include=*.ex "Module.concat\|to_existing_atom(\"Elixir" apps | grep -i safety
grep -rn --include=*.ex "\"Elixir.Prismatic.Safety\|:\"Elixir.Prismatic.Safety" apps
```

At the measured commit both return nothing relevant, which is what licenses the UNWIRED rows.

**7. An empty result is not evidence.** Every negative in this document was confirmed by first
producing a positive on the same command shape. Before trusting `grep -rn pre_execution_check` when
it returns only tests, run `grep -rn activate_emergency_brake` on the same tree and confirm it
returns the seven production call sites listed above. If the second command is also empty, the
search is broken, not the code.

## What this inventory does not establish

- **Whether the 49 unwired modules should be wired or deleted.** ADR-0111 decision 6 requires a
  choice; this document only records the current state.
- **Runtime behaviour.** Nothing here was executed. Every claim is derived from source at commit
  `64a765163f`. The predictions about `mix integration.map`, `mix quality.predict` and
  `NMNDCoordinator.emergency_shutdown/1` crashing are code-derived, not observed, and are labelled as
  such in the text.
- **Modules outside `apps/prismatic_safety/lib/`.** The adjacent enforcement surface named in
  ADR-0111 — `Prismatic.Enforcement.HotReloadCoordinator`, `Prismatic.SafetyTheorems.*`,
  `Mycelium.Living.FormalLayer`, `PrismaticHealth.DeploymentGate` — is not classified here. Only the
  modules the safety application itself references were followed, and it references almost nothing
  outside its own namespace: `Phoenix.PubSub`, `Prismatic.MCP.Server` (`nmnd_coordinator.ex:1024`)
  and four evolution modules at `nmnd_coordinator.ex:878-882`, two of which do not exist.

## Corrections since the measurement

The tables above describe commit `64a765163f`. Rows superseded by a later fix:

- **#2029** (enforcing-ones item 2, the `PrismaticSafety.CrossAppIntegrationMapper`, delegate and
  `Mix.Tasks.Integration.Map` rows). `Prediction.QualityPredictionEngine` and
  `mix integration.map` now look the process up as `PrismaticSafety.CrossAppIntegrationMapper`.
  When it is not running, the engine reports `integration_health` and `coupling_score` as `nil`
  (GraphQL `null`, "unmeasured" in `mix quality.predict`) instead of the invented `1.0` and `0.0`.
  `mix integration.map` starts the mapper itself. The mapper is still in no supervision tree, so
  inside a running application both features stay `nil` until something starts it; supervising it
  is a separate decision. A scan that read no apps, or could not name every app directory in the
  running VM, is marked `complete_scan: false`: the engine reports `nil` for it and
  `mix integration.map` exits 1 instead of printing a HEALTHY verdict on zero apps. Runtime and
  data dependencies are read from the scanned `apps_path`, not from the current directory.

## Related

- [ADR-0111 — Authority Boundary for Self-Modifying Subsystems](../adrs/ADR-0111-authority-boundary-for-self-modifying-subsystems.md)
- Tracking issues gitlab.com/korczis/prismatic-platform #2015–#2025; this document is #2024.
- Defects filed from this pass: #2026 (`NMNDCoordinator` referenced under a module name that
  does not exist), #2027 (`.quality_emergency_block` written but never read), #2028 (human
  escalation calls an undefined function), #2029 (`Process.whereis` on a namespace-delegate
  module), #2030 (emergency shutdown reports success unconditionally and crashes the
  coordinator).

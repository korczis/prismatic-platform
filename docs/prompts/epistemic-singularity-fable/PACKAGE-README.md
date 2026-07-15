# Prismatic Epistemic Singularity Fable Prompt Pack

This archive contains 60 standalone, self-validating Claude Code Fable prompts for consolidating Prismatic self-healing, self-evolution, singularity, doctrine, documentation, tooling, remediation, observability, and continuous maintenance.

Each prompt is intentionally self-contained and can be copied into the Prismatic repository under:

```text
.aiad/prompts/epistemic-singularity-fable/
```

Recommended execution is sequential, but every prompt begins by validating checkpoints and can resume safely after interruption.

## Installation

```bash
unzip prismatic-epistemic-singularity-fable-prompts.zip
cd prismatic-epistemic-singularity-fable-prompts
./install.sh /path/to/prismatic-platform
```

The installer copies only the prompt pack and its index documentation. It does not overwrite unrelated repository files.

## Prompt sequence

01. `01-mission-bootstrap-and-worktree-isolation.md` — Bootstrap mission, verify repository state, establish isolated worktree, baseline, checkpoints, and continuation safety.
02. `02-repository-topology-discovery.md` — Map repository topology using Git Trees and evidence-first discovery without changing production behavior.
03. `03-singularity-autonomy-inventory.md` — Inventory all singularity, autoheal, autoevolve, SEADF, remediation, doctrine, and learning implementations.
04. `04-equivalence-matrix-and-survivor-selection.md` — Build the implementation equivalence matrix and select canonical survivors with KEEP/MERGE/DELETE decisions.
05. `05-claims-truth-audit.md` — Audit autonomy and singularity claims across code and docs; classify implemented, simulated, placeholder, misleading, and historical claims.
06. `06-canonical-glossary-and-terminology-lock.md` — Create a canonical glossary and eliminate duplicate conceptual terminology without breaking active APIs.
07. `07-architecture-decision-record.md` — Produce the evidence-backed ADR selecting the canonical epistemic maintenance control plane.
08. `08-canonical-observation-model.md` — Implement or consolidate the canonical Observation model with provenance and validation.
09. `09-canonical-finding-model.md` — Implement or consolidate the canonical Finding model with fingerprints, deduplication, evidence, and lifecycle status.
10. `10-canonical-remediation-case-model.md` — Implement or consolidate RemediationCase, Plan, Action, PolicyDecision, Verification, Outcome, and Lesson contracts.
11. `11-state-transition-invariants.md` — Enforce explicit lifecycle transitions and prevent resolved states without verification evidence.
12. `12-durable-authoritative-store-discovery.md` — Select the existing durable store that should own findings, cases, outcomes, policy decisions, and lessons.
13. `13-durable-store-implementation.md` — Implement durable authoritative persistence, restart survival, indexes, migrations, and auditability.
14. `14-canonical-telemetry-namespace.md` — Consolidate telemetry events, metadata, correlation IDs, measurements, and audit traces.
15. `15-risk-model-and-authority-levels.md` — Implement the bounded risk model and AUTO_APPLY, REVIEW_REQUIRED, FORBIDDEN_AUTOMATION decisions.
16. `16-policy-engine-consolidation.md` — Consolidate authorization and doctrine policy evaluation into one explicit policy decision path.
17. `17-executor-security-and-command-allowlist.md` — Harden command execution with explicit argv, path validation, timeouts, output limits, and immutable safety boundaries.
18. `18-worktree-executor-integration.md` — Integrate repository Worktree OS as the mandatory isolated execution workspace.
19. `19-independent-verifier.md` — Implement verifier independence from planner and executor with observable postconditions.
20. `20-rollback-engine.md` — Implement tested rollback for filesystem, git, process, and generated-artifact remediation failures.
21. `21-scheduler-and-trigger-inventory.md` — Inventory all timers, jobs, CI schedules, handlers, retry loops, and duplicate orchestration triggers.
22. `22-scheduler-consolidation.md` — Select one owner per responsibility, prefer event-driven triggers, and remove duplicate generic scheduling.
23. `23-bounded-concurrency-backpressure.md` — Add bounded concurrency, backpressure, retry budgets, jitter, circuit breakers, and cancellation.
24. `24-runtime-introspection-adapter.md` — Adapt supervision introspection and runtime health evidence into canonical observations and findings.
25. `25-runtime-remediation-adapter.md` — Adapt safe process restart, cache cleanup, and bounded runtime remediation into canonical cases.
26. `26-compiler-adapter.md` — Normalize compiler results into findings and verification evidence without claiming detection as remediation.
27. `27-test-failure-adapter.md` — Normalize deterministic test failures, fingerprints, evidence, and affected-scope calculation.
28. `28-first-closed-loop-fixture.md` — Create the deterministic failing-test fixture and disposable worktree environment for end-to-end remediation.
29. `29-first-closed-loop-planner.md` — Implement the bounded root-cause hypothesis and remediation planning path for the first wedge.
30. `30-first-closed-loop-execution.md` — Execute a real bounded patch in an isolated worktree with diff budgets and allowlisted commands.
31. `31-first-closed-loop-verification.md` — Verify the patch independently using targeted tests, compile, affected-suite checks, and re-observation.
32. `32-first-closed-loop-rollback.md` — Prove rollback on failed verification and preserve evidence without false success.
33. `33-first-closed-loop-end-to-end-test.md` — Create the end-to-end test proving observation through outcome and detecting no-op or fabricated remediation.
34. `34-lessons-learned-consolidation.md` — Consolidate LessonsLearned and similar stores into outcome-based durable learning.
35. `35-strategy-ranking-and-failure-memory.md` — Rank strategies using verified outcomes, preserve failures, and prevent unsafe self-policy mutation.
36. `36-doctrine-topology-audit.md` — Map every doctrine from policy source through pre-commit, CI, runtime, docs, tests, and status.
37. `37-doctrine-discrepancy-findings.md` — Convert doctrine mismatches, duplicate checks, stale counts, and advisory/blocking drift into canonical findings.
38. `38-doctrine-check-consolidation.md` — Consolidate duplicate doctrine parsing and reporting while preserving semantically distinct checks.
39. `39-documentation-adapter.md` — Detect missing commands, missing modules, stale metrics, broken links, duplicated authorities, and historical docs.
40. `40-documentation-truth-remediation.md` — Implement deterministic low-risk documentation repairs with generated metrics and independent validation.
41. `41-platform-claims-generation.md` — Replace hand-maintained platform counts and claims with generated evidence-backed sources of truth.
42. `42-repository-duplication-adapter.md` — Detect duplicate implementations, wrappers, commands, scripts, generated reports, and source-of-truth conflicts.
43. `43-dead-code-and-orphan-tooling-adapter.md` — Detect production-unreachable modules, unused scripts, orphan commands, and obsolete generated artifacts.
44. `44-dependency-drift-adapter.md` — Detect outdated, vulnerable, unused, conflicting, and undocumented dependencies without unsafe auto-upgrades.
45. `45-configuration-drift-adapter.md` — Detect conflicting environment, runtime, CI, release, Docker, and deployment configuration.
46. `46-command-surface-consolidation.md` — Create one canonical operator command family and finite deprecation bridges for legacy commands.
47. `47-operator-status-cli.md` — Implement truthful status, findings, case, scan, run, verify, rollback, and audit CLI surfaces.
48. `48-truthful-liveview-observability.md` — Replace random and placeholder singularity UI with real metrics, provenance, error states, and Flowbite components.
49. `49-public-api-and-caller-migration.md` — Migrate active callers incrementally to the canonical control loop with dual-run comparison where necessary.
50. `50-duplicate-control-plane-removal.md` — Remove duplicate generic planners, executors, lifecycles, stores, schedulers, and state machines.
51. `51-compatibility-shim-retirement.md` — Inventory and retire compatibility shims with telemetry, deadlines, and caller evidence.
52. `52-docs-agents-claude-alignment.md` — Update CLAUDE.md, AGENTS.md, README files, policies, commands, workflows, and architecture docs to reflect reality.
53. `53-resumability-checkpoints-and-continue.md` — Implement and validate CHECKPOINTS.md, CONTINUE.md, safe-stop, resume, and drift-recovery protocols.
54. `54-self-validation-and-scope-drift.md` — Enforce recursive self-validation, claim classification, scope lock, drift detection, and plan rebasing.
55. `55-entropy-budget-and-deletion-ledger.md` — Measure semantic entropy, track additions/removals, and prove net consolidation rather than cosmetic movement.
56. `56-performance-boundedness-and-slos.md` — Benchmark scans, storage, scheduling, verification, memory, mailboxes, concurrency, retries, and limits.
57. `57-security-adversarial-review.md` — Adversarially test executor, policy, rollback, audit, self-modification boundaries, secrets, and bypass resistance.
58. `58-full-quality-doctrine-validation.md` — Run staged targeted, affected-app, doctrine, coverage, worktree, and umbrella validation with exact evidence.
59. `59-final-consolidation-and-nonclaims.md` — Produce final topology, deletion ledger, limitations, explicit non-claims, and one next adapter recommendation.
60. `60-continuous-epistemic-maintenance-operation.md` — Operationalize recurring bounded scans, human review queues, safe automation, metrics, recovery, and indefinite continuation.

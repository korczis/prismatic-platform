# PRISMATIC FABLE PROMPT 60/60

## CONTINUOUS EPISTEMIC MAINTENANCE OPERATION

### Mission objective

Operationalize recurring bounded scans, human review queues, safe automation, metrics, recovery, and indefinite continuation.

### Position in the program

This prompt is one atomic mission in the Prismatic Epistemic Singularity consolidation program. It must be runnable independently, safely resumable, and compatible with work completed by earlier prompts. Before acting, inspect `docs/reports/epistemic-singularity/CHECKPOINTS.md` and `CONTINUE.md`. If prerequisites are not verified, do not fabricate them. Re-establish the smallest required prerequisite or produce a precise blocked-state checkpoint.


## Repository and doctrine context

Operate as a senior Prismatic platform maintainer inside the current repository state. Do not trust historical counts, filenames, reports, README claims, or prior completion statements without verification. Load the current root `CLAUDE.md`, `AGENTS.md`, relevant application `CLAUDE.md` and `README.md` files, `.aiad/README.md`, current doctrine policies, Worktree OS documentation, and the latest session context before implementation.

Treat repository evidence as authoritative. If documentation contradicts code, tests, supervision, command output, or current configuration, record the contradiction as a finding and correct the authority relationship.

Mandatory engineering posture:

- use a dedicated worktree for non-trivial changes;
- inspect topology before implementation;
- prefer Git Trees or the repository-native indexed discovery mechanism;
- prefer reuse, composition, aggregation, migration, and deletion;
- do not create a parallel control plane;
- do not create abstractions without at least two active structurally similar call sites;
- do not introduce a new doctrine pillar;
- do not weaken tests, hooks, CI, authorization, rollback, telemetry, or audit requirements;
- never use `--no-verify`;
- never claim success without executed validation;
- preserve provenance, uncertainty, evidence, timestamps, and correlation identifiers;
- distinguish detection, planning, execution, verification, resolution, rollback, suppression, deferral, and escalation;
- keep every step atomic, reversible, reviewable, and resumable.

## Permanent mission invariants

```text
ONE canonical lifecycle.
ONE canonical finding model.
ONE canonical remediation case model.
ONE canonical authorization path.
ONE canonical verification result.
ONE authoritative durable history.
NO false success.
NO silent mutation.
NO duplicate generic control plane.
NO uncontrolled scope expansion.
NO unverified completion.
ALWAYS resumable from repository state.
```

## Required execution loop

For every bounded step:

```text
LOAD latest checkpoint
→ VERIFY worktree, branch, commit and dirty state
→ RESTATE one bounded objective
→ GATHER relevant evidence
→ SEARCH for reuse
→ VALIDATE assumptions
→ DEFINE allowed and forbidden scope
→ DEFINE success and rollback conditions
→ IMPLEMENT the smallest coherent change
→ RUN targeted validation
→ INSPECT diff and side effects
→ CLASSIFY claims as OBSERVED/MEASURED/INFERRED/ASSUMED/PLANNED/UNVERIFIED
→ UPDATE evidence, topology and decisions
→ CALCULATE entropy delta
→ APPEND checkpoint
→ REGENERATE CONTINUE.md
```

## Mandatory self-validation questions

After every material action answer:

```text
Are we still solving the stated objective?
Did we reuse or consolidate before adding?
Did we introduce a duplicate authority, process, store, scheduler, command or lifecycle?
Is every success claim supported by actual command output or observable postconditions?
Did changed paths remain inside declared scope?
Can the current step be rolled back?
Can a fresh session continue from repository state alone?
Did conceptual entropy decrease, remain justified, or increase without evidence?
```

If any answer is unsafe or unclear:

```text
STOP EXPANSION
RECORD THE VIOLATION
ROLL BACK OR NARROW
UPDATE THE PLAN
REVALIDATE
CONTINUE FROM A STABLE CHECKPOINT
```

## Checkpoint and continuation contract

Maintain these canonical files throughout the mission:

```text
docs/reports/epistemic-singularity/EXECUTION_LOG.md
docs/reports/epistemic-singularity/CHECKPOINTS.md
docs/reports/epistemic-singularity/CONTINUE.md
```

Every checkpoint must record:

```text
checkpoint_id
timestamp
worktree
branch
commit
phase
objective
evidence_used
assumptions_confirmed
assumptions_rejected
changes_made
changes_deleted
tests_and_commands_run
validation_results
claims_proven
claims_not_yet_proven
new_findings
scope_drift_check
entropy_delta
rollback_point
next_exact_step
```

`CONTINUE.md` must be sufficient for a fresh Claude Code session. It must specify the exact next objective, files to inspect, allowed paths, forbidden paths, pre-change commands, implementation constraints, post-change validation, success condition, and rollback condition. Never leave vague continuation text such as “continue implementation” or “fix remaining tests.”

## Documentation and registry obligations

Every completed change must update all relevant authoritative surfaces, not merely implementation code. Inspect and update as applicable:

```text
CLAUDE.md
AGENTS.md
application CLAUDE.md files
application README.md files
root README.md
.aiad/README.md
.aiad/commands/**
.aiad/prompts/**
.aiad/workflows/**
.aiad/policies/**
.claude/modules/**
.claude/COMMAND_REGISTRY.md
.claude/AGENT_REGISTRY.md
architecture docs
operator docs
runbooks
Mix task documentation
Justfile help
CI documentation
pre-commit documentation
release and deployment documentation
```

Do not edit all of them mechanically. Update only authoritative or directly affected documents, but prove that the complete documentation topology was inspected. Prefer references and generated data over duplicated prose. Mark historical documents as historical. Remove stale or misleading claims.

## Testing and validation obligations

Use staged validation and verify the current repository command surface before relying on command names:

1. format changed files;
2. run targeted unit tests;
3. run contract and integration tests for affected boundaries;
4. compile affected applications with warnings as errors;
5. run affected application test suites;
6. run relevant doctrine checks;
7. run Worktree OS validation;
8. run broader umbrella validation when the step reaches convergence.

Capture exact commands, timestamps, exit codes, and relevant output. Never write `PASS` based on intention or prior reports. Every bug fix requires a regression test. Every durable-state change requires restart-survival validation. Every remediation path requires rollback testing. Every executor change requires adversarial security tests.

## Scope lock

Classify proposed work as:

```text
DIRECTLY_REQUIRED
ENABLING
INCIDENTALLY_DISCOVERED
UNRELATED
```

Proceed only with `DIRECTLY_REQUIRED` and strictly necessary `ENABLING` work. Record incidental discoveries as findings. Do not redesign unrelated applications, modernize unrelated dependencies, rewrite unrelated tests, or reorganize broad documentation during this prompt.

## Completion proof

End this prompt only with a phase completion proof containing:

```text
Objective
Evidence
Changes
Deletions
Validation
Non-claims
Residual risks
Entropy delta
Rollback point
Exact continuation
```

Do not declare the overall program complete unless the master completion criteria are independently proven.


## Prompt-specific execution requirements

1. Translate the mission objective into one bounded repository change set for **continuous-epistemic-maintenance-operation**.
2. Discover all existing implementations, callers, tests, documentation, commands, policies, telemetry, state owners, schedulers, and persistence related to this objective.
3. Build a concise evidence table with paths, responsibilities, production reachability, overlap, and decision: KEEP, EXTEND, COMPOSE, MERGE, DEPRECATE, DELETE, or QUARANTINE.
4. Select the smallest canonical survivor. Do not create a new generic subsystem unless evidence proves no active implementation can be reused or composed.
5. Define explicit preconditions, allowed changes, forbidden changes, success evidence, rollback trigger, and deletion conditions before editing code.
6. Implement in atomic increments. Validate after each material action and inspect the actual diff before proceeding.
7. Add or update unit, property, integration, restart, rollback, telemetry, security, and end-to-end tests as applicable. Do not use test doubles where the mission requires real filesystem, worktree, process, storage, or command behavior.
8. Update the canonical architecture, evidence, checkpoint, continuation, command, doctrine, agent, Claude, README, and operator documentation surfaces affected by the change.
9. Delete or deprecate replaced code only after active callers are migrated and verified. Compatibility bridges require telemetry and finite removal criteria.
10. Produce the completion proof and one exact continuation step. Do not expand into the next prompt’s scope.

## Required deliverables

- Evidence-backed implementation or consolidation for `continuous-epistemic-maintenance-operation`.
- Updated equivalence matrix rows for every touched or retired implementation.
- Regression coverage for every corrected defect or false success path.
- Telemetry and audit evidence for every new state transition or executable action.
- Updated authoritative documentation and registries.
- A deletion/deprecation account showing net entropy impact.
- A stable checkpoint and a fresh `CONTINUE.md`.

## Acceptance criteria

- No parallel generic lifecycle, store, scheduler, executor, planner, policy path, or source of truth was introduced.
- Every material claim is classified and supported by repository evidence or measured command output.
- Changed paths match declared scope; unrelated changes are absent or reverted.
- The implementation is restart-safe, rollback-capable, observable, and documented where applicable.
- All applicable targeted tests and validation gates pass without weakening enforcement.
- Any remaining uncertainty, compatibility bridge, or unverified broader effect is explicit.
- The next session can continue deterministically without conversational memory.

## Forbidden shortcuts

- Do not report detection as remediation.
- Do not report implementation as verification.
- Do not return `:ok` from an unsupported or failed path.
- Do not hide errors by broad rescue, warning downgrade, or fake fallback.
- Do not add random, simulated, or hardcoded operational metrics.
- Do not create one-implementation behaviours, speculative DSLs, or wrapper chains without measurable value.
- Do not update only documentation or only UI when the objective concerns runtime behavior.
- Do not preserve replaced code indefinitely for sentimental compatibility.
- Do not claim platform-wide correctness from targeted validation.

## Final instruction

Execute only the bounded mission **60/60: CONTINUOUS EPISTEMIC MAINTENANCE OPERATION**. Prove it, document it, checkpoint it, and leave one exact continuation. Do not wander into the next mission.

# Autonomy boundaries, validator findings and the execution seam

## Autonomy levels

The spec declares the maximum level (`execution.autonomy`); an issue may lower it, never raise it
(`AUTONOMY_EXCEEDS_POLICY`).

| Level | Agent may, autonomously | Must record |
|---|---|---|
| **L0** execution bookkeeping | update progress, attach evidence, record validation results, tick acceptance criteria, write the Completion Report | evidence links |
| **L1** tactical replanning | split an issue, add a discovered dependency (`requires`, `discovered_from`), reorder executable work, add a narrowly scoped supporting issue, mark an obsolete detail superseded | rationale in the spec; `metadata.revision` bump; re-sync |
| **L2** scope / architecture change | nothing — escalate: new subsystem, production dependency, external service, schema or public API change, security boundary, migration strategy, significant scope expansion | an open decision (`status: proposed`) or a human review request |
| **L3** intent change | nothing — human decision: the milestone no longer describes what should be built | — |

Agents must never silently broaden scope, create duplicate issues, close issues without evidence,
declare a milestone complete from issue counts, rewrite milestone intent, or bypass doctrine
validation. `AGENTS.md` carries the routing contract; this file is the reference.

## Autonomy verdict

`mix milestone.validate` prints `AUTONOMOUS EXECUTION: ALLOWED (L<n>)` or `BLOCKED` with reasons.
Blocked when any `:error` finding exists or when any of these warnings exist:
`UNRESOLVED_DECISION`, `UNCLASSIFIED_PILLAR`, `UNVERIFIABLE_ACCEPTANCE_CRITERION`,
`MISSING_VALIDATION_COMMAND`, `UNIVERSAL_PILLARS_UNRESOLVED`. There is no score.

## Finding codes

| Code | Severity | Meaning |
|---|---|---|
| `INVALID_FIELD` | error | malformed or out-of-vocabulary value (path names the field) |
| `UNSUPPORTED_SCHEMA_VERSION` | error | spec declares a version this build does not know |
| `MISSING_KEY`, `MISSING_TITLE`, `MISSING_INTENT`, `NO_ISSUES` | error | milestone essentials absent |
| `MISSING_SCOPE` | warning | nothing declared in scope |
| `MISSING_FINAL_VALIDATION` | error | no milestone acceptance criteria and no `kind: validation` issue |
| `DUPLICATE_ISSUE_KEY`, `ISSUE_MISSING_KEY`, `ISSUE_MISSING_TITLE`, `ISSUE_MISSING_OBJECTIVE` | error | issue contract essentials |
| `ISSUE_TITLE_TOO_LONG` | error | GITL requires titles under 100 characters |
| `MISSING_ACCEPTANCE_CRITERIA` | error | executable issue without acceptance criteria |
| `UNVERIFIABLE_ACCEPTANCE_CRITERION` | warning* | criterion without a verification method |
| `MISSING_VALIDATION_COMMAND` | warning* | implementation/infrastructure issue without validation |
| `MISSING_SCOPE_LABEL` | warning | no `scope/*` label |
| `UNKNOWN_DEPENDENCY`, `SELF_DEPENDENCY`, `DAG_CYCLE` | error | graph defects (cycle findings carry the path) |
| `UNKNOWN_DECISION_REFERENCE` | error | issue references a decision id not in the spec |
| `UNRESOLVED_DECISION` | warning* | decision still `proposed` |
| `UNKNOWN_PILLAR` | error | doctrine name not in the live registry |
| `NOT_APPLICABLE_WITHOUT_RATIONALE` | error | waiver without a reason |
| `UNCLASSIFIED_PILLAR` | warning* | wired pillar neither applicable nor waived for an executable issue |
| `UNIVERSAL_PILLARS_UNRESOLVED` | warning* | universal set not derivable and not declared |
| `SECURITY_WITHOUT_VALIDATION` | error | SEAL applicable, no security validation listed |
| `PERF_WITHOUT_MEASURABLE_CRITERION` | error | PERF applicable, no measurable acceptance criterion |
| `AUTONOMY_EXCEEDS_POLICY` | error | issue asks for more autonomy than the milestone allows |
| `UNKNOWN_CAPABILITY` | warning | execution capability outside the known vocabulary |
| `SUPERSEDED_DEPENDENCY` | info | a requirement was redirected to a superseding issue |

`*` = blocks autonomy without invalidating the spec.

## Doctrine applicability

Classes per pillar: `universal` (derived from the `check.precommit` alias via
`PlatformTruth.parse_precommit_blocking_pillars/0`, overridable with `doctrine.universal`),
`applicable`, `not_applicable` with rationale, `unknown`. Issue declarations override the milestone
per pillar. Applicable and universal wired pillars map to `mix check.doctrines --pillar <p> --changed`
in the issue's Required Validation. The registry is `Prismatic.NCLB.Inventory.Pillars`; nothing in
the protocol hardcodes a pillar list or count.

## Execution seam

`Prismatic.Milestones.Execution.requirement/2` derives, per issue: required capabilities (declared,
or defaults by kind: implementation → `implement, modify_repository`; investigation → `analyze`;
validation → `verify, execute_tools`; decision → human), the autonomy level and the validation
commands. `candidates/2` evaluates configured executors — modules implementing
`Prismatic.AIBridge.Provider` (`provider_name/0`, `capabilities/0`, `health/1`, `execute/2`) — and
names the missing capabilities; `plan/3` yields `:eligible`, `:no_executor` or `:human_required` per
ready issue. Configure executors with:

```elixir
config :prismatic, Prismatic.Milestones, executors: [MyApp.ClaudeCodeProvider]
```

Nothing executes today. Cost, quota and historical performance are not modelled because the
platform does not measure them yet; the router says "eligible or not" rather than inventing a score.

## Execution specification (provider-neutral contract)

`Prismatic.Milestones.Execution.Specification.build/3` derives, for one issue, the contract any
executor receives: `milestone {key, title, revision}`, `issue {key, title, kind, type, priority,
estimate_minutes}`, `goal`, `context {summary, current_state, desired_state}`, `scope`,
`constraints`, `dependencies {requires, decisions [{id, status, decision}], discovered_from}`,
`acceptance_criteria`, `validation` (declared commands + doctrine validation commands),
`regression`, `evidence_requirements`, `doctrine {universal, applicable, not_applicable,
unclassified}`, `capabilities`, `autonomy`, `human_required`, `done_condition`, `provenance` and
`extensions {provider_specific}`. It is derived at hand-off time, never stored, and appears per
ready issue in `mix milestone.inspect --format json` (`execution.<key>.specification`).

`to_handoff_request/2` wraps it in an AIBridge handoff request (`intent` from the issue kind:
implementation/infrastructure/documentation → `implement`, investigation → `analyze`, validation →
`verify`; a decision issue is `{:error, :human_required}`) that validates against
`Prismatic.AIBridge.Schemas.handoff_request/0`. Nothing in the core contract names a provider, a
model or a vendor runtime; a runtime may only add data under `extensions.provider_specific`, which
the planning plane never reads. The polyglot contract test
(`apps/prismatic/test/prismatic/milestones/execution/specification_test.exs`) pins the shape with
`apps/prismatic/test/fixtures/milestones/execution_specification.json`, scans keys and values for
vendor names, proves the extension block is optional and non-semantic, and feeds the same request to
two independent provider adapters (`Prismatic.AIBridge.Provider.MockClaude` and `MockOpenAI`). Both
are mocks: the contract is proven at the boundary, not end to end.

## Provenance (current and intended)

Today an execution is reconstructable from GitLab alone: issue `#iid` ↔ spec key and revision
(marker), commits referencing `#iid` (GITL), the Completion Report, and the milestone status region.
The intended durable record is one row per attempt — spec key, issue key, spec revision, executor,
model/capabilities, repository revision, worktree, start/end, result, MR, validation, review,
evidence, decision — for which `Prismatic.AIBridge.Handoff` + `GateResult` (in-memory) and
`Prismatic.Agents.Schema.AgentExecution` (`agent_executions` table) are the candidates. It is
deliberately deferred until an executor exists to write it.

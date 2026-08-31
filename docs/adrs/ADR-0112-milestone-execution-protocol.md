# ADR-0112: Milestone Execution Protocol — a planning plane over GitLab

**Status:** Proposed
**Date:** 2026-08-31
**Authors:** Claude Code Agent (session-driven, `wt/claude/mission-control/20260830-214947`)
**Reviewers:** Tomáš Korcak (korczis) — pending review
**Supersedes:** None
**Superseded by:** None

## Context

Prismatic already has three partial answers to "how does intent become tracked, executable work":

- `scripts/gitl-create-issue.sh` — the only wired GitLab issue creator (justfile, commit-msg hook,
  `/gitlab` and `/commit` skills). It creates one rich issue at a time, dedupes by exact open title,
  and defaults the milestone to the first active one (the 2026-05-08 hygiene audit attributed 105
  misrouted issues to that default).
- `Prismatic.Issues` — a supervised, ETS-only runtime tracker whose Ecto schema `"issues"` has no
  migration, with `dependencies`/`blocked_by` fields that are never sent to GitLab, and a Req-based
  adapter (`Prismatic.Issues.Adapters.GitLab`) whose tests defined a mock that was never injected.
- `prismatic_issue_intel` — a rich incident-shaped issue schema with validator and scorer, depended
  on by no application, whose GitLab integration is a stub that never calls the API although its Mix
  task documents auto-creation.

Around them sit a dormant `Prismatic.GitLab.*` supervision tree (never started), curl scripts that read
`.claude/milestones/`, and the untested `Prismatic.AIBridge.*` collaboration-bus slice (mission, decision,
claim, provider port, handoff, gate result — 24 test files, zero callers). None of this can answer, for a
milestone: what outcome must become true, what is out of scope, which decisions were made, what
depends on what, which work is executable now, which doctrines apply, or whether autonomous execution
is safe. Autonomous agents therefore either invent that context per issue or skip it.

Two external facts constrain the design. The GitLab namespace is on the **free** plan, so issue links of
type `blocks`/`is_blocked_by` are unavailable (`relates_to` only). And the repository's standing rule is
that GitLab issues/milestones/commits are the system of record for work state.

The full archaeology (reuse/extend/delete matrix, evidence per claim) is in
`.claude/session-context/2026-08-31-mission-control-archaeology.md`.

## Decision

Introduce a **planning plane** — `Prismatic.Milestones` in `apps/prismatic` — that compiles a typed
milestone specification into a validated issue DAG and projects it into GitLab, and keep the
**control/record plane** in GitLab and the **execution plane** behind a seam.

1. **GitLab stays canonical.** The milestone and its issues in GitLab are the work state. Prismatic keeps:
   the *specification* (`.aiad/milestones/<key>.milestone.yaml`, human-authored, versioned by
   `metadata.revision`), a *projection cache* (`<key>.gitlab.json`, GitLab identities only, safe to delete),
   and *derived* readiness computed at inspection time. No second issue database.
2. **The specification is executable.** `Prismatic.Milestones.Spec` carries intent, scope, decisions,
   assumptions, risks, acceptance, evidence requirements, doctrine applicability, an execution policy
   (autonomy L0–L3, parallelism, escalation triggers) and issues. `IssueSpec` is the per-issue contract
   (objective, context, scope, `requires`/`relates`/`supersedes`/`discovered_from`, decision
   dependencies, acceptance criteria, validation, regression, evidence, risks, doctrine overrides,
   execution requirements). Sections are proportional; the validator, not the schema, decides what is
   missing.
3. **Reuse before invention.** Decisions are `Prismatic.AIBridge.Decision` (a `:proposed` decision is an
   unresolved one). Acceptance criteria are `AIAD.ExecutionPlan.AcceptanceCriteria`. Doctrine names are
   validated against `Prismatic.NCLB.Inventory.Pillars` and the universal set is derived from the
   pre-commit alias (`PlatformTruth.parse_precommit_blocking_pillars/0`); nothing hardcodes a pillar
   list or count. The DAG is built on OTP `:digraph` (cycle *paths* via `get_cycle/2`, acyclicity via
   `digraph_utils`); no graph library is added. GitLab I/O goes through the existing
   `Prismatic.Issues.Adapters.GitLab`, extended with milestone find/create/update, raw issue
   create/update/get/list (paginated), issue links, an `api_base` fix and injectable Req options so it
   is testable without network. Credentials remain `GITLAB_TOKEN`/`GITLAB_PROJECT_ID`.
4. **The compiler is the gate.** `Prismatic.Milestones.Validator` returns structured findings with stable
   codes (`DAG_CYCLE`, `UNKNOWN_DEPENDENCY`, `MISSING_ACCEPTANCE_CRITERIA`, `UNRESOLVED_DECISION`,
   `UNCLASSIFIED_PILLAR`, `NOT_APPLICABLE_WITHOUT_RATIONALE`, `SECURITY_WITHOUT_VALIDATION`,
   `PERF_WITHOUT_MEASURABLE_CRITERION`, `MISSING_FINAL_VALIDATION`, …), the derived graph, ready/blocked
   issues with reasons, and an autonomy verdict that always names its reasons. There is no numeric
   score.
5. **Dependencies are encoded where every GitLab tier can hold them.** Each issue body contains a
   machine-managed `## Dependencies` block (canonical) and a correlation marker
   `<!-- prismatic-milestone:begin {"spec":…,"issue":…,"rev":N} -->`; `relates_to` links are added for
   navigation. Readiness is derived, never stored in GitLab.
6. **Projection is idempotent and preserves humans.** `preview` (no network) → `plan` (diff against a
   reconciled remote state) → `apply`. Existing issues are found by marker (title as legacy fallback), so
   retries converge. Text outside the managed region is always preserved; a human edit *inside* the
   region at the current spec revision is reported and skipped (`--force-managed` to override); a
   revision bump regenerates the region. Managed labels are `type/`, `scope/` and `priority/`;
   readiness is never projected as a label; `status/*` and `blocked` belong to executors and humans
   (`blocked` / `status/blocked` is read back as an external block).
7. **Autonomy is bounded in the spec.** L0 bookkeeping, L1 tactical replanning (split, add discovered
   dependency, reorder, narrow supporting issue), L2 scope/architecture change (escalate), L3 intent change
   (human). The milestone declares the maximum level; an issue may lower it; the validator rejects an
   issue asking for more than the policy allows and blocks autonomy while any wired pillar is
   unclassified or any decision is unresolved.
8. **The execution plane is a seam, not a simulation.** `Prismatic.Milestones.Execution` derives an
   executor requirement per issue (capabilities = `Prismatic.AIBridge.Handoff.intents/0` ∪
   `Prismatic.AIBridge.Participant.capabilities/0` ∪ the model-level allow-list mirrored from
   `Prismatic.LLM.Capabilities`, which only defines a type)
   and ranks configured executors implementing `Prismatic.AIBridge.Provider`. No executor is shipped and
   none is faked; `Prismatic.Auto.*` (a loop with no implement step) and `PrismaticAgents.MissionOrchestrator`
   are explicitly not reused.
   What crosses the seam is `Prismatic.Milestones.Execution.Specification`: a derived, JSON-ready
   contract (goal, context, scope, constraints, dependencies, acceptance criteria, validation,
   evidence, doctrine applicability, capabilities, autonomy, done condition, provenance) embedded in
   an AIBridge handoff request. Provider identity is confined to the addressed participant and to
   an optional `extensions.provider_specific` block the planning plane never reads; a contract test
   pins the shape with a fixture and feeds the same request to two independent provider adapters.
9. **Invocation surface** follows the control-plane conventions: Mix tasks `mix milestone.validate`,
   `mix milestone.inspect`, `mix milestone.sync`, `mix milestone.new`; `just milestone-*` recipes; the
   `/milestone` skill as the lifecycle entry point, with `/gitlab` and `/project-roadmap` routing to it.

## Alternatives considered

- **Nest under `Prismatic.Issues.*`** (the synthesis agent's preference). Rejected: `Prismatic.Issues` is
  the ETS runtime tracker with its own state machine and adapters; mixing a planning contract into it
  blurs the plane boundary this ADR exists to draw. The adapter under it is reused as-is.
- **Extend `PrismaticIssueIntel.Issue` into the issue contract.** Rejected for the MVP: its validator makes
  a recovery playbook an *error* for any p0–p2 issue regardless of type, its pillar list is hardcoded and
  drifted, and no application depends on the app. Its `autonomous_execution`, `pillars_applicable` and
  quality-scoring ideas informed the design; a later convergence can map `IssueSpec` onto it.
- **Reuse `Prismatic.Orchestrator.DependencyGraph`.** Rejected: typed on `Job.t`, reports `:cycle_detected`
  without the path, and lives in an unsupervised orchestrator; `:digraph` gives the path with zero new
  code paths. The umbrella already holds 27 topological-sort implementations — that consolidation is
  filed, not expanded here.
- **A JSON schema + `ex_json_schema` for specs.** Deferred: the Elixir builder is authoritative; a second
  definition would drift.
- **GitLab `blocks` links as the dependency store.** Unavailable on the free plan and would make the
  planning plane depend on a paid feature.
- **Storing GitLab ids back into the spec file.** Rejected: tooling must not rewrite human-authored
  specs; the sidecar cache is explicitly a cache.
- **A durable execution-attempt table now.** Deferred: `AIBridge.Handoff`/`GateResult` and
  `Prismatic.Agents.Schema.AgentExecution` are the candidates; introducing a table before an executor
  exists would be schema without a consumer.

## Consequences

- Positive: one place answers "what is ready and why"; on sequential retries duplicate creation is
  structurally impossible for spec-driven issues and the milestone (both are resolved by marker before
  anything is created; a lock file serialises applies from one checkout, concurrent applies from
  different machines are not protected); doctrine claims require applicability with rationale; humans
  keep control of what they write in GitLab; the first executor can be added without touching the
  planning plane.
- Negative / accepted: two issue-body dialects coexist (the shell script's 22-section RFC body for
  ad-hoc issues, the projected contract for milestone issues) until a later convergence; the free-plan
  limitation means GitLab's own UI cannot show blocking relations; dev/test share one build directory in
  worktrees, so env switches are slow (pre-existing).
- Debt recorded, not fixed here: dead `Prismatic.GitLab.*` tree, root `lib/mix/tasks/gitlab.*` (uncompiled
  but referenced by `.githooks/post-commit`), `Prismatic.Utils.GitLabClient` (its Finch pool is never
  started), stale `GITLAB_TOKEN` in the local env (401), IINTEL hook/policy fiction, the broken
  `mix adr.create` in dev (`ex_machina.app` missing); inside the extended adapter, the legacy
  `sync/2` path still writes `type::` scoped labels while the raw surface follows the GITL `type/`
  taxonomy and `parse_labels/1` drops `type/`-style labels on read, and `list_remote/1` (one page,
  `state=opened`) coexists with `list_issues_raw/2` (paginated, fails closed); the dead
  `Prismatic.GitLab.MilestoneAutomator` sits beside the new plane until its deletion lands; the managed
  region embeds the environment-derived universal pillar set (see `gitlab.md`, known limitation).

## Rollout and rollback

Incremental: the planning plane is additive and inert until a spec is authored. The first spec is this
mission's own milestone (`.aiad/milestones/milestone-execution-protocol.milestone.yaml`), which doubles
as the golden path. Existing milestones keep working untouched; a legacy issue is adopted by placing the
managed region above its existing body. Rollback is deleting the `Prismatic.Milestones` modules, the
tasks and the skill; the adapter extensions are backwards compatible and stay.

## References

- Archaeology: `.claude/session-context/2026-08-31-mission-control-archaeology.md`
- Architecture and runbook: `docs/architecture/milestones/README.md`
- Prior art consumed: ADR-0099 (prompt artifact contract), ADR-0105 (artifact provenance graph),
  ADR-0111 (authority boundary for self-modifying subsystems), the 2026-08-26 evidence-driven
  convergence split (topics 03, 05, 08)

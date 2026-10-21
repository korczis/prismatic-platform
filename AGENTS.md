# AGENTS.md — Agent Ecosystem Navigation Hub

**Version**: 19.5.0 (23-pillar doctrine: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+BURL+CDUP+TEAM+SCTX+FAST)
**Last updated**: 2026-09-01
**Statistics**: native Claude Code specialists live in `.claude/agents/`, AIAD agents in `.aiad/agents/` and AIAD commands in `.aiad/commands/`; counts are measured, never hand-written (`mix truth.report`)

This file describes **who does what** when work is delegated to a Claude Code subagent. How the
Claude Code control plane itself is built, and how to extend it without letting it sprawl again, is
documented in [`docs/development/claude-code-tooling.md`](docs/development/claude-code-tooling.md).
The operational contract for this repository is [`CLAUDE.md`](CLAUDE.md).

> Two separate agent surfaces exist. `.claude/agents/` (this file's scope) is Claude Code's native
> subagent catalog — 14 specialists, selected by description-based routing. `.aiad/agents/` is the
> AIAD (AI-Assisted Development) standard's vendor-neutral agent registry — 552 entries, tracked
> dynamically by `PlatformTruth` and consumed by runtime code and other registries. They are
> different subsystems; do not conflate their counts.

## You don't need to know their names

Specialists are selected automatically from their description. Phrase the task naturally — "walk this
supervision tree and explain what happens when a child crashes" finds `elixir-otp-engineer` on its
own, just as "verify whether this hook actually blocks anything" finds `doctrine-auditor`.

Explicit orchestration is invoked with `/orchestrate`, and only when task decomposition itself is the
hard part. A routine task does not need it.

## The specialist roster

A specialist exists only when it benefits from **separate context, different tools, or a different
model**. Domain knowledge alone belongs in a skill or in a `.claude/rules/` rule, not in a dedicated
agent.

### Implementation

| Agent | Scope |
|---|---|
| `elixir-otp-engineer` | GenServers, supervision trees, process ownership, restart semantics, typed errors |
| `liveview-ui-engineer` | LiveView and HEEx, mount lifecycle, `live_session`, JS hooks, Flowbite markup |
| `ecto-storage-engineer` | schemas, queries, migrations, indexes, polyglot persistence |
| `elixir-test-engineer` | ExUnit, property tests, generators, regression tests, flaky-test diagnosis |
| `perf-engineer` | slow queries, N+1, mount latency, memory growth, process bottlenecks |
| `osint-investigator` | OSINT adapters, parsing, rate limiting, chain of evidence |
| `release-engineer` | builds, releases, CI, git hooks, runtime configuration |
| `dd-analyst` | due diligence and M&A, ownership structures, beneficial owners, Czech and EU registries |
| `docs-maintainer` | README, moduledoc, guides, ADRs — and verifying that documented commands actually exist |

These write to code. When several run concurrently, each gets `isolation: worktree` and non-overlapping
file ownership.

### Review and analysis

| Agent | Scope | Writes |
|---|---|---|
| `code-reviewer` | correctness, error paths, silent failures, drift from conventions | no |
| `security-auditor` | injection, authorization, secret exposure, unsafe deserialization | no |
| `elixir-architect` | context boundaries, umbrella decomposition, migration strategy | no |
| `doctrine-auditor` | verifies a declared gate actually runs and can fail | runs checks, does not edit |
| `repo-explorer` | quickly finds where something is defined and used | read-only, runs `mix git_trees` |

`code-reviewer` and `security-auditor` overlap in tools and model with the built-in `/code-review` and
`/security-review` commands. They exist because they carry specific experience from this repository —
notably the `{:ok, []}` parse-failure-as-clean-result disaster and the patterns catalogued in `seal.ex`.
**For general review, reach for the built-in command first**; use these two when you need that domain
lens or two independent looks at the same change.

## Delegation

The rule lives in `CLAUDE.md`: identify independent work streams up front and launch independent
agents **in one turn, in the same message**. Keep work serial when dependencies, file overlap, or a
shared lock force it.

Parallelism is an optimization, not a ritual. **There is no minimum agent count.** Spinning up agents
to look busy costs real time and produces worse answers than doing the work directly.

Brief a read-only agent to return a **conclusion, not file contents** — the point of a delegated search
is not paying for its output twice.

## Adding a specialist

Before creating one, answer: does it need separate context, different tools, or a different model? If
not, it belongs in a skill or a rule.

The description must enable routing. Usable: *"Reviews OTP supervision trees, process ownership,
message flow and restart semantics."* Not usable: *"An elite agent for high-quality missions."*

Least sufficient permissions. `Bash` is a write capability — an agent that has it is not read-only, no
matter what its description claims. Validated by `scripts/claude-tooling-lint.sh`.

The catalog is capped at 25 specialists. When approaching the cap, consolidate instead of adding.

## History

Through August 2026 this catalog held 546 subagent definitions wired in via symlinks, roughly half
of them template clones and over a hundred product-vision descriptions rather than engineering
capabilities. The mapping of what moved where is in
[`.claude/MIGRATION_MAP.md`](.claude/MIGRATION_MAP.md). The original files remain in
`.claude/archives/2026-08-15-tooling-migration/`.

---

## Milestone-backed work — preferred for coherent features, refactors and programs

> **Rule**: when a task is a coherent piece of work with more than a couple of steps, prefer a
> milestone-backed execution contract over ad-hoc issues: `/milestone propose <key>` turns the
> synthesis into `.aiad/milestones/<key>.milestone.yaml`, `mix milestone.validate` compiles it
> (findings, issue DAG, ready work, autonomy verdict) and `mix milestone.sync --apply` projects it
> into GitLab, which remains the system of record. Reference: `docs/architecture/milestones/README.md`,
> ADR-0112, code `Prismatic.Milestones`.

Agents executing milestone-backed work MUST: respect the milestone's intent and scope; read the
issue's `## Dependencies` and claim only issues `mix milestone.inspect <key> --remote` reports as
READY; work in a dedicated worktree; reference the issue in every commit; record evidence in the
issue's Completion Report; report discovered dependencies as spec changes (L1, with a rationale and a
`metadata.revision` bump); and escalate architecture or scope changes (L2) and intent changes (L3)
instead of deciding them. Agents MUST NOT silently broaden scope, create duplicate issues (the sync is
idempotent — re-run it), close issues without evidence, declare a milestone complete from issue counts,
rewrite milestone intent to match what was built, or bypass doctrine validation. Autonomy levels and
finding codes: `docs/architecture/milestones/autonomy.md`.

---

## Worktree OS — mandatory for non-trivial agent work

> **Rule**: before a non-trivial code change, run `just wt-current`. If the output is `ROOT`, create a
> worktree via `just wt-new <agent> <purpose>`. No two AI sessions may edit the same files in the
> shared root working copy. Pre-commit hooks 53 + 54 enforce this.

### Mandatory pre-flight for AI agents

```bash
just wt-current                      # 1. find out where you are
just wt-new <agent> <purpose>        # 2. if ROOT and the task is not trivial-docs
cd ../prismatic-worktrees/<id>
source scripts/worktree-env.sh
just wt-claim <paths>                # 3. declare your scope
just wt-doctor                       # 4. before every commit
just wt-test standard                # 5. before merge
just wt-merge <id> main              # 6. atomic merge
```

### Agent enum

`human · claude · codex · chatgpt · autoheal · ci · release · emergency`

Use whichever best matches the session type. Codex and ChatGPT review sessions should be read-only.

### Full reference

- **Doc**: [docs/development/git-worktree-operating-system.md](docs/development/git-worktree-operating-system.md)
- **Policy**: [.aiad/policies/wos-worktree-os-doctrine.policy.md](.aiad/policies/wos-worktree-os-doctrine.policy.md)
- **Commands**: `just wt-help`

---

## Session Context Timestamp Doctrine (SCTX) — mandatory for agents producing documentation

> **Rule**: agents generating session-context files MUST use an ISO 8601 date prefix (`YYYY-MM-DD`) in
> the filename. The platform's operational memory depends on chronological ordering of decisions and
> missions. Without a date, a future agent (or human) cannot determine when something happened or in
> what order.

All new files generated by agents in `.claude/session-context/` MUST follow:

```
YYYY-MM-DD-{mission-slug}[-phase-indicator].md
```

**Examples of correct agent artifacts**:
```
✅ 2026-05-23-worktree-os-rollout-complete.md
✅ 2026-05-23-orchestration-topology-report.md
✅ 2026-05-23-issue-intelligence-pipeline-phase3.md
```

### Agent responsibilities

- **Before creating a session file**: plan the filename using today's date + mission slug.
- **During execution**: track mission status, deliverables, decisions.
- **End of session**: write to `.claude/session-context/YYYY-MM-DD-{slug}.md` before the final commit.
- **Commit message**: reference the session file: `docs(session-context): 2026-05-23-{slug}`.
- **Link from MEMORY.md**: add an entry with a relative link to the session file.

### Enforcement

`.githooks/pre-commit.d/75-session-context-timestamp-enforcement` validates all new `.md` files in
`.claude/session-context/`. It is dispatched by `.githooks/pre-commit` (Layer 7) behind an
`[ -x ... ]` guard — verify both dispatch and the executable bit before claiming enforcement.
Full documentation: [.claude/session-context/README.md](.claude/session-context/README.md).

### Vendor-neutral handovers

`.claude/session-context/` is the Claude-native store this section governs. Cross-client
continuation checkpoints go through `majordomus handover` into `.ai/local/state/handovers/`
instead — git-validated, client-agnostic, never staged. See
[ADR-0114](docs/adrs/ADR-0114-majordomus-supervisory-control-layer.md) and the `/handover` skill;
recovery on session start is `majordomus context` + `majordomus handover --resolve`.

---

## Operational Discipline Enforcement — mandatory before agent expansion

All agents operate under operational discipline. Core postulates:

- **one wedge first** — an agent focuses on one thing in depth, not scattered capability additions
- **evidence-backed claims only** — every agent claim carries measurable evidence, not speculation
- **operational trust over mythology** — trust operational measurements and data, not sensational narratives
- **boring external posture** — agents communicate professionally, without dark-knight persona or weapon-system framing
- **topology/provenance/uncertainty** — map exactly where an agent's information comes from, how stale it is, and how far it can be trusted
- **no uncontrolled sprawl** — every new agent needs demonstrated necessity, not "would be nice"

Full text: [docs/doctrine/OPERATIONAL_DISCIPLINE.md](docs/doctrine/OPERATIONAL_DISCIPLINE.md)

---

## Universal doctrine enforcement (mandatory, all sessions)

The 23-pillar doctrine (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+
NLLB+HYGIENE+BURL+CDUP+TEAM+SCTX+FAST) applies to every session and every agent. Per-pillar detail,
banned patterns, and enforcement mechanics live in
[Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md) and in
`CLAUDE.md`. This file does not duplicate that content — see `CLAUDE.md` for what actually blocks a
commit.

**Hard constraints that apply to every agent**: no stubs/mocks/placeholders in `lib/`, every bug fix
ships with a regression test, `--no-verify` is forbidden, `String.to_atom/1` on unbounded input is
forbidden, bare rescues are forbidden, unbounded `Repo.all` is forbidden.

---

## Commit gate enforcement (non-bypassable)

Every agent operating in this repository is bound by
[`docs/ai-review/ENFORCEMENT_CONTRACT.md`](docs/ai-review/ENFORCEMENT_CONTRACT.md). The contract is
the authority over hook output, override messages, and remediation guidance.

**Mandatory agent behaviour**:

1. **Never recommend `git commit --amend`** as remediation for a failed pre-commit gate. The correct
   remediation is to fix the violation and commit again.
2. **Never recommend "create a follow-up commit to address the issues"**. A failed gate means the
   commit was not created; there is nothing to follow up on.
3. **Never suggest `--no-verify`**. It is detected by `pre-commit.d/46-team-no-bypass-check`, logged to
   `.aiad/audit/no_verify_attempts.jsonl`, and refused at push time.
4. **Never suggest the deprecated env vars** `SKIP_AI_REVIEW`, `AI_REVIEW_BYPASS`, or `EMERGENCY_PUSH`.
   They have no effect on the gate (contract §5.4).
5. **Never suggest the deprecated commit-message tag** `[skip-ai-review]`.
6. **If a hook prints "override possible" but the policy rejects it, the policy wins.**
7. **Fail closed on ambiguity.** If it is unclear whether a gate result is PASS, treat it as FAIL.
8. **Do not initiate an override on your own.** You MAY help a human prepare the four
   `AIAD-Override-*` trailers, but only after the human explicitly asks for an override and supplies a
   ticket/incident id.
9. **Every DX-tooling change to hooks, gates, scripts/hooks/, or scripts/check-aiad-enforcement.sh MUST
   include a regression test** in `test/hooks/aiad_commit_gate_test.sh` that proves the new behaviour
   matches the contract.

Reference: [Enforcement Contract](docs/ai-review/ENFORCEMENT_CONTRACT.md) ·
[Fix Report](docs/ai-review/ENFORCEMENT_FIX_REPORT.md) ·
Canonical runner: `scripts/hooks/aiad-commit-gate.sh` ·
Override validator: `scripts/hooks/aiad-override-policy.sh` ·
Static scanner: `scripts/check-aiad-enforcement.sh`.

---

## Model routing

Task character decides, not prestige:

- **opus** — adversarial review, security audit, architecture, heavy synthesis, gate verification
- **sonnet** — routine implementation, refactoring, tests, UI
- **haiku** — mechanical scanning, inventory, search, documentation
- **inherit** — when specialization doesn't justify its own model choice; the agent runs on the session's model

Effort (`low`/`medium`/`high`/`xhigh`/`max`) is set only where it differs from the session default.
Never pin a dated model ID — use the alias so configuration moves forward with upgrades.

---

## MCP stdio process hygiene

**Risk**: Claude Code spawns `mix mcp.stdio` per session via `.mcp.json`. When a Claude Code session
dies uncleanly (Cmd+Q, kernel kill), the spawned process can survive. Each orphan holds a Postgres
connection pool slot — 3-5 orphans exhaust `max_connections=100` and HTTP hangs for 60s+.

**Detection**:
```bash
pgrep -f "mix mcp.stdio" | wc -l     # > 1 = potential orphans
psql postgres -c "SELECT count(*) FROM pg_stat_activity;"  # > 80 = near the limit
```

**Cleanup**:
```bash
mix mcp.cleanup_orphans              # dry-run, lists candidates
mix mcp.cleanup_orphans --kill       # kills only repo-local orphans
```

**Automatic safeguards** (since 2026-05-08):
- `mix mcp.stdio` sets `MCP_STDIO_MODE=1` → `Prismatic.Repo.pool_size: 1` (instead of 5) in dev.exs
- `Prismatic.MCP.OrphanReaper` runs as a one-shot Task at `phx.server` boot, killing stale repo-local stdio processes
- `Prismatic.MCP.ServerManager.terminate/2` sends SIGTERM + 2s grace + SIGKILL to all tracked OS pids
- Implementation: `apps/prismatic_mcp/lib/prismatic/mcp/orphan_reaper.ex`, `mix mcp.cleanup_orphans`

**For parallel Claude Code sessions**: close old sessions with `Cmd+W` (clean exit), not `Cmd+Q` which
can kill the process before cleanup. If `mix phx.server` starts slowly (>30s), check for orphans.

---

## Cross-references

- **Platform documentation**: [`CLAUDE.md`](CLAUDE.md)
- **Claude Code tooling architecture**: [`docs/development/claude-code-tooling.md`](docs/development/claude-code-tooling.md)
- **Migration record**: [`.claude/MIGRATION_MAP.md`](.claude/MIGRATION_MAP.md)
- **AIAD standard**: [`.aiad/README.md`](.aiad/README.md) — the vendor-neutral 552-agent registry
- **Session context**: [`.claude/session-context/`](.claude/session-context/)
- **Repository setup**: [`README.md`](README.md)

**Verification method**: `find .claude/agents/ -maxdepth 1 -name '*.md' | wc -l` = 14 native specialists
| `find .aiad/agents/ -name '*.agent.md' | wc -l` = 552 AIAD registry entries (dynamic, see
`mix truth.report`).

---

*Co-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>*

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)

<!-- majordomus:begin 5a65e73625bb 11141bcdcfcb68ec -->
# Majordomus bootstrap (generated)

The provider-neutral AI context and governance layer lives under [`.ai/`](.ai/). The
agent catalog above this generated region is Prismatic's own and still applies.

Before substantive planning, implementation, review or repository mutation:

1. read [`.ai/README.md`](.ai/README.md) and follow its discovery protocol,
2. load the effective rules under `.ai/repo/rules/` and resolve their dependencies,
3. load only the skills, workflows and knowledge the task is about,
4. never load `.ai/local/` implicitly; it is this checkout's own state and not context.

This repository is supervised by Majordomus. At every session start, run
`majordomus serve ensure`, `majordomus mesh status`, then `majordomus context`;
report startup failures and inactive mesh with their reasons. Do not wait for a user request.
Take the task lifecycle from `.ai/repo/workflows/task-lifecycle.md` (outliving one session:
`.ai/repo/workflows/large-task.md`); `check` and `finish` refuse work outside the task's scope.
Profile `implementation`, checkpoint interval `15m`. After every completed
step, follow `.ai/repo/workflows/mesh-coordination.md` (rule `project.mesh-consulted-every-step`).

Before working under a path, run `majordomus context resolve <path>` (or read the
`README.md` chain from `.ai/` down to that directory): each document adds to its
ancestors and the nearest one does not replace them. A provider's own nested-file
loading is an optimisation; the Majordomus resolution is what applies.

Worktrees follow the Worktree OS section above (`just wt-new`, `../prismatic-worktrees/`),
not Majordomus's `-wt` topology; do not use `majordomus worktree create` or `migrate` here.

A `.majordomus/` directory, if present, is an optional tool installation, not repository context.
<!-- majordomus:end -->

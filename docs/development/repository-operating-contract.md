# Repository operating contract (on-demand detail)

This file holds the operating-contract sections that `CLAUDE.md` used to carry inline. `CLAUDE.md`
is loaded into every session and is held to an enforced instruction budget
(`scripts/test-instruction-budget.sh`: 150 lines / 9000 bytes), so the detail lives here and
`CLAUDE.md` points at it. Read this when you need the exact commands, the worktree mandate, what
blocks a commit, delegation rules, or the completion standard.

## Commands that actually exist

| Purpose | Command | Backing |
|---|---|---|
| Environment setup | `just setup` | `mix dev.setup` |
| Fast check | `just check` | `mix check.fast` |
| Pre-commit gate | `just precommit` | `mix check.precommit` |
| Full CI gate | `just ci` | `mix check.ci` |
| Strict (dialyzer) | `just strict` | `mix check.strict` |
| Format | `just format` | `mix format` |
| Lint | `just lint credo` · `just lint dialyzer` | |
| Tests | `just test fast` · `just test all` | |
| Dev server | `just serve` | port 4000 |
| Fast repo orientation | `mix git_trees find <pattern>` · `mix git_trees apps` | index over `git ls-tree` |
| Claude tooling validation | `scripts/claude-tooling-lint.sh` | |
| Worktree lifecycle | `just wt-audit` · `just wt-sweep` · `just wt-reconcile` | `scripts/wt/lifecycle.sh` |

Before running a command that isn't in this table, verify it exists (`just --list`,
`mix help <task>`). This repository's documentation has historically listed Mix tasks that never
existed.

## Worktree — mandatory for non-trivial work

Non-trivial work does not run in the shared root working copy. Multiple sessions work here in
parallel.

```bash
just wt-new claude <purpose> origin/main   # branch from origin/main
cd ../prismatic-worktrees/claude-<purpose>-*
source scripts/worktree-env.sh             # isolated PHX_PORT, MIX_BUILD_ROOT
just wt-claim <paths>                      # declare path ownership
just wt-doctor && just wt-test fast
```

Land through a GitLab merge request. Afterwards the worktree is provably landed:
`just wt-audit` shows it as `LANDED_RETIRABLE`, `just wt-sweep --apply` retires it. A tree that is
left dirty is never removed automatically — commit it, or snapshot it and use
`just wt-retire <id> --rescued-as <ref>`. Full surface: `just wt-help`. Full documentation:
[docs/development/git-worktree-operating-system.md](docs/development/git-worktree-operating-system.md).
Policy: [.aiad/policies/wos-worktree-os-doctrine.policy.md](.aiad/policies/wos-worktree-os-doctrine.policy.md).

Only read-only audit, trivial documentation edits, and release orchestration are permitted in the
root working copy. Before any work, check `git status` — another session's work-in-progress must
not get mixed with yours. Full agent pre-flight checklist and the `wt-*` enum: see
[`AGENTS.md`](AGENTS.md).

## What actually blocks a commit

`core.hooksPath` = `.githooks`. The entry point `.githooks/pre-commit` actually blocks on:

1. inline ZERO and SEAL grep scans,
2. `mix check.precommit` — `mix format --check-formatted`, `mix compile.strict`,
   `mix check.doctrines --changed`, validation scripts in `scripts/`, `mix truth.validate`.
   `mix compile.strict` fails on any warning recorded for an `apps/*` project; a root
   `mix compile --warnings-as-errors` exits 0 while a child app prints one, so its exit
   status is not evidence of a warning-free tree (#2070),
3. the AI review gate (`.githooks/pre-commit.d/03-ai-review-gate`) —
   contract: [`docs/ai-review/ENFORCEMENT_CONTRACT.md`](docs/ai-review/ENFORCEMENT_CONTRACT.md),
4. the BURL and CDUP hooks (`47-burl-base-url-hygiene`, `48-cdup-component-duplication`),
5. the SCTX session-context timestamp hook (`75-session-context-timestamp-enforcement`),
6. the commit signature check (`60-commit-signature-check`).

Other scripts under `.githooks/pre-commit.d/` are not invoked by the dispatcher — do not rely on
them, and do not claim they enforce anything. Doctrine pillars are enforced by `mix check.doctrines`
(Elixir), not by shell scripts of the same name. Full pillar-by-pillar enforcement table (which are
pre-commit BLOCK vs CI vs advisory): [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md).

`--no-verify` is forbidden — detected by `.githooks/pre-commit.d/46-team-no-bypass-check` (run from
`commit-msg`) and refused at push time by `.githooks/pre-push-aiad-gate-marker`, which accepts only
commits that a gate record in `.aiad/audit/commit-gate-passed.jsonl` (or the worktree's staged
passes) names or binds to by tree and parent, empty commits, and merges whose
`git diff-tree -c` is empty. Rebasing or cherry-picking a gated commit strips its marker. When a
gate fails, fix the cause and create a **new** commit; never amend. Every bug fix carries a
regression test. Full commit-gate contract and mandatory agent behaviour (never suggest `--amend`,
`--no-verify`, or deprecated bypass env vars): [`AGENTS.md`](AGENTS.md).

## Delegation and parallelism

For a non-trivial task, identify independent work streams **up front**. Delegate research, review,
or implementation concurrently when it shortens the critical path or provides independent
verification. Launch independent agents **in one turn, in the same message** — running independent
investigations serially wastes time.

Keep work serial when dependencies, shared writable state, file overlap, a build lock, or
coordination overhead force it. **Parallelism is an optimization, not a ritual** — a fixed minimum
agent count is a defect, not a contract.

When a long serial step holds a shared resource (`_build` lock, migration, port 4000, test
database), don't wait idle: run conflict-free work concurrently (read-only review, static analysis,
route inspection, test inspection, diff review). Never start a second process that competes for the
same lock.

Specialists in `.claude/agents/` are selected automatically from their description — you don't need
to know their names. Invoke explicit orchestration with `/orchestrate`; a routine task doesn't need
it. Full specialist roster and routing guidance: [`AGENTS.md`](AGENTS.md).

When agents write to code concurrently, give each `isolation: "worktree"` and non-overlapping file
ownership at launch.

## Evidence and completion

- Back platform claims with evidence from the repository, not estimation. When documentation and
  reality diverge, reality governs — and say so out loud.
- Do not treat a running command, a progress summary, or a first failed attempt as completion.
  Continue through investigation, implementation, validation, and fixing until acceptance criteria
  are met, or until you hit a genuine external or irreversible blocker.
  If a step fails, diagnose first, then retry.
- Report results faithfully: if a test failed, say so with the output; if you skipped a step, say
  so.
- No placeholder implementations belong in `lib/`. Externally presented claims need a traceable
  origin.

## Where things are

| Need | Where |
|---|---|
| A procedure or domain workflow | `.claude/skills/` — lists via `/skills` |
| A rule scoped to specific paths | `.claude/rules/` |
| A domain specialist | `.claude/agents/` — lists via `/agents`, described in [`AGENTS.md`](AGENTS.md) |
| How the Claude tooling itself is built | [`docs/development/claude-code-tooling.md`](docs/development/claude-code-tooling.md) |
| Development standards | [`docs/guides/development.md`](docs/guides/development.md) |
| Operational discipline | [`docs/doctrine/OPERATIONAL_DISCIPLINE.md`](docs/doctrine/OPERATIONAL_DISCIPLINE.md) |
| Architecture and ADRs | [`docs/architecture/`](docs/architecture) · [`docs/adrs/`](docs/adrs) |
| Agent ecosystem overview | [`AGENTS.md`](AGENTS.md) |
| Migration record (546 agents → 14, 205 skills → 60) | [`.claude/MIGRATION_MAP.md`](.claude/MIGRATION_MAP.md) |

Prefer Claude Code's built-in commands (`/code-review`, `/security-review`, `/verify`, `/debug`,
`/context`, `/batch`, `/tasks`) over custom wrapper skills that duplicate them.

# CLAUDE.md — Prismatic repository operating contract

**Version**: 19.5.0 (vendor-neutral session continuity — 2026-09-01)
**Doctrine**: 23 pillars (3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+
RDME+NLLB+HYGIENE+BURL+CDUP+TEAM+SCTX+FAST). Full pillar detail, banned patterns, and enforcement
mechanics: [Core Enforcement Protocols](.claude/modules/reference/protocols/core-enforcement-protocols.md).

This file is loaded into **every** session. Only what Claude needs for nearly every task belongs
here. Everything else lives in `.claude/skills/` (procedures), `.claude/rules/` (path-scoped rules),
and `.claude/agents/` (specialists — see [`AGENTS.md`](AGENTS.md)), loaded only when needed.

Prismatic is an Elixir/Phoenix umbrella monorepo — a decision-support and OSINT workspace for
due-diligence, investigation, and M&A analysis.

## Language

All project text is written in English — documentation, code comments, commit messages, and
governance documents alike. Names of foreign institutions, registries, and official identifiers
(IČO, ARES, ISIR, Sbírka listin) are proper nouns and stay as they are inside English prose. If a
user writes in another language, mirror it for that turn; a user-supplied language directive always
wins.

## Topology

```
apps/            umbrella applications (mix.exs in each); current count via `mix git_trees apps`
  prismatic_web/   Phoenix + LiveView, largest application
  prismatic/       domain core, most Mix tasks
  prismatic_osint_sources/  OSINT adapters and sources
  prismatic_ir_pvm/         IR / process VM
config/          umbrella configuration
docs/            human-facing documentation
e2e-playwright/  E2E tests
scripts/         operational and validation scripts
.githooks/       git hooks (core.hooksPath points here)
.aiad/           AI-Assisted Development standard: policies, baselines, ratchets (runtime, not Claude)
```

Never hand-write application counts, agent counts, file counts, or health scores into this file —
they go stale within days. Measure them: `mix git_trees apps`, `mix health.score`,
`mix prismatic.stats.validate`.

## Milestone execution protocol

Coherent features, refactors and programs are planned as an executable milestone specification and
executed from GitLab (the system of record): `/milestone propose|validate|inspect|sync` →
`mix milestone.*` → `Prismatic.Milestones` (`apps/prismatic`). The spec (`.aiad/milestones/<key>.milestone.yaml`)
compiles into structured findings, a dependency-linked issue DAG, READY/BLOCKED work with reasons and
an autonomy verdict (L0 bookkeeping · L1 tactical replanning · L2 escalate · L3 human); the projection
into GitLab is idempotent and preserves human edits. Reference: `docs/architecture/milestones/README.md`,
[ADR-0112](docs/adrs/ADR-0112-milestone-execution-protocol.md), agent obligations in `AGENTS.md`.

## Session continuity

`.ai/` is the Majordomus layer (`majordomus`, [majordomus.dev](https://majordomus.dev/)) — see
[ADR-0114](docs/adrs/ADR-0114-majordomus-supervisory-control-layer.md). Distinct from
`.claude/session-context/` (Claude-native notes) and `.aiad/` (AIAD runtime standard). Continuing
prior work: `majordomus context`, then `majordomus handover --resolve`. Edit
`.ai/repo/policy.yaml`, never the generated `majordomus:begin` region, then `majordomus update`.

## Operating contract detail

Commands that actually exist, the worktree mandate, what blocks a commit, delegation and
parallelism, evidence and completion, and where things are:
[docs/development/repository-operating-contract.md](docs/development/repository-operating-contract.md).

<!-- majordomus:begin 5a65e73625bb fa7b759b4cdef3cd -->
# Majordomus bootstrap (generated)

The repository's provider-neutral AI context lives under [`.ai/`](.ai/). Everything
outside this generated region is Prismatic's own hand-written operating contract, and it
still applies; this region only routes into the Majordomus layer.

Read [`.ai/README.md`](.ai/README.md) and follow its discovery protocol: the effective
rules under `.ai/repo/rules/` with their dependencies, the workflows and knowledge the task
needs, and never `.ai/local/`.

Before working under a path, run `majordomus context resolve <path>` (or read the
`README.md` chain from `.ai/` down to that directory): each document adds to its
ancestors and the nearest one does not replace them. A provider's own nested-file
loading is an optimisation; the Majordomus resolution is what applies.

This repository is supervised by Majordomus. At every session start, run
`majordomus serve ensure`, `majordomus mesh status`, then `majordomus context`;
report startup failures and inactive mesh with their reasons. Do not wait for a user request.
The task lifecycle is `.ai/repo/workflows/task-lifecycle.md`; work that outlives one session
follows `.ai/repo/workflows/large-task.md`; the default profile is
`implementation`. `AGENTS.md` carries the same bootstrap for every other worker.
After every completed step of a task, follow `.ai/repo/workflows/mesh-coordination.md` and
rule `project.mesh-consulted-every-step` before starting the next one.

Worktrees follow Prismatic's Worktree OS, not Majordomus's `-wt` topology: create them with
`just wt-new <agent> <purpose>` under `../prismatic-worktrees/`, and see the Worktree OS
section of `AGENTS.md`. Do not use `majordomus worktree create` or `majordomus worktree migrate`
here.
<!-- majordomus:end -->

# ADR-0114: Majordomus as the supervisory control layer (.ai/)

**Status:** Proposed
**Date:** 2026-09-13
**Authors:** Tomas Korcak + Claude
**Reviewers:** —
**Supersedes:** [ADR-0113](ADR-0113-vendor-neutral-session-continuity-protocol.md)
**Superseded by:** None

## Context

ADR-0113 ported hzs_radar's `.ai/` session-continuity protocol as hand-maintained POSIX shell:
`scripts/handover`, `scripts/ai-context`, `scripts/prompt-log`, a `UserPromptSubmit` adapter and
an aggregator of six test scripts. Every one of those is code this repository has to keep alive.

The same protocol has since been generalised into Majordomus
([majordomus.dev](https://majordomus.dev/), `korczis/prismatic-majordomus`, MIT): a released,
checksum-verified binary that owns the `.ai/` layer and adds what the port never had — task scope
and a finish contract, an append-only ledger, decisions and open questions, projections of one
policy into the provider instruction files, a read-only MCP server, and `doctor`/`watch` that
report whether any of it is actually wired. Keeping both would mean two writers for handovers and
two prompt-capture hooks under one directory name.

## Decision

Adopt Majordomus (v0.6.0 at adoption) and retire the ADR-0113 port.

- **Layer** — `majordomus init --extend` created `.ai/manifest.yaml` and `.ai/repo/` (tracked);
  `.ai/local/` (task state, ledger, handovers, prompt capture) is checkout-local and gitignored.
- **Retired** — `scripts/{handover,ai-context,prompt-log}`, `scripts/hooks/log-user-prompt.sh`,
  `scripts/test-{ai-protocol,handover,ai-context,prompt-log,claude-prompt-hook}.sh`, and the
  `.ai/{README.md,context,handovers,history}` tree. `test-instruction-budget.sh` now asserts the
  Majordomus layer exists and that the retired commands do not reappear; `check.ci` runs
  `scripts/test-backup.sh` directly instead of through the removed aggregator.
- **Projections** — `.ai/repo/policy.yaml` projects into `CLAUDE.md` and `AGENTS.md` with
  `mode: region`: Majordomus owns only the marked block, the hand-written contract and catalog
  around it are untouched. No `GEMINI.md`.
- **Hooks** — `majordomus doctor` runs on pre-commit from `.githooks/pre-commit.d/80-majordomus-doctor`
  as an ADVISORY check (findings printed, never blocks), so it is deliberately absent from the
  policy's `enforcement` list. `majordomus finish --check` runs in `.githooks/pre-push` and blocks
  only while a Majordomus task is active; with no task it passes.
- **Claude Code hooks** — `majordomus capture install` wrote `.claude/hooks/majordomus-{capture,
  session-start,session-end,session-compact}`; `.claude/settings.json` wires them to
  `UserPromptSubmit`, `SessionStart`, `SessionEnd` and `PreCompact`, replacing the retired prompt
  adapter. `majordomus capture status` reports `verified` for both prompt and session capture.
- **MCP** — `.mcp.json` registers `majordomus-mcp` (read-only over the layer) beside `prismatic`.
- **Skills** — `/handover` drives `majordomus handover`; `/session` is unchanged.

Namespace boundaries from ADR-0113 stand: `.aiad/` remains the AIAD runtime standard,
`.claude/session-context/` remains the Claude-native notes store, and `AGENTS.md` remains the agent
catalog with a generated region appended.

## Consequences

Positive:

- Roughly a thousand lines of repository-owned shell and their tests are deleted; the protocol is
  maintained, versioned and tested upstream.
- Work gains a finish contract (`start` → `check` → `finish`) and a ledger, and instruction files
  gain drift detection (`doctor`, `watch`, `update` refusing to overwrite hand edits in the region).

Negative:

- A runtime dependency outside the repository: the `majordomus` binary in `~/.local/bin`
  (`curl -fsSL https://majordomus.dev/install.sh | sh`). Hooks and the budget test treat its
  absence as "not installed", never as a failure.
- Handovers move from git-visible `.ai/handovers/` to checkout-local `.ai/local/state/handovers/`;
  a handover that must survive a worktree is copied deliberately. The one committed ADR-0113
  handover (2026-09-01) is moved byte for byte to `docs/development/handovers-archive/` rather
  than deleted, so a fresh clone still carries it.
- Pre-commit gains the cost of `doctor` (measured upstream at 11–16 s on a fresh corpus; larger
  here). It is advisory, so the cost is time, not blocked commits.

## Alternatives considered

- **Coexistence** (`init --extend` beside the ADR-0113 tree). Rejected by the owner: two handover
  writers and two capture hooks under one `.ai/` directory.
- **MCP and CLI only, no layer.** Rejected: leaves the shell port in place and gains no finish
  contract or projections.
- **Blocking `doctor` on pre-commit.** Rejected for now: adds tens of seconds and a new failure
  mode to a commit gate that already runs `mix check.precommit`. Promote once findings are zero.

## Amendment 2026-10-18: the layer is refreshed to 0.29.0 and indexes the repository's knowledge

The layer had been re-vendored at 0.16.0 and partly refreshed at 0.22; the installed tool was
0.29.0, and `doctor` reported eight failures, most of them drift against the newer tool rather
than defects here. The refresh:

- re-vendors the rule baseline at 0.29.0 (`majordomus rules vendor update`), which adds
  `majordomus.knowledge-graph` and `majordomus.task-on-the-mesh`;
- adds the policy keys 0.29.0 requires or introduces (`session.retention_max_files`,
  `session.archive`, `session.edits_require_claim: false`, with the reason beside it);
- takes the skeleton's section documents, the profiles' `knowledge` keys and the stack blocks
  of `scope.yaml`, and brings `CLAUDE.md` and every application's README into scope;
- declares four `document` source classes over `docs/adrs/`, `docs/architecture/`,
  `docs/development/` and `apps/*/README.md`, so `majordomus knowledge search` reaches the
  ADRs, the Worktree OS and the operating contract;
- adds curated, re-verified notes under `.ai/repo/knowledge/curated/` (gates, worktrees,
  Czech registries, dev boot), the peer-overlap rule and workflow, and a large-task workflow
  that composes the milestone protocol (ADR-0112), the Worktree OS and the Majordomus records.

What remains is one advisory `doctor` failure: the `bootstrap` check reads the hand-written
agent catalog around the generated region of `AGENTS.md` as a rule corpus. That, and the other
tool defects met on the way, are reported to the Majordomus repository rather than worked
around here; the rule is that a defect of the tool is fixed in the tool.

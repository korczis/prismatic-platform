# ADR-0113: Vendor-neutral session continuity protocol (.ai/)

**Status:** Superseded
**Date:** 2026-09-01
**Authors:** Tomas Korcak + Claude
**Reviewers:** —
**Supersedes:** None
**Superseded by:** [ADR-0114](ADR-0114-majordomus-supervisory-control-layer.md) (2026-09-13)

## Context

Prismatic's existing session-continuity surface, `.claude/session-context/`, is Claude-native:
its store is driven by the `/session` skill and its conventions are written for one client. Its
naming rule is enforced by `.githooks/pre-commit.d/75-session-context-timestamp-enforcement`,
dispatched by `.githooks/pre-commit` (Layer 7) behind an `[ -x ]` guard — enforcement that was
itself unwired until 2026-08-21 (commit 87c775263f) and had to be verified against the
dispatcher, not the docs, for this ADR. Nothing in the repository lets a non-Claude agent, a different Claude
session in another worktree, or a human at a shell recover working state through a mechanism
validated against Git rather than against a transcript's claims.

hzs_radar — the small lab repository that earlier adopted several Prismatic patterns
(check-alias family, instruction budget; see `docs/dx/baseline.md` there) — built exactly this:
a vendor-neutral `.ai/` protocol with an authority order (Git first, handovers only after
validation against Git), append-only prompt provenance, an explicit handover contract, and a
resolver that refuses to promote a handover from another worktree or branch into current
context. This ADR records the return transfer of that protocol; the wiring-verified transfer
matrix for the whole exchange is `docs/development/hzs-radar-transfer.md`.

## Decision

Adopt the `.ai/` protocol as a pure-shell port:

- **`.ai/` tree** — `context/` (local, mutable, worktree-scoped), `handovers/` (git-visible
  checkpoints), `history/prompts/` (local, gitignored raw prompt provenance). Record schema and
  authority order are documented in `.ai/README.md`.
- **Shell tooling** — `scripts/ai-context`, `scripts/handover`, `scripts/prompt-log`; POSIX
  `sh`, git + filesystem only, no Mix boot on any path. The umbrella's multi-second boot
  disqualifies an Elixir implementation from the per-prompt path.
- **Prompt hook** — `scripts/hooks/log-user-prompt.sh`, registered as a `UserPromptSubmit` hook
  in `.claude/settings.json`; a thin fail-open adapter over the shared logger.
- **Skills** — `/handover` (vendor-neutral git-validated checkpoint) alongside the existing
  `/session` (Claude-native notes), with disjoint descriptions cross-referencing each other;
  `/backup` restricted to tagging and pushing already-committed work.

Four namespace boundaries are fixed: `.ai/` is session continuity and prompt provenance ONLY;
`.aiad/` remains the AI-Assisted Development runtime standard (policies, baselines, ratchets)
with its own lifecycle; `.claude/session-context/` remains the Claude-native notes store that
`.ai/` complements and does not replace; root `AGENTS.md` remains an agent catalog — the
operating contract is `CLAUDE.md`, and `.ai/README.md` points there.

Git visibility follows the source protocol: handovers are committed only after human review
(the repository's no-auto-commit rule applies — only `/commit` commits); raw prompt history is
local-only and gitignored, since it is unredacted user input.

## Consequences

Positive:

- Session recovery becomes evidence-first and client-independent: any agent or human recovers
  the same state from the same files, validated against Git, instead of trusting whatever a
  transcript or a stale note claims.
- Prompt provenance exists at all — today a prompt that shaped a change is unrecoverable once
  the Claude session ends.
- The instruction-budget check adopted with this transfer now blocks oversized always-loaded
  instruction files through `check.common`, the alias the pre-commit hook actually runs.

Negative:

- One more continuity surface next to `.claude/session-context/`. Mitigated by the namespace
  boundaries above and by two-way cross-references in `/session`, `/handover`, and
  `.ai/README.md`; the two stores have disjoint jobs (Claude-native narrative notes vs
  vendor-neutral git-validated checkpoints).
- Every prompt now pays the hook's cost. The adapter is shell + jq with no VM boot; expected in
  the low tens of milliseconds, but unmeasured here — see the risks section of the transfer
  record.
- The budget check can block commits that previously passed; that is its purpose, but it is a
  new failure mode contributors will hit.

## Alternatives considered

- **Extend the `/session` skill only.** Rejected: it is Claude-only, its records are prose
  summaries with no schema, and nothing validates them against Git — a stale note reads exactly
  like a fresh one.
- **Port the Elixir implementation from hzs_radar.** Rejected: the umbrella boots in seconds,
  and hzs_radar had already observed 0.6–1.3 s per prompt from booting a far smaller Mix
  project; a per-prompt hook cannot carry that cost, and the protocol needs nothing beyond git
  and the filesystem.
- **Put it under `.aiad/`.** Rejected: `.aiad/` is the AIAD runtime standard — policies,
  baselines, and ratchets consumed by enforcement tooling with its own versioned lifecycle.
  Session continuity has a different authority model (Git outranks every record) and a
  different audience (any client, including humans); nesting it there would conflate two
  subsystems the repository deliberately keeps apart.

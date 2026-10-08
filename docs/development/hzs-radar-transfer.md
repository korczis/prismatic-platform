# hzs_radar transfer record — session-continuity protocol return transfer

Recorded 2026-09-01. Direction: `~/dev/hzs_radar` -> `prismatic-platform`.

> **Superseded 2026-09-13.** The shell port recorded here was retired in favour of Majordomus;
> see `docs/adrs/ADR-0114-majordomus-supervisory-control-layer.md`. Kept as the historical record.

hzs_radar was the small lab where several Prismatic patterns were adopted and
adapted (check-alias family, instruction budget, worktree seeding — see
`docs/dx/baseline.md` in hzs_radar for that transfer record). This document
records the return transfer: the patterns hzs_radar built or refined that are
worth bringing back. Every decision below was made against verified wiring in
both repositories — dispatcher call graphs, hook registration, alias
contents — not against what either repository's documentation claims.

Evidence labels, same convention as the original record: FACT = read from
source or measured; OBSERVATION = seen once; INFERENCE = derived.

## Transfer matrix

| hzs_radar concept | Problem it solves | Already in prismatic? | Decision | What was done / why |
|---|---|---|---|---|
| `.ai/` protocol (handovers + resolver + context + prompt provenance) | vendor-neutral session continuity validated against Git | not present. Prior art only: the `.gitignore` raw-capture carve-out under `.claude/session-context/**/raw/` already cites hzs_radar's `.ai/` as its inspiration (FACT, `.gitignore`) | **ADOPT/ADAPT** | pure-shell port: `.ai/` tree + `scripts/{handover,prompt-log,ai-context}`; no Mix on any path |
| `UserPromptSubmit` prompt-provenance hook | reconstruct intent later without treating a transcript as truth | absent. `.claude/settings.json` did not exist (FACT); the `.claude-plugin/hooks/hooks.json` trio (PreToolUse/PostToolUse/UserPromptSubmit) is dormant — the plugin is not loaded, so none of it ever ran (FACT) | **ADOPT** | shell+jq adapter `scripts/hooks/log-user-prompt.sh`, fail-open, no Mix boot |
| `/handover` skill | explicit checkpoint authored for another session | `/session save` overlaps in intent | **ADAPT** | descriptions made disjoint, cross-referenced both ways: `/session` = Claude-native notes in `.claude/session-context/`; `/handover` = vendor-neutral git-validated checkpoint in `.ai/handovers/` |
| `/backup` skill (validated checkpoint: commit + push + tag) | durable off-machine checkpoint | partially: `/wip` + `/commit` + the no-auto-commit rule + GITL gate + a 15–25 min commit gate | **ADAPT** | prismatic `/backup` only TAGS AND PUSHES already-committed work — clean tree required, dirty tree routes to `/commit`; `scripts/backup` helper ported whole; it never calls `mix backup` (that alias is `prismatic.archive --upload s3`, an S3 archive upload — FACT, `mix.exs:644`) |
| Instruction-budget failing check | always-loaded instruction files regrow silently | concept present (hub-and-spoke CLAUDE.md) but NO wired check validated size or that pointers resolve (FACT) | **ADOPT** | `scripts/test-instruction-budget.sh` wired into `mix.exs` `check.common` — the one alias the pre-commit hook actually runs |
| Tooling tests for every script + aggregator | scripts rot invisibly without a gate that runs their tests | ~40 `test-*` scripts exist but no aggregator covers this protocol | **ADAPT** | `scripts/test-ai-protocol.sh` aggregator wired into `check.ci` |
| `source-status` "ask provenance before touching code" skill | diagnose an empty/stale source from its own provenance before editing it | prismatic has 157 OSINT adapters and no equivalent report | **DEFER** | pattern documented; implementing `mix prismatic.source_status` is its own mission — recommended follow-up issue |
| `MODEL_ROUTING.md` + `ai.agent_run` execution records | per-agent model routing with execution evidence | n/a — dormant in hzs_radar itself: "temporarily disconnected (2026-08)" (FACT, `MODEL_ROUTING.md:3`), zero execution records on disk (FACT, `.ai/history/claude-executions/` holds only a README) | **REJECT** | prismatic has `.claude/MODEL_SELECTION.md` + cost-discipline rules |
| `AGENTS.md` as vendor-neutral contract | one contract file every client reads | name already taken: prismatic's root `AGENTS.md` is an agent catalog, not a contract | **REJECT** | `.ai/README.md` points at `CLAUDE.md` as the operating contract |
| `launch.json` | one-command dev server | `just serve` exists | **REJECT** | — |
| Evidence labels FACT/OBSERVATION/INFERENCE | claims separable from observations and derivations | used ad hoc, not as a stated convention | **ADOPT** | used throughout this document; recommended for future transfer records |

## Wiring evidence

This section exists because this repository has a documented history of
orphaned gates — hooks and checks that exist on disk, are described as
enforcing, and are dispatched by nothing (most `.githooks/pre-commit.d/`
scripts are not named by the dispatcher; the session-context timestamp check
was one such case until it was wired on 2026-08-21, commit 87c775263f — it
is dispatched today). A transfer record that says "wired" must name the
exact mechanism.

- FACT: `.githooks/pre-commit` Layer 2 runs `mix check.precommit`
  (`.githooks/pre-commit:125`) whenever `mix` is available.
- FACT: the `check.precommit` alias's first step is `check.common`
  (`mix.exs`), and `check.common` carries the new line invoking
  `scripts/test-instruction-budget.sh` alongside the existing
  `validate-*.sh` steps. Chain: pre-commit Layer 2 -> `check.precommit` ->
  `check.common` -> instruction-budget script. A budget failure therefore
  blocks a commit the same way a bare-rescue increase does.
- FACT: the `check.ci` alias also begins with `check.common` and
  additionally runs the `scripts/test-ai-protocol.sh` aggregator, so every
  protocol script's tooling test runs in the CI-equivalent profile.
- FACT: the Claude prompt-provenance adapter is registered in
  `.claude/settings.json` under `UserPromptSubmit` — project settings that
  Claude Code loads by default, unlike the dormant `.claude-plugin` hooks.

## Deviations from the hzs_radar implementation

- **Pure shell instead of Elixir.** hzs_radar's prompt logger booted Mix per
  prompt (0.6–1.3 s, OBSERVATION recorded in its baseline). Prismatic's
  umbrella boot is measured in seconds, which would put multiple seconds of
  latency on every prompt; the protocol needs only git + filesystem, so the
  port is `#!/bin/sh` + `set -eu` throughout, and works in a clone with no
  Elixir toolchain at all.
- **Timestamp precision.** Millisecond precision comes from
  `perl -MTime::HiRes` when perl exists; otherwise seconds are padded with
  `000`. Record ordering within one second then falls back to the random
  filename suffix.
- **No fsync.** The Elixir original could fsync records; POSIX sh has no
  portable fsync. The atomic hard-link publish keeps records
  all-or-nothing, but a crash at the wrong instant can lose the newest
  record's durability guarantee (INFERENCE — not observed).
- **`changed_files` skips pathological paths.** Paths containing double
  quotes, backslashes, or control characters are skipped at write time
  rather than escaped — this is what keeps naive JSON encoding in shell
  safe. Such paths do not exist in this repository today (OBSERVATION).
- **Execution-records tier not ported.** `.ai/history/claude-executions/`
  and its writer stay behind; see the REJECT row above.

## Risks and follow-ups

- **Per-prompt hook latency.** The adapter is shell + `jq` with no VM boot;
  cost per prompt is expected in the ~10 ms range (INFERENCE — not measured
  in this repository; measure before quoting a number anywhere else).
- **Unbounded prompt-history growth.** `history/prompts/` is append-only
  with no retention cap. hzs_radar deferred the same cap at 15 files;
  DEFER here as well and revisit when the directory is measurably large.
- **Plugin double-fire, defused by documentation.** The dormant
  `.claude-plugin/hooks/hooks.json` also declares a `UserPromptSubmit`
  entry (`session-tracker.sh`). IF anyone loads that plugin, every prompt
  would dispatch both its entry and the new provenance hook. The plugin is
  not loaded by default; this record is the defusal — whoever wires the
  plugin must reconcile the two entries first.
- **`source-status` follow-up.** Open a GitLab issue for
  `mix prismatic.source_status` (provenance-first ingest health across the
  OSINT adapters) rather than growing it inside this port.

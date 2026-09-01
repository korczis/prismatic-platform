# Agent session continuity protocol

The `.ai/` tree lets work continue across human and agent sessions. It is
vendor-neutral: Claude Code, Codex, Gemini, another client, or a developer at
a shell all consume the same files and Git evidence.

> This file is on-demand reference, not required reading per task. The
> operating contract for this repository is `CLAUDE.md` — read this doc only
> when that contract doesn't answer the question at hand (e.g. implementing a
> new client adapter, or the exact record schema).

The implementation is pure POSIX shell plus Git — no Elixir, no Mix. Two
reasons: the umbrella takes seconds to boot, which is unacceptable on the
per-prompt path (hzs_radar's Mix-based logger cost 0.6–1.3 s per prompt);
and a protocol that any client or a bare shell can drive must not depend on
one language runtime being installed and compiled.

## Namespace disambiguation

Four similarly named surfaces exist in this repository. They are different
things; do not conflate them.

| Surface | What it is |
| --- | --- |
| `.ai/` | This protocol: session continuity + prompt provenance ONLY. Vendor-neutral, git-validated. |
| `.aiad/` | The AI-Assisted Development runtime standard: policies, baselines, ratchets, agent registry. A different subsystem with a different lifecycle; cross-reference, never merge. |
| `.claude/session-context/` | The existing Claude-native session notes store, driven by the `/session` skill. `.ai/` complements it (vendor-neutral, validated against Git); it does not replace it. |
| `AGENTS.md` | An agent CATALOG (who does what when work is delegated). It is not a vendor contract; the operating contract is `CLAUDE.md`. |

## Authority

Use evidence in this order: (1) current repository files and Git state, (2)
current context after validating it against Git, (3) relevant handovers
after validating them against Git, (4) older handovers, (5) raw prompt
history.

`HANDOVER != SOURCE OF TRUTH`. A handover can be stale, incomplete, from a
different worktree, or written before later commits. If it claims a HEAD
the current worktree has moved past, report the divergence and reason from
current repository state.

## Locations

- `context/` — small, mutable, worktree-local notes. Not a transcript.
- `handovers/` — checkpoints intentionally prepared for another session.
- `history/prompts/` — append-only raw prompt history from
  `scripts/prompt-log`. Local and gitignored (may contain sensitive input).

hzs_radar's `MODEL_ROUTING.md`, `mix ai.agent_run`, and the
`.ai/history/claude-executions/` tier were NOT ported — they were dormant in
the source repository and Prismatic has its own model-selection rules.

Run `./scripts/ai-context` from anywhere inside a Git worktree to inspect
current Git identity and discover relevant artifacts.

## Prompt provenance

Records what a human submitted, when, and from which Git worktree/HEAD, so a
later session can reconstruct intent without treating a transcript as
repository truth. Written as Markdown with `schema_version: 1` front matter
and an unchanged raw body, mode `0600`, local, gitignored, not redacted
(review before intentional sharing). Front-matter values are a restricted
JSON subset, not general JSON: the shell writers reject values containing
double quotes, backslashes, or control characters at write time, which is
what keeps the hand-rolled encoder/decoder sound.

```sh
printf '%s' "$prompt" | ./scripts/prompt-log --client manual
```

Claude Code's project `UserPromptSubmit` hook is a thin adapter:
`scripts/hooks/log-user-prompt.sh`, registered in `.claude/settings.json`,
decodes the hook JSON with `jq` and calls this same logger with
`client: claude-code`, suppressing stdout and failing open on stderr. It is
not the core protocol — a future Codex/Gemini adapter calls the same logger
and produces the same record shape.

## Handover contract

A handover is a small authored checkpoint for continuing bounded work — not
a transcript, task database, Git replacement, or source of truth.

```sh
./scripts/handover write --client CLIENT --task-id OPTIONAL < handover-body.md
```

Requires non-empty `Objective` and `Current State`. The writer adds
`schema_version: 1`, UTC creation time, repository identity, worktree,
branch (or `null`), HEAD, clean/dirty state, changed paths, and optional
client/session/task identifiers — no network calls, no LLM involved.

A handover body may contain: objective, current state, completed work and
files changed, key decisions, verification actually performed and known
failures, unresolved risks, next recommended action.

Filenames follow `YYYYMMDDTHHMMSSmmmZ--branch-key--short-head--random.md`
(`branch-key` sanitizes non `A-Za-z0-9._-` characters to `-`; `random` is 16
lowercase hex characters). The filename is a discovery hint, not proof of
relevance — validate metadata and Git state before trusting content.

## Resolver

```sh
./scripts/ai-context
./scripts/handover resolve
```

`resolve` validates handover front matter, limits candidates to the current
local repository identity, and picks the newest valid candidate in order:
(1) same worktree and branch, (2) same non-detached branch in the same
repository. An optional `--task-id` narrows further. A different branch is
never a repository-wide fallback; detached HEAD only accepts its own
worktree — so a globally newer handover from another task/worktree cannot
silently become current context.

It reports the selected path, match class (`exact` / `advanced` / `diverged`
/ `different_context`), the authored body, and a Git divergence comparison.
No match prints `No relevant handover found.` and exits successfully;
malformed records are skipped with a warning. `resolve --path` emits only
the path, for adapters. Recovery is read-only — it never writes
`.ai/context/current.md`.

## Worktrees

Each worktree has its own filesystem, so ignored `.ai/context/current.md` is
naturally isolated per worktree. Don't place mutable context in a shared
location outside the worktree, and don't assume a repository has only one
active branch or agent — in this repository many peer worktrees run
concurrently. A handover intended to survive worktree removal must be
deliberately retained (review + commit, or a human-controlled copy).
Metadata carries the shared Git common-directory identity and originating
worktree so copied/committed candidates stay filterable.

## Git and privacy policy

- Protocol docs and helper scripts are version-controlled.
- `context/*.md` is local/ignored (mutable, worktree-specific).
- Handovers are visible to Git so a deliberately written, sanitized
  checkpoint can be reviewed and committed — never staged automatically.
  This repository's no-auto-commit rule applies: only `/commit` commits.
- Raw prompt history is local/ignored by default (may contain credentials,
  private URLs, logs, or personal information).

No reviewed/shared artifact should contain credentials or secrets. Capture
adapters call the shared vendor-neutral logger; they must not create
provider-specific persistence.

## Session lifecycle

```text
session start
  -> repository instructions and Git inspection
  -> ./scripts/ai-context
  -> ./scripts/handover resolve
  -> validate recovered evidence against Git
  -> report recovered state or normal absence
  -> plan and work
  -> verification and diff review
  -> meaningful continuation checkpoint?
       no  -> finish
       yes -> offer a handover (declined -> finish; accepted -> shared writer)
  -> next session repeats recovery
```

Recovery is behavioral, not automatic infrastructure: the agent runs the
resolver before planning; no startup hook injects every handover into
context. A handover is authored only after explicit user request or
acceptance at a meaningful checkpoint — never for trivial questions,
read-only inspection, or every plan/commit/response/session end.

## Client adapters

Protocol compatibility means a client follows `CLAUDE.md` and invokes the
shared commands — it does not imply identical native automation.

| Client | Prompt provenance | Recovery | Explicit handover |
| --- | --- | --- | --- |
| Claude Code | `scripts/hooks/log-user-prompt.sh` via `UserPromptSubmit` in `.claude/settings.json` | instruction-driven shared resolver | project `/handover` skill |
| Other agents (Codex, Gemini, ...) | shared CLI (`scripts/prompt-log`) | shared resolver | shared writer |
| Human shell | manual shared logger | shared resolver | shared writer |

Claude's project skill and hook are convenience adapters only — deleting
`.claude/` removes Claude-native prompt capture and `/handover`, but `.ai/`
and all shared commands keep working for every client. `/session`
(Claude-native notes under `.claude/session-context/`) remains a separate,
complementary store.

## Intentionally absent

No automatic handover on commit, model response, client exit, crash, or
completed plan; no Stop hook writes state. No transcript summarizer,
semantic completion classifier, automatic commit/push, generic agent
orchestrator, vector memory, or database-backed session store. No Mix task
mirrors of these commands — the shell scripts are the implementation, not a
porcelain over one.

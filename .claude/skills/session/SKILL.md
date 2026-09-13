---
name: session
description: Session-context lifecycle hub — load the latest session at start-of-work, save a checkpoint at end-of-work, review history across a date range, or compress/archive old session files. Use when the user wants to catch up on prior sessions, checkpoint current progress, or clean up .claude/session-context/.
argument-hint: [debrief|save|rebrief|compress] [date | range | file]
---

# /session — Session-Context Lifecycle Hub

Single entry point for everything under `.claude/session-context/`. Delegates to a real mix task
where one exists; does the rest by reading/writing markdown directly. Adds no new enforcement layer.

## Subcommand Routing

| Input | Action |
|-------|--------|
| `/session` or `/session debrief` | **DEBRIEF** — load the latest session |
| `/session debrief 2026-08-10` | **DEBRIEF** — load a specific date |
| `/session save "<mission-slug>"` | **SAVE** — write a new checkpoint file |
| `/session rebrief [range]` | **REBRIEF** — aggregate sessions over a range (default: last 7 days) |
| `/session compress [--days N \| --file PATH \| --dry-run]` | **COMPRESS** — delegate to `mix session_context.compress` |

## Naming convention (fact, not aspiration)

Every file in `.claude/session-context/` follows `YYYY-MM-DD-<mission-slug>.md`. This is a real,
followed convention — the directory holds 290+ files in this exact shape. **What is not true**: no
active pre-commit hook enforces it today. `.githooks/pre-commit.d/75-session-context-timestamp-enforcement`
exists on disk and *would* validate the pattern, but `.githooks/pre-commit` only dispatches four
scripts by literal name (`03-ai-review-gate`, `44-cze-language-check`, `47-burl-base-url-hygiene`,
`48-cdup-component-duplication`) — `75-*` is not one of them, so it never runs. Treat the naming
rule as a strong convention to follow, not a gate that will catch you if you skip it.

When writing a new file, still use the full pattern — every consumer (debrief, rebrief, the archive
tooling below) relies on it to sort and filter by date.

## DEBRIEF (start of work)

1. `ls -t .claude/session-context/[0-9]*.md | head -1` (or match a given date/slug).
2. Read the file.
3. Summarize in ~150–250 words: what the previous session did, what it left unfinished, any
   explicit next steps it recorded.
4. Optionally sanity-check current platform state with real commands — do not fabricate numbers:
   ```bash
   mix compile --warnings-as-errors --force 2>&1 | tail -5
   git status -s
   git log --oneline -5
   ```
5. Report the summary plus current git branch/status. Do not invent a "quality score" formula —
   if the user wants one, run `mix health.score` and quote its actual output.

## SAVE (checkpoint / end of work)

1. Build the filename: `.claude/session-context/$(date +%Y-%m-%d)-<mission-slug>.md`.
2. Write what actually happened: objective, files touched (`git diff --stat`), decisions made,
   verification run, open items. Do not pad with invented metrics.
3. Do not create a `LATEST_SESSION.md` symlink unless one already exists as a project convention —
   check first with `ls .claude/session-context/LATEST_SESSION.md`.

## REBRIEF (retrospective over a range)

1. Parse the range argument: `7d`/`30d` (relative), `YYYY-MM-DD..YYYY-MM-DD` (absolute), or default
   to the last 7 days.
2. List matching files by filename date, not mtime:
   ```bash
   ls .claude/session-context/*.md | grep -E '^\.claude/session-context/(2026-0[78]-[0-9]{2})'
   ```
3. Read each file, extract mission + outcome + next steps.
4. Present a chronological digest (one entry per session) plus a short synthesis of recurring
   themes or open threads. Keep aggregate claims tied to what the files actually say — do not
   compute trend scores that no code backs.

## COMPRESS / ARCHIVE

Two distinct, real mechanisms exist. Do not conflate them.

**`mix session_context.compress`** — a real mix task (`apps/prismatic/lib/mix/tasks/session_context/compress.ex`).
Compresses individual files older than a threshold into `.claude/session-context-archive/`, leaving
a summary behind with restoration instructions.
```bash
mix session_context.compress --dry-run           # preview
mix session_context.compress --days 14            # compress sessions older than 14 days
mix session_context.compress --file <path>         # compress one file
mix session_context.compress --restore <path>      # restore a compressed file
mix session_context.compress --validate            # check archive integrity
```
This is manual — nothing schedules or triggers it automatically.

**`.claude/archives/{YYYY}/session-context/`** — a separate, coarser convention: whole files
`git mv`'d wholesale out of the active directory once they're old (509 files sit there from 2025).
There is no automation for this either — the current `.claude/session-context/` directory has
files from 2026-02-28 still present, well past any 90-day claim, which is direct evidence no
scheduled job runs this. Do it as a manual `git mv` batch when asked, not as a background promise.

## Vendor-neutral handovers

`/handover` writes git-validated checkpoints through `majordomus handover` into
`.ai/local/state/handovers/` for cross-client continuation (ADR-0114); `/session` remains the
Claude-native session-context store. On session start, `majordomus context` and
`majordomus handover --resolve` complement the DEBRIEF above — they surface the scoped briefing
and the latest relevant handover, not a replacement for these notes.

## Rules

- This skill is a ROUTER over real files and one real mix task — it does not reimplement
  compression, pattern detection, "knowledge graph integration", or GitLab tracking. Those do not
  exist as working systems; do not invent output that implies they do.
- Never report a metric (retention %, quality score, velocity) that isn't the direct output of a
  command you actually ran.
- Keep debrief output under ~300 words; rebrief under ~500. Users want a digest, not a wall of text.

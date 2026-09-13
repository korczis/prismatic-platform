---
name: handover
description: "Create an explicit vendor-neutral session checkpoint through Majordomus (majordomus handover → .ai/local/state/handovers/). Use for cross-client/cross-session continuation state; use /session for Claude-native session-context notes."
argument-hint: "[--close] [--derive]"
---

# /handover — Create a session handover

Follow `CLAUDE.md` and `docs/adrs/ADR-0114-majordomus-supervisory-control-layer.md`. Invocation of
this skill is explicit user consent to create a handover; do not ask for confirmation again.

1. Inspect the current worktree, branch, HEAD, status, relevant diff, and recent
   commits. Git and repository files remain authoritative.
2. Compose a concise Markdown body. The policy (`.ai/repo/policy.yaml`,
   `handover.required_sections`) requires non-empty level-one headings
   `# Objective`, `# Current State` and `# Next Action`; add `# Completed`,
   `# Decisions`, `# Verification` and `# Risks` when they carry content.
3. Include only verification actually executed in this session. Mark checks
   `not run` when they were not run. Do not run expensive checks merely to
   create the handover unless the user requested them.
4. Do not copy raw prompt history, full transcripts, full diffs, credentials,
   private URLs, or other secrets into the body. Do not invent branch, HEAD,
   worktree, or dirty-state metadata — the writer captures those.
5. Pass the body on standard input from inside the worktree, with a
   single-quoted heredoc so no temporary file or shell expansion is involved:

   ```sh
   majordomus handover <<'HANDOVER_EOF'
   # Objective

   ...

   # Current State

   ...

   # Next Action

   ...
   HANDOVER_EOF
   ```

   Without an active Majordomus task add `--no-task`. `--derive` composes the
   body deterministically from the task record, ledger and git instead of
   stdin; `--close` also marks the active task handed over.
6. Report the path the writer prints. Handovers live under the ignored
   `.ai/local/` half and never travel through git.

If the writer fails (exit 10/12/15), report its diagnostic and leave repository
work untouched. Never write into `.ai/local/state/handovers/` by hand.

Recovery in a later session: `majordomus handover --resolve` (same worktree and
branch only, never repository-wide) and `majordomus context`.

## Relationship to /session

`/handover` complements `.claude/session-context/` — it does not replace it. A
handover survives a client switch (Claude Code, another agent client, or a human
at a shell all use the same `majordomus` CLI); `/session` remains the
Claude-native store for richer narrative notes. `.ai/` is the Majordomus layer;
it is unrelated to `.aiad/`, the repository's AI-Assisted Development runtime
standard (policies, baselines, ratchets).

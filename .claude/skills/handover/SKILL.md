---
name: handover
description: "Create an explicit vendor-neutral session checkpoint in .ai/handovers/ through the shared git-validated writer (./scripts/handover). Use for cross-client/cross-session continuation state; use /session for Claude-native session-context notes."
argument-hint: "[--task-id ID]"
---

# /handover — Create a session handover

Follow `CLAUDE.md` and `.ai/README.md`. Invocation of this skill is explicit
user consent to create a handover; do not ask for confirmation again.

1. Inspect the current worktree, branch, HEAD, status, relevant diff, and recent
   commits. Git and repository files remain authoritative.
2. Compose a concise Markdown body with these sections:
   `Objective`, `Current State`, `Completed`, `Decisions`, `Files Changed`,
   `Verification`, `Known Failures / Risks`, `Open Work`, and
   `Recommended Next Action`.
3. Include only verification actually executed in this session. Mark focused
   or full checks as `not run` when they were not run. Do not run expensive
   checks merely to create the handover unless the user requested them.
4. Do not copy raw prompt history, full transcripts, full diffs, credentials,
   private URLs, or other secrets into the body. Do not manually invent branch,
   HEAD, worktree, or dirty-state metadata — the shared writer captures those
   deterministically.
5. Pass the authored body directly on standard input to the shared writer from
   the repository root. Prefer a single-quoted heredoc so no temporary file or
   shell expansion is involved:

   ```sh
   ./scripts/handover write --client claude-code <<'HANDOVER_EOF'
   # Objective

   ...concise authored body...
   HANDOVER_EOF
   ```

   Add `--task-id` or `--session-id` only when a real identifier is known. If a
   client limitation genuinely requires a temporary file, create it outside
   the Git worktree with `mktemp` and remove it immediately after the writer
   returns. A draft inside the repository would falsely pollute captured Git
   state.
6. Read the resulting record path, confirm that the shared writer supplied the
   deterministic Git metadata, and report the path to the user. Do not stage,
   commit, or push the handover unless separately requested.

If the shared writer fails, report its diagnostic and leave repository work
untouched. Never fall back to writing directly into `.ai/handovers/`.

## Relationship to /session

`/handover` complements `.claude/session-context/` — it does not replace it. A
handover record survives a client switch (Claude Code, another agent client, or
a human at a shell all read the same files), and the shared writer validates
its Git metadata at write time; `/session` remains the Claude-native store for
richer narrative session notes. Specialist agents catalogued in `AGENTS.md`
may still write session-context notes as before — the two stores coexist.
`.ai/` covers session continuity and prompt provenance only; it is unrelated
to `.aiad/`, the repository's AI-Assisted Development runtime standard
(policies, baselines, ratchets).

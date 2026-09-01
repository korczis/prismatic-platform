# Current context

Optional worktree-local active notes belong in `current.md`. That file is
gitignored. Keep it small: objective, current evidence, decisions, verified
state, blockers, and next action. Revalidate every claim against Git before
continuing (`./scripts/ai-context` prints the ground truth).

Because every Git worktree has its own filesystem, the same relative filename
does not make contexts globally shared or mutually writable.

Scope note: `.ai/` carries the vendor-neutral session-continuity protocol
only. It complements the Claude-native notes in `.claude/session-context/`
(it does not replace them) and is unrelated to `.aiad/`, the repository's
AI-Assisted Development runtime standard (policies, baselines, ratchets).

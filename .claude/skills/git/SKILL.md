---
name: git
description: "Unified git workflow hub - status, commit, push, deploy, hooks. Use when user types /git with any subcommand (status, commit, push, deploy, hooks, log) or just /git for status overview."
user_invocable: true
---

# /git - Unified Git Workflow Hub

Single entry point for the entire git lifecycle. Delegates to existing infrastructure -- adds no new complexity.

## Subcommand Routing

Parse `$ARGS` to determine subcommand. Default to `status` if no args.

| Input | Action |
|-------|--------|
| `/git` or `/git status` | Run **STATUS** below |
| `/git commit [args]` | Invoke the `/commit` skill with args |
| `/git push` | Run **PUSH** below |
| `/git deploy [target]` | Invoke the `/deploy` skill with target |
| `/git hooks` | Run **HOOKS** below |
| `/git log [n]` | Run **LOG** below |

---

## STATUS (default)

Run these in parallel, then present a unified dashboard:

```bash
git status -s                              # Working tree
git diff --cached --stat                   # Staged changes
git log --oneline -5                       # Recent commits
git rev-list --count @{u}..HEAD 2>/dev/null # Commits ahead of remote
git rev-list --count HEAD..@{u} 2>/dev/null # Commits behind remote
git branch --show-current                  # Current branch
```

Output format:
```
GIT STATUS
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Branch:     main (3 ahead, 0 behind)
Staged:     2 files (apps/prismatic/lib/...)
Modified:   5 files
Untracked:  12 files

Recent commits:
  abc1234 refactor(sidebar): harden LiveViews
  def5678 feat(nclb): extend PlatformTruth
  ghi9012 chore(docs): sync reports

Hooks:  ZERO/SEAL grep + mix check.precommit
        .githooks/pre-commit installed (CI: 17 pillars)
```

---

## PUSH

Run pre-push validation, then push:

```bash
# 1. Check compilation
mix compile 2>&1 | grep -c "error:"

# 2. Show what will be pushed
git log --oneline @{u}..HEAD

# 3. Push
git push origin $(git branch --show-current)
```

If compilation has errors, STOP and report. Do not push broken code.

---

## HOOKS

Show installed hooks and what they enforce:

```bash
git config core.hooksPath    # Which hooks dir
ls -1 .githooks/pre-commit*  # Pre-commit hooks
ls -1 .githooks/pre-push*    # Pre-push hooks
ls -1 .githooks/commit-msg*  # Commit-msg hooks
```

Output format:
```
GIT HOOKS (.githooks/)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Hooks path: .githooks

PRE-COMMIT (Tier 1 BLOCKING):
  ZERO   - No bare rescue, no String.to_atom, no unsafe binary_to_term
  SEAL   - No SQL injection, no hardcoded secrets, no Code.eval
  HYGIENE - No OS metadata (.DS_Store, Thumbs.db)
  NMND   - No TODO/FIXME/HACK in lib/ code
  DEPS   - Version constraints, no unstable git deps
  RDME   - README.md in every umbrella app

PRE-COMMIT (Tier 2 ADVISORY):
  PERF   - N+1 queries, unbounded Repo.all, length==0
  TACH   - Test file coverage for changed modules
  DOCS   - @moduledoc, @doc, @spec completeness
  FLLM   - Flowbite design system compliance

COMMIT-MSG:
  - Conventional format: type(scope): subject
  - First line under 72 chars
  - GitLab issue reference required (Refs: #NNN)
  - fix() commits must include test files

PRE-PUSH:
  - Compilation (--warnings-as-errors)
  - Quality gates (fast mode)
  - AI review (per-commit)
```

---

## LOG

Show recent commits with issue links:

```bash
git log --oneline -${N:-10} --format="%h %s"
```

Default: last 10 commits. Pass a number to override: `/git log 20`

---

## Rules

- This skill is a ROUTER. It delegates to existing skills and tools.
- Do NOT add new enforcement layers. The hooks handle that.
- Do NOT duplicate logic from /commit or /deploy skills.
- When routing to /commit or /deploy, use the Skill tool to invoke them.
- Keep output concise. Users want a dashboard, not a wall of text.

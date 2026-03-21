---
name: commit
description: Coordinates atomic, granular git commits with comprehensive commit messages following project best practices. Creates file-by-file or smallest-bulk commits with detailed bodies explaining changes, context, and impact.
---

# /commit - Git Commit Coordinator

Execute atomic commits with conventional messages, pre-commit hook compliance, and optional push/deploy.

## Core Workflow

When `/commit` is invoked, execute these steps IN ORDER:

### Step 1: Gather State

Run these commands in parallel:
```bash
git status -s                          # Unstaged + staged files
git diff --stat                        # Summary of changes
git diff --cached --stat               # Already staged changes
git log --oneline -5                   # Recent commit style
```

### Step 2: Analyze Changes

Group modified files by logical concern:
- **By app**: Changes in the same `apps/` subdirectory belong together
- **By type**: Separate lib/ changes from test/ changes from config/ changes
- **By purpose**: Feature code vs documentation vs infrastructure

If user provided args like `+ git push` or `+ /deploy`, note these for post-commit actions.

### Step 3: Stage Files

Stage files by group. Prefer explicit file names over `git add .`:
```bash
git add path/to/file1.ex path/to/file2.ex
```

### Step 4: Compose Commit Message

Format: conventional commit with HEREDOC for proper formatting:
```bash
git commit -m "$(cat <<'EOF'
type(scope): short summary (under 72 chars)

What changed and why. Be specific about the motivation.
List key changes as bullet points if multiple files.

Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
EOF
)"
```

**Types**: feat, fix, refactor, docs, test, chore, perf, style
**Scopes**: Derive from the app name or domain (osint, web, agents, doctrine, etc.)

### Step 5: Handle Hook Failures

If pre-commit hooks fail:
1. Read the error output carefully
2. Fix the issue (add compliance markers, fix violations, etc.)
3. Re-stage the fixed files
4. Create a NEW commit (never --amend after hook failure)

### Step 6: Post-Commit Actions

If user requested additional actions:
- `+ git push`: Run `git push origin <branch>`
- `+ /deploy`: Execute the deploy skill after push
- `+ validate`: Run `just validate-all-doctrines`

## Rules

- NEVER use `--no-verify` - fix hook violations instead
- NEVER amend after hook failure - create NEW commit
- Use HEREDOC for commit messages (proper formatting)
- Co-author footer is MANDATORY
- Stage specific files, not `git add .`
- If `fix()` type, the commit-msg hook requires test files to be staged too

## Key Files

- `.githooks/pre-commit` - Main pre-commit orchestrator
- `.githooks/pre-commit.d/` - 17 doctrine enforcement hooks
- `justfile` - Validation commands (`just validate-*`)

## Related Skills

- `deploy` - Post-commit deployment
- `git-workflow` - Branch and merge conventions

# /commit [args]

Execute the commit skill. Analyze changes, compose conventional commit message, stage, commit.

## Argument Parsing

Parse args for chained actions:
- `+ git push` or `+ push` -> push after commit
- `+ /deploy` or `+ deploy` -> deploy after commit+push
- `+ validate` -> run `just validate-all-doctrines` after commit
- `--granular` -> commit each file separately
- `--dry-run` -> show plan without committing
- Any quoted text -> use as commit description hint

## Execution

Follow the workflow defined in the commit SKILL.md:
1. `git status -s` + `git diff --stat` + `git log --oneline -5` (parallel)
2. Group changes by app/type/purpose
3. Stage specific files (never `git add .`)
4. Compose message: `type(scope): summary` with HEREDOC
5. Handle hook failures (fix + new commit, never --amend)
6. Execute chained actions (push, deploy, validate)

## Commit Message Rules

- Format: `type(scope): description` (conventional commits)
- Body: explain WHY, not just what
- Footer: `Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>`
- Use HEREDOC for multi-line messages
- If `fix()` type: stage test files too (commit-msg hook requires it)

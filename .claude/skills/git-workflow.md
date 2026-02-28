# Git Workflow Skill

Platform-specific git workflow patterns for the Prismatic Platform.

## Commit Message Format

Always use Conventional Commits:

```
type(scope): subject (under 50 chars)

Detailed body explaining what, why, and how.
Include impact and testing notes.

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
```

Types: feat, fix, docs, style, refactor, perf, test, chore, ci

## Pre-Commit Hooks

The platform has extensive pre-commit hooks in `.githooks/pre-commit`. Never bypass:

- `git commit --no-verify` is FORBIDDEN
- `git push --no-verify` is FORBIDDEN

If hooks fail, fix the issue and create a NEW commit (never amend to fix hook failures).

## Atomic Commits

- One logical change per commit
- Never batch unrelated changes
- Commit frequently during work sessions
- Push to remote immediately after commit

## Codebase Exploration

Always use git trees for speed (~100x faster than find):

```bash
./scripts/git-trees.sh stats         # Repository statistics
./scripts/git-trees.sh list [path]   # List files
./scripts/git-trees.sh find <regex>  # Find by pattern
./scripts/git-trees.sh apps          # List applications
./scripts/git-trees.sh elixir        # Elixir files only
./scripts/git-trees.sh recent [N]    # Recently modified
```

Or via mix task (requires compilation):
```bash
mix git_trees              # Repository statistics
mix git_trees find <regex> # Find by pattern
mix git_trees apps         # List applications with file counts
```

## Branch Strategy

- Feature branches: `feature/<description>`
- Bug fixes: `fix/<description>`
- Keep branches short-lived
- Rebase onto main before merging

## Nuclear Cache Fix

When encountering persistent compilation or dialyzer issues:

```bash
rm -rf _build/dev/lib/prismatic_claude/ebin && rm -rf priv/plts/dialyzer.plt
```

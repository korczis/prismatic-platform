---
name: commit
description: Atomic git commits with conventional messages, GitLab issue linking, and hook compliance.
argument-hint: [+ git push | + /deploy]
allowed-tools: Bash, Read, Grep
version: 2.0.0
category: development
requires-user-input: false
interactive: false
---

<command-name>commit</command-name>

# /commit — Git Commit Coordinator

Execute atomic commits with conventional messages, pre-commit hook compliance, and optional push/deploy.

## Core Workflow

### Step 1: Gather State

Run in parallel:
```bash
git status -s                          # Unstaged + staged files
git diff --stat                        # Summary of changes
git diff --cached --stat               # Already staged changes
git log --oneline -5                   # Recent commit style
git branch --show-current              # Current branch name
```

### Step 2: Analyze Changes

Group modified files by logical concern:
- **By app**: Changes in the same `apps/` subdirectory belong together
- **By type**: Separate lib/ changes from test/ changes
- **By purpose**: Feature code vs documentation vs infrastructure

If user provided args like `+ git push` or `+ /deploy`, note these for post-commit actions.

### Step 3: Stage Files

Stage files by group. Prefer explicit file names over `git add .`:
```bash
git add path/to/file1.ex path/to/file2.ex
```

### Step 4: Compose Commit Message

**Derive the scope** from the primary app changed:

| Path Pattern | Scope |
|---|---|
| `apps/prismatic_web/` | `web` |
| `apps/prismatic/` | `core` |
| `apps/prismatic_agents/` | `agents` |
| `apps/prismatic_osint*/` | `osint` |
| `apps/sparkline/` | `sparkline` |
| `config/`, `justfile`, `.githooks/` | `infra` |
| `.claude/skills/`, `.claude/commands/` | `dx` |
| `docs/`, `*.md` | `docs` |
| Multiple apps | use the most significant one |

**Derive GitLab issue reference** (MANDATORY — GITL v3.0.0 STRICT, hook BLOCKS):
1. Check branch name for issue number (e.g., `feature/1234-thing` -> `#1234`)
2. Check conversation context for mentioned issues
3. If none found, **create one** before committing — the hook v3.0.0 BLOCKS unconditionally (no exemption for `chore`/`refactor`/`docs` etc., no `[skip-gitl]`, no `GITL:EXEMPT`):

   ```bash
   just gitl-create-issue --from-staged          # auto-derive title + rich body from staged diff
   # or:
   just gitl-create-issue "fix(scope): brief title"
   ```

   The script renders a 6-section rich body (Summary / Context / Impact / Technical Details / Acceptance Criteria / References — GITL v1.2.0 mandatory schema), auto-derives scope/type/priority/milestone, prints `#NNN` and copies `Refs: #NNN` to the clipboard. Paste it into the commit message footer.

**Format** using HEREDOC. **MANDATORY**: every `git commit` invocation MUST be prefixed with the `CLAUDE_COMMIT_SKILL=1` sentinel — the `block-git-commit.sh` PreToolUse hook denies any `git commit` without this prefix (only the `/commit` skill is authorized to commit):

```bash
CLAUDE_COMMIT_SKILL=1 git commit -m "$(cat <<'EOF'
type(scope): short summary (under 72 chars)

What changed and why. Be specific.
List key changes as bullet points if multiple.

Refs: #NNN

Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>
EOF
)"
```

The sentinel prefix is the only authorized bypass for the no-auto-commit doctrine. Do NOT add it to git commit calls outside this skill.

**Types**: feat, fix, refactor, docs, test, chore, perf, style

### Step 5: Handle Hook Failures

If pre-commit hooks fail:
1. Read the error output carefully
2. Fix the issue (doctrine violations, formatting, etc.)
3. Re-stage the fixed files
4. Create a NEW commit (never `--amend` after hook failure)

**Hook enforcement rules** (what the hooks check):
- `pre-commit`: `mix check.doctrines --changed` (ZERO/SEAL/PERF/HYGIENE/NMND/DEPS/RDME)
- `commit-msg`: Conventional format, line length <72, `fix()` requires test files staged
- `pre-push`: Compilation + quality gates

### Step 6: Post-Commit Actions

If user requested additional actions:
- `+ git push`: Run `git push origin <branch>`
- `+ /deploy`: Execute the deploy skill after push
- `+ validate`: Run `/validate --strict`

## Step 7: TEAM Doctrine Enforcement (No Bypass)

If any pre-commit/pre-push hook surfaces a violation:
- DO NOT use `SKIP_PERFORMANCE_CHECK=1`, `SKIP_PRECOMMIT_LAYER2=1`, `--no-verify`, `[skip-cze]` etc.
  for legitimate violations
- Documented narrow cases require `[TEAM:NARROW_CASE] <reason>` in commit message body where reason is one of:
  `build-lock`, `concurrent-agent-whitespace`, `infrastructure-flake`, `dev-reloader-noise`
- Fix the root cause of the violation; this includes other contributors' tech debt
- See `.aiad/policies/team-no-bypass-doctrine.policy.md`

## Rules

- NEVER use `--no-verify` — fix hook violations instead
- NEVER amend after hook failure — create NEW commit
- Use HEREDOC for commit messages (proper formatting)
- Co-author footer is MANDATORY
- Stage specific files, not `git add .`
- `fix()` type requires test files staged (hook enforcement)
- `refactor()` for non-bug changes (avoids regression test requirement)

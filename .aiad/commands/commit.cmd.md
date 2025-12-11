# /commit - Intelligent Git Commit Command

**Command**: `/commit`
**Agent**: `commit-coordinator`
**Category**: version_control
**Priority**: high

## Description

Intelligent git commit command with automatic message generation, quality gate enforcement, and conventional commit format compliance.

## Command Specification

```command-spec yaml
command-spec:
  id: "commit"
  name: "/commit"
  version: "1.0.0"
  agent: "commit-coordinator"

  invocation:
    prefix: "/"
    argument_hint: "[MESSAGE or --auto]"
    model: "claude-sonnet-4-20250514"
    tools: [Bash, Read, Grep, Glob]

  parameters:
    - name: "message"
      position: 1
      required: false
      type: "string"
      description: "Commit message or --auto for automatic generation"

  options:
    - name: "--auto"
      type: "boolean"
      default: false
      description: "Auto-generate commit message from changes"

    - name: "--type"
      type: "string"
      values: ["feat", "fix", "docs", "style", "refactor", "perf", "test", "chore", "ci"]
      description: "Commit type for conventional commits"

    - name: "--scope"
      type: "string"
      description: "Commit scope (e.g., storage, web, osint)"

    - name: "--skip-hooks"
      type: "boolean"
      default: false
      description: "Skip pre-commit hooks (NOT recommended)"

  metadata:
    category: "version_control"
    priority: "high"
    source: ".claude/commands/commit.md"
    aiad_version: "1.0.0"
```

## Agent Association

This command invokes the **commit-coordinator** agent, which provides:
- Intelligent commit message generation
- Conventional commits format enforcement
- Quality gate pre-commit validation
- Co-author attribution for AI-assisted commits
- Staged changes analysis

## Parameters

- **$1** (message): Commit message or --auto for automatic generation

## Options

- `--auto`: Auto-generate commit message from changes
- `--type=TYPE`: Commit type (feat, fix, docs, etc.)
- `--scope=SCOPE`: Commit scope
- `--skip-hooks`: Skip pre-commit hooks (NOT recommended)

## Usage Examples

```bash
# Auto-generate commit message
/commit --auto

# Manual message
/commit "feat(storage): add Redis caching layer"

# With type and scope
/commit --type feat --scope storage "add Redis caching layer"

# Quick fix
/commit --type fix "resolve null pointer in auth module"
```

## Commit Message Format

```
type(scope): subject

Body explaining the changes in detail.

[References]

<generated-footer>
Generated with Claude Code

Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>
</generated-footer>
```

## Workflow

```
/commit [message or --auto]
    |
    v
PHASE 1: CHANGE ANALYSIS
    - git status (untracked files)
    - git diff (staged/unstaged changes)
    - git log (recent commit style)
    |
    v
PHASE 2: MESSAGE GENERATION (if --auto)
    - Analyze all staged changes
    - Determine commit type
    - Identify scope from changed files
    - Draft concise message
    |
    v
PHASE 3: QUALITY VALIDATION
    - Run pre-commit hooks
    - Verify quality gates
    - Check for secrets/credentials
    |
    v
PHASE 4: COMMIT EXECUTION
    - Stage relevant files
    - Create commit with message
    - Add AI co-author footer
    - Verify success
```

## Pre-Commit Checks

1. Compilation (mix compile --warnings-as-errors)
2. Tests (mix test)
3. Quality gates (mix quality.gates)
4. Credo (mix credo --strict)
5. Secret scanning (no .env, credentials)

---

**Migration Information**:
- **Source**: .claude/commands/commit.md
- **AIAD Version**: 1.0.0

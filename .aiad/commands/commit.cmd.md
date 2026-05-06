
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/commit`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /commit - Intelligent Git Commit Command

**Command**: `/commit` **Agent**: `commit-coordinator` **Category**: version_control **Priority**:
high

## Description

Intelligent git commit command with automatic message generation, quality gate enforcement,
conventional commit format compliance, and **MANDATORY GitLab issue reference**.

## GitLab Issue Enforcement (MANDATORY)

**COSMIC CLEARANCE ENFORCEMENT**: Every commit MUST reference a valid GitLab issue.

- Issue reference format: `#XXXX` (e.g., `#160`, `#247`, `#350`)
- Issue is validated against GitLab API before commit
- Commit message footer automatically includes issue reference
- Auto-sync with GitLab triggered after successful commit

**NO BYPASS**: Commits without valid issue references are BLOCKED.

## Command Specification

`command-spec yaml command-spec: id: "commit" name: "/commit" version: "2.0.0" agent: "commit-coordinator" classification: "ENFORCED_GITLAB_TRACKING" authority: "COSMIC_CLEARANCE" invocation: prefix: "/" argument_hint: "--issue #XXXX [MESSAGE or --auto]" model: "claude-sonnet-4-20250514" tools: [Bash, Read, Grep, Glob] parameters: - name: "message" position: 1 required: false type: "string" description: "Commit message or --auto for automatic generation" options: - name: "--issue" type: "string" required: true pattern: "^#[0-9]+$" description: "GitLab issue reference (MANDATORY) - format: #XXXX" validation: api: "gitlab" endpoint: "/projects/{project_id}/issues/{iid}" error_on_fail: "Issue #{issue} does not exist in GitLab" - name: "--auto" type: "boolean" default: false description: "Auto-generate commit message from changes" - name: "--type" type: "string" values: ["feat", "fix", "docs", "style", "refactor", "perf", "test", "chore", "ci"] description: "Commit type for conventional commits" - name: "--scope" type: "string" description: "Commit scope (e.g., storage, web, osint)" - name: "--skip-hooks" type: "boolean" default: false description: "Skip pre-commit hooks (NOT recommended)" - name: "--skip-sync" type: "boolean" default: false description: "Skip GitLab sync after commit (NOT recommended)" enforcement: doctrine: "no-mercy-no-doubts" gitlab_tracking: mandatory issue_validation: api_verified auto_sync: enabled_by_default bypass_flags: none metadata: category: "version_control" priority: "high" source: ".claude/commands/commit.md" aiad_version: "2.0.0" gitlab_enforcement_version: "1.0.0"`

## Agent Association

This command invokes the **commit-coordinator** agent, which provides:
- **GitLab issue validation** (MANDATORY - API verified)
- Intelligent commit message generation
- Conventional commits format enforcement
- Quality gate pre-commit validation
- Co-author attribution for AI-assisted commits
- Staged changes analysis
- **Auto-sync with GitLab** after successful commit

## Parameters

- **--issue** (REQUIRED): GitLab issue reference in format `#XXXX`
- **$1** (message): Commit message or --auto for automatic generation

## Options

- `--issue=#XXXX`: GitLab issue reference (MANDATORY - format: #XXXX)
- `--auto`: Auto-generate commit message from changes
- `--type=TYPE`: Commit type (feat, fix, docs, etc.)
- `--scope=SCOPE`: Commit scope
- `--skip-hooks`: Skip pre-commit hooks (NOT recommended)
- `--skip-sync`: Skip GitLab sync after commit (NOT recommended)

## Usage Examples

```bash
# Auto-generate commit message with issue reference
/commit --issue #160 --auto

# Manual message with issue reference
/commit --issue #247 "feat(storage): add Redis caching layer"

# With type and scope
/commit --issue #350 --type feat --scope storage "add Redis caching layer"

# Quick fix
/commit --issue #123 --type fix "resolve null pointer in auth module"

# BLOCKED - No issue reference (will fail)
/commit --auto  # ERROR: --issue is required
```

## Error Handling

### Missing Issue Reference
```
ERROR: GitLab issue reference is REQUIRED
Usage: /commit --issue #XXXX [message or --auto]
Example: /commit --issue #160 --auto
```

### Invalid Issue Format
```
ERROR: Invalid issue format. Expected #XXXX (e.g., #160, #247)
Received: issue-160
```

### Issue Not Found in GitLab
```
ERROR: GitLab issue #999 does not exist
Verify the issue exists at: https://gitlab.com/korczis/prismatic-platform/-/issues/999
```

### GitLab API Unavailable
```
ERROR: Cannot validate issue - GitLab API unavailable
Status: HTTP 500
Retry in 30 seconds or use emergency override:
  /gitlab-enforce override --emergency "reason"
```

## Commit Message Format

```
type(scope): subject

Body explaining the changes in detail.

Closes #XXXX

---
Generated with Claude Code

Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>
```

## Workflow

```
/commit --issue #XXXX [message or --auto]
    |
    v
PHASE 0: GITLAB ISSUE VALIDATION (NEW - MANDATORY)
    - Parse issue reference from --issue parameter
    - Validate format (#XXXX)
    - Query GitLab API to verify issue exists
    - BLOCK if issue not found or API unavailable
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
    - Include issue reference in footer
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
    - Create commit with message + issue reference footer
    - Add AI co-author footer
    - Verify success
    |
    v
PHASE 5: GITLAB SYNC (NEW - AUTOMATIC)
    - Trigger /gitlab-sync to update issue with commit reference
    - Update issue status if applicable
    - Log sync result
```

## GitLab Issue Validation Flow

```
                          +----------------+
                          |  --issue #160  |
                          +-------+--------+
                                  |
                          +-------v--------+
                          |  Parse Issue   |
                          |  Format Check  |
                          +-------+--------+
                                  |
                    +-------------+-------------+
                    |                           |
            +-------v-------+           +-------v-------+
            |  Valid Format |           | Invalid Format|
            |    #XXXX      |           |   BLOCK       |
            +-------+-------+           +---------------+
                    |
            +-------v--------+
            |  GitLab API    |
            |  GET /issues   |
            +-------+--------+
                    |
        +-----------+-----------+
        |                       |
+-------v-------+       +-------v-------+
| Issue Exists  |       | 404 Not Found |
|   PROCEED     |       |    BLOCK      |
+---------------+       +---------------+
```

## Pre-Commit Checks

1. **GitLab Issue Validation** (NEW - PHASE 0)
   - Issue exists in GitLab
   - Issue is not closed (warning only)
   - Issue format is valid (#XXXX)
2. Compilation (mix compile --warnings-as-errors)
3. Tests (mix test)
4. Quality gates (mix quality.gates)
5. Credo (mix credo --strict)
6. Secret scanning (no .env, credentials)

## Post-Commit Actions

1. **GitLab Auto-Sync** (NEW - AUTOMATIC)
   - Update GitLab issue with commit reference
   - Add commit link to issue description
   - Update issue labels if applicable
   - Log sync result

## Configuration

### Required Environment Variables

```bash
# GitLab API Configuration (from CLAUDE.md)
export GITLAB_TOKEN="glpat-xxxxxxxxxxxxxxxxxxxxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"

# Enforcement Settings (auto-enabled)
export GITLAB_ENFORCEMENT_ENABLED="true"
```

### Validation API Endpoint

```bash
# Issue validation endpoint
GET https://gitlab.com/api/v4/projects/{project_id}/issues/{iid}

# Headers
PRIVATE-TOKEN: ${GITLAB_TOKEN}
```

## Related Commands

- `/gitlab-sync` - Manual GitLab synchronization
- `/gitlab-enforce` - GitLab enforcement management
- `/gitlab-api` - GitLab API operations

## Related Agents

- `commit-coordinator` - Primary commit orchestration
- `brutal-gitlab-enforcer` - GitLab enforcement
- `gitlab-api-specialist` - GitLab API integration

## Enforcement Policy

This command operates under **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Commits without issue references are BLOCKED
- **NO DOUBTS**: Issue existence is verified via API before any commit
- **NO BYPASS**: No flags to skip GitLab validation
- **EMERGENCY ONLY**: Use `/gitlab-enforce override` for critical situations (1-hour timeout)

---

**Migration Information**:
- **Source**: .claude/commands/commit.md
- **AIAD Version**: 2.0.0
- **GitLab Enforcement Version**: 1.0.0
- **Authority**: COSMIC CLEARANCE - ARCHER SUPREME
- **Last Updated**: 2026-01-28

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

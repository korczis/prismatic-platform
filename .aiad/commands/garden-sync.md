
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

**MANDATORY FIRST ACTION** (binding for `/garden-sync`):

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


# /garden-sync - Command Specification

**Command**: `/garden-sync` **Agent**: `garden-explorer` **Category**: development **Priority**:
normal

## Description

Synchronize garden submodules to their latest commits from remote repositories. Provides status
overview and handles update operations safely.

## Command Specification

`command-spec yaml command-spec: id: "garden-sync" name: "/garden-sync" version: "1.0.0" agent: "garden-explorer" invocation: prefix: "/" argument_hint: "[REPO-NAME or 'all'] [--status] [--pull]" model: "claude-sonnet-4" tools: [Bash, Read, Grep, Glob] parameters: - name: "repo" position: 1 required: false type: "string" default: "all" description: "Repository name (platform, prismatic, prismatic-legacy) or 'all'" - name: "status" flag: "--status" required: false type: "boolean" description: "Show status without syncing" - name: "pull" flag: "--pull" required: false type: "boolean" description: "Pull latest changes from remote" metadata: category: "development" priority: "normal" source: ".aiad/commands/garden-sync.cmd.md" created_at: "2025-12-15" aiad_version: "1.0.0"`

## Agent Association

This command utilizes the **garden-explorer** agent, which provides: - Read-only access to garden
repositories - Submodule management operations - Status reporting and comparison - Safe update
procedures

## Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------| | `repo` | string | No | `all` | Target
repository or 'all' | | `--status` | boolean | No | false | Show status only | | `--pull` | boolean
| No | false | Pull latest from remote |

## Usage Examples

### Check Status of All Garden Repos

```bash
/garden-sync --status

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Output:

```
Garden Repository Status
========================

platform (garden/platform)
  Branch: main
  Commit: abc123f "Latest feature"
  Status: Up to date

prismatic (garden/prismatic)
  Branch: main
  Commit: def456g "Bug fix"
  Status: 3 commits behind

prismatic-legacy (garden/prismatic-legacy)
  Branch: main
  Commit: ghi789h "Maintenance"
  Status: Up to date
```

### Sync All Repositories

```bash
/garden-sync all --pull
```

### Sync Specific Repository

```bash
/garden-sync platform --pull
```

### Initialize Submodules (First Time)

```bash
/garden-sync --init
```

## Operations

### Status Check 1. Read current submodule commits 2. Fetch remote refs (without pulling) 3. Compare
local vs remote 4. Report differences

### Pull Update 1. Check for uncommitted changes (warn if any) 2. Fetch latest from remote 3. Update
submodule to latest commit 4. Report changes

### Initialize 1. Initialize git submodules 2. Clone repositories if missing 3. Checkout default
branches

## Safety Features

- **Read-Only Default**: Status check by default - **No Force**: Never force-pulls or resets -
**Warning on Changes**: Warns if local changes exist - **Backup Reference**: Shows current commit
before update

## Garden Structure

```
garden/
├── platform/                  # git@gitlab.com:korczis/platform.git
├── prismatic/                 # git@gitlab.com:korczis/prismatic.git
└── prismatic-legacy/          # git@gitlab.com:korczis/prismatic-legacy.git
```

## Related Commands

- `/garden-explore` - Search and explore garden repositories - `/garden-search` - Quick pattern
search - `/garden-inspire` - Generate implementation ideas

---

**Classification**: Development Utility **Doctrine**: Prismatic Neuroevolution **Status**:
Production Ready **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

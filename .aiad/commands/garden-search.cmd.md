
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

**MANDATORY FIRST ACTION** (binding for `/garden-search`):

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


# /garden-search - Command Specification

**Command**: `/garden-search` **Agent**: `garden-explorer` **Category**: development **Priority**:
normal

## Description

Fast pattern search across all garden reference repositories. Find implementations, functions,
modules, and code patterns for inspiration.

## Command Specification

`command-spec yaml command-spec: id: "garden-search" name: "/garden-search" version: "1.0.0" agent: "garden-explorer" invocation: prefix: "/" argument_hint: "[PATTERN] [--repo=NAME] [--type=LANG] [--context=N]" model: "claude-sonnet-4" tools: [Grep, Glob, Read, Bash] parameters: - name: "pattern" position: 1 required: true type: "string" description: "Search pattern (text or regex)" - name: "repo" flag: "--repo" required: false type: "string" description: "Limit to specific repo (platform, prismatic, prismatic-legacy)" - name: "type" flag: "--type" required: false type: "string" description: "File type filter (ex, exs, js, ts, py)" - name: "context" flag: "--context" required: false type: "number" default: 3 description: "Lines of context around matches" - name: "regex" flag: "--regex" required: false type: "boolean" description: "Treat pattern as regex" metadata: category: "development" priority: "normal" source: ".aiad/commands/garden-search.cmd.md" created_at: "2025-12-15" aiad_version: "1.0.0"`

## Agent Association

This command utilizes the **garden-explorer** agent for: - Fast cross-repository search - Pattern
matching and extraction - Context-aware result presentation - File type filtering

## Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------| | `pattern` | string | Yes | - | Search
pattern | | `--repo` | string | No | all | Target repository | | `--type` | string | No | all | File
extension filter | | `--context` | number | No | 3 | Context lines | | `--regex` | boolean | No |
false | Regex mode |

## Usage Examples

### Basic Search

```bash
/garden-search "GenServer"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Output:

```
Found 47 matches across 3 repositories

platform (28 matches):
  apps/el_flayo/lib/el_flayo/worker.ex:15
    defmodule ElFlayo.Worker do
      use GenServer

  apps/insighter/lib/insighter/cache.ex:8
    defmodule Insighter.Cache do
      use GenServer

prismatic (15 matches):
  lib/prismatic/scheduler.ex:12
    defmodule Prismatic.Scheduler do
      use GenServer
...
```

### Search with File Type Filter

```bash
/garden-search "defmodule.*Controller" --type=ex
```

### Search Specific Repository

```bash
/garden-search "authentication" --repo=platform
```

### Regex Search with Context

```bash
/garden-search "def handle_call.*:ok" --regex --context=5
```

### Search for Patterns

```bash
/garden-search "Ecto.Changeset" --type=ex
```

## Search Tips

### Finding Implementations

```bash
# GenServer patterns
/garden-search "use GenServer"

# LiveView components
/garden-search "use.*LiveView"

# Ecto schemas
/garden-search "use Ecto.Schema"

# Test patterns
/garden-search "describe.*do" --type=exs
```

### Finding Configurations

```bash
# Mix dependencies
/garden-search "defp deps" --type=ex

# Config patterns
/garden-search "config :app_name"

# Environment handling
/garden-search "System.get_env"
```

### Finding Error Handling

```bash
# Error tuples
/garden-search "{:error,"

# With clauses
/garden-search "with.*<-" --regex

# Rescue blocks
/garden-search "rescue"
```

## Output Formats

### Default (Summary) Shows file paths and matching lines

### Detailed (`--detailed`) Shows full context with syntax highlighting

### Files Only (`--files`) Shows only matching file paths

### Count (`--count`) Shows match count per file/repo

## Performance

- **Indexed Search**: Uses ripgrep for speed - **Parallel Execution**: Searches repos concurrently -
**Smart Filtering**: Excludes build artifacts, deps - **Cached Results**: Recent searches cached

## Exclusions

Automatically excludes: - `_build/` directories - `deps/` directories - `node_modules/` - `.git/`
directories - Binary files

## Related Commands

- `/garden-explore` - Deep exploration with analysis - `/garden-sync` - Sync submodules -
`/garden-inspire` - Generate implementation ideas

---

**Classification**: Development Utility **Doctrine**: Prismatic Neuroevolution **Status**:
Production Ready **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

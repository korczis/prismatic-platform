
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

**MANDATORY FIRST ACTION** (binding for `/garden-explore`):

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


# /garden-explore - Command Specification

**Command**: `/garden-explore` **Agent**: `garden-explorer` **Category**: development **Priority**:
normal

## Description

Deep exploration of garden reference repositories with pattern extraction, architecture analysis,
and implementation comparison. The primary command for drawing inspiration from external projects.

## Command Specification

`command-spec yaml command-spec: id: "garden-explore" name: "/garden-explore" version: "1.0.0" agent: "garden-explorer" invocation: prefix: "/" argument_hint: "[TOPIC or PATTERN] [--depth=LEVEL] [--compare] [--extract]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, Bash] parameters: - name: "topic" position: 1 required: true type: "string" description: "Topic, pattern, or feature to explore" - name: "depth" flag: "--depth" required: false type: "string" default: "medium" description: "Exploration depth (shallow, medium, deep)" - name: "compare" flag: "--compare" required: false type: "boolean" description: "Compare implementations across repos" - name: "extract" flag: "--extract" required: false type: "boolean" description: "Extract reusable patterns" - name: "repo" flag: "--repo" required: false type: "string" description: "Focus on specific repository" metadata: category: "development" priority: "normal" source: ".aiad/commands/garden-explore.cmd.md" created_at: "2025-12-15" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **garden-explorer** agent with full exploration capabilities: -
Cross-repository pattern discovery - Architecture comparison and analysis - Implementation
extraction - Inspiration synthesis

## Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------| | `topic` | string | Yes | - | Exploration
topic | | `--depth` | string | No | medium | shallow/medium/deep | | `--compare` | boolean | No |
false | Cross-repo comparison | | `--extract` | boolean | No | false | Pattern extraction | |
`--repo` | string | No | all | Target repository |

## Usage Examples

### Explore Authentication Patterns

```bash
/garden-explore "authentication and authorization" --depth=deep

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Output:

```
Authentication & Authorization Exploration
==========================================

Summary:
Found 3 distinct approaches across garden repositories.

platform (Primary Implementation):
  Location: apps/*/lib/*_web/plugs/auth.ex
  Approach: Guardian + JWT tokens
  Features:
    - Token refresh mechanism
    - Role-based access control
    - API key authentication
  Files: 12 related modules

prismatic:
  Location: lib/prismatic_web/auth/
  Approach: Session-based + Phoenix.Token
  Features:
    - Remember me functionality
    - OAuth2 integration
    - Multi-factor auth

Key Patterns Identified:
1. Plug-based authentication pipeline
2. Context-based authorization checks
3. Token refresh on API calls
4. Role hierarchy system

Recommended for Prismatic Platform:
- Guardian pattern from platform/
- OAuth2 integration from prismatic/
- Session handling approach
```

### Compare GenServer Implementations

```bash
/garden-explore "GenServer state management" --compare
```

Output:

```
GenServer State Management Comparison
=====================================

                 platform        prismatic       legacy
---------------------------------------------------------
State Type       Map             Struct          Keyword
Init Pattern     {:ok, %{}}      {:ok, struct}   {:ok, []}
Call Style       Pattern match   With clause     Case
Cast Usage       Heavy           Light           Mixed
Supervision      DynamicSup      One-for-one     Simple
Registry         Yes (via)       No              No
Timeout          :hibernate      30_000          None

Recommendation:
- Use platform's via-tuple + Registry pattern
- Adopt struct-based state from prismatic
- Add hibernate for idle processes
```

### Extract LiveView Patterns

```bash
/garden-explore "LiveView form handling" --extract
```

Output:

```
Extracted Patterns: LiveView Form Handling
==========================================

Pattern 1: Changeset-Based Validation
-------------------------------------
Source: garden/platform/apps/sonet/lib/sonet_web/live/

defmodule MyLive do
  def handle_event("validate", %{"form" => params}, socket) do
    changeset =
      %MySchema{}
      |> MySchema.changeset(params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :changeset, changeset)}
  end
end

Pattern 2: Stream-Based Collections
-----------------------------------
Source: garden/prismatic/lib/*_web/live/

def mount(_params, _session, socket) do
  {:ok, stream(socket, :items, list_items())}
end

def handle_event("delete", %{"id" => id}, socket) do
  item = get_item!(id)
  {:ok, _} = delete_item(item)
  {:noreply, stream_delete(socket, :items, item)}
end

Pattern 3: Async Data Loading
-----------------------------
Source: garden/platform/apps/insighter/lib/

def mount(_params, _session, socket) do
  {:ok, socket, temporary_assigns: [results: []]}
end

def handle_async(:load_data, {:ok, results}, socket) do
  {:noreply, assign(socket, :results, results)}
end
```

## Exploration Depths

### Shallow - File listing and structure - Module names and counts - Quick overview - ~5 seconds

### Medium (Default) - Content search - Pattern identification - Dependency mapping - Key file
analysis - ~30 seconds

### Deep - Full AST analysis - Cross-reference building - Architecture mapping - Implementation
comparison - Pattern extraction - ~2-5 minutes

## Topics to Explore

### Architecture - "umbrella app structure" - "microservices communication" - "event sourcing
patterns" - "CQRS implementation"

### Features - "real-time notifications" - "file upload handling" - "background job processing" -
"caching strategies"

### Technical - "database migrations" - "API versioning" - "error handling" - "logging patterns"

### Testing - "integration test setup" - "mock strategies" - "factory patterns" - "property-based
testing"

## Output Sections

1. **Summary**: Overview of findings 2. **Implementations**: Detailed code locations 3.
**Patterns**: Extracted reusable patterns 4. **Comparison**: Cross-repo differences (if --compare)
5. **Recommendations**: Suggestions for current project

## Related Commands

- `/garden-search` - Quick pattern search - `/garden-sync` - Sync repositories - `/garden-inspire` -
Implementation ideas

---

**Classification**: Deep Exploration **Doctrine**: Prismatic Neuroevolution **Status**: Production
Ready **Last Updated**: 2025-12-15

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

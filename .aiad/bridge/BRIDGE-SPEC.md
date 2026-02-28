# AIAD Bidirectional Bridge Specification

**Version**: 1.0.0
**Status**: Design Complete
**Last Updated**: 2025-11-11

---

## Overview

The bidirectional bridge enables seamless integration between AIAD's lightweight agent specifications and existing project documentation (AGENTS.md, AGENT_REGISTRY.md).

**Goals**:
- ✅ Parse existing agent documentation
- ✅ Merge with AIAD entities
- ✅ Resolve conflicts intelligently
- ✅ Maintain both formats in sync
- ✅ Non-destructive transformations

---

## Problem Statement

Many projects already have agent documentation in formats like:
- `AGENTS.md` - Project guidelines and conventions
- `.claude/AGENT_REGISTRY.md` - Detailed agent specifications
- Custom markdown files

**Challenges**:
1. Different formats and structures
2. Varying levels of detail
3. Potential conflicts between sources
4. Need to preserve existing content
5. Bidirectional synchronization

---

## Architecture

```
┌─────────────────────────────────────────────┐
│ Existing Documentation                       │
│ - AGENTS.md                                  │
│ - AGENT_REGISTRY.md                          │
│ - Custom agent docs                          │
└────────────────┬────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────┐
│ AIAD.Bridge.Parser                           │
│ → Extract agent information                  │
│ → Normalize to common format                 │
└────────────────┬────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────┐
│ AIAD.Bridge.Merger                           │
│ → Combine AIAD + existing agents             │
│ → Apply merge strategy                       │
│ → Resolve conflicts                          │
└────────────────┬────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────┐
│ Unified Agent Set                            │
│ → AIAD runtime context                       │
│ → Export to all adapters                     │
└─────────────────────────────────────────────┘
```

---

## Parser Design

### Supported Formats

**1. AGENTS.md** (Project Guidelines):
```markdown
# Project Name - Agent Guidelines

## Project guidelines
- Use tool X for Y
- Follow pattern Z

## Elixir guidelines
- Never use String.to_atom/1
- Use pattern matching

## Phoenix guidelines
- Always use LiveView
```

**2. AGENT_REGISTRY.md** (Agent Catalog):
```markdown
# Agent Registry

## Agent: estimator-specialist

**Role**: Estimation and planning
**Capabilities**: statistical_analysis, forecasting
**Priority**: High

### Usage
/estimate backlog/sprint.md

### Configuration
- Model: claude-sonnet-4
- Temperature: 0.7
```

**3. AIAD Format** (`.aiad/agents/*.agent.md`):
```markdown
# Estimator Agent

\`\`\`agent-spec yaml
id: "estimator.v1"
version: "1.0.0"
roles: ["estimation", "planning"]
capabilities: ["statistical_analysis"]
\`\`\`
```

### Parser Interface

```elixir
defmodule AIAD.Bridge.Parser do
  @moduledoc """
  Parse existing agent documentation into AIAD format.
  """

  @doc """
  Parse AGENTS.md file.

  Returns:
    {:ok, %{
      guidelines: [...],
      conventions: [...],
      agents: [...]  # Extracted agent info if any
    }}
  """
  @spec parse_agents_md(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_agents_md(file_path)

  @doc """
  Parse AGENT_REGISTRY.md file.

  Returns:
    {:ok, [
      %{
        id: "estimator-specialist",
        name: "Estimator Specialist",
        roles: ["estimation"],
        capabilities: ["statistical_analysis"],
        ...
      }
    ]}
  """
  @spec parse_agent_registry(String.t()) :: {:ok, list()} | {:error, term()}
  def parse_agent_registry(file_path)

  @doc """
  Parse custom agent documentation.

  Auto-detects format and extracts agent information.
  """
  @spec parse_custom(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_custom(file_path)

  @doc """
  Convert parsed agent to AIAD format.
  """
  @spec to_aiad_format(map()) :: map()
  def to_aiad_format(agent)
end
```

---

## Merge Strategy

### Priority Levels

1. **AIAD Explicit** (Highest) - Entities defined in `.aiad/`
2. **AGENT_REGISTRY** (High) - Detailed agent specifications
3. **AGENTS.md** (Medium) - Project-level guidelines
4. **Auto-detected** (Low) - Inferred from codebase

### Merge Rules

**Rule 1: AIAD Wins on Conflicts**
```elixir
# If same agent ID exists in AIAD and AGENT_REGISTRY
# AIAD version takes precedence
aiad_agent = %{id: "estimator.v1", version: "1.0.0"}
registry_agent = %{id: "estimator.v1", version: "0.9.0"}

# Result: aiad_agent (AIAD wins)
```

**Rule 2: Merge Complementary Fields**
```elixir
# AIAD has core spec, AGENT_REGISTRY has rich metadata
aiad_agent = %{
  id: "estimator.v1",
  roles: ["estimation"]
}

registry_agent = %{
  id: "estimator.v1",
  description: "Estimates project work",
  examples: [...]
}

# Result: Merged
%{
  id: "estimator.v1",
  roles: ["estimation"],
  description: "Estimates project work",  # Added from registry
  examples: [...]                          # Added from registry
}
```

**Rule 3: Union of Non-Conflicting Agents**
```elixir
# AIAD has agents A, B
# AGENT_REGISTRY has agents B, C

# Result: Agents A, B (AIAD version), C
```

**Rule 4: Guidelines Enhancement**
```elixir
# AGENTS.md guidelines enrich all agents
guidelines = %{
  "never_use" => ["String.to_atom/1"],
  "always_use" => ["pattern matching"]
}

# Apply to all merged agents
agent_with_guidelines = Map.put(agent, :guidelines, guidelines)
```

### Merge Interface

```elixir
defmodule AIAD.Bridge.Merger do
  @moduledoc """
  Merge AIAD entities with existing agent documentation.
  """

  @doc """
  Merge AIAD context with parsed agents.

  Options:
    * :strategy - :aiad_wins (default), :registry_wins, :manual
    * :include_guidelines - Include AGENTS.md guidelines (default: true)
    * :auto_resolve - Auto-resolve conflicts (default: true)

  Returns:
    {:ok, merged_context}
  """
  @spec merge(aiad_context :: map(), parsed_agents :: map(), opts :: keyword()) ::
    {:ok, map()} | {:error, term()}
  def merge(aiad_context, parsed_agents, opts \\ [])

  @doc """
  Generate merge report showing changes.

  Returns map with:
    - added: Agents added from AIAD
    - removed: Agents removed
    - modified: Agents with changes
    - conflicts: Unresolved conflicts
  """
  @spec merge_report(aiad_context :: map(), parsed_agents :: map()) :: map()
  def merge_report(aiad_context, parsed_agents)

  @doc """
  Resolve conflicts interactively.

  Presents conflicts to user for manual resolution.
  """
  @spec resolve_conflicts(conflicts :: list(), mode :: :interactive | :auto) ::
    {:ok, resolutions :: list()}
  def resolve_conflicts(conflicts, mode \\ :interactive)
end
```

---

## Conflict Resolution

### Conflict Types

**Type 1: Version Conflict**
```
AIAD:     estimator.v1 (version 1.0.0)
Registry: estimator.v1 (version 0.9.0)

Resolution: Use AIAD version (higher priority)
Action: Update registry metadata
```

**Type 2: Field Conflict**
```
AIAD:     roles: ["estimation"]
Registry: roles: ["estimation", "planning"]

Resolution: Union of roles
Action: Merge roles: ["estimation", "planning"]
```

**Type 3: ID Conflict**
```
AIAD:     id: "estimator.v1"
Registry: id: "estimator-specialist"

Resolution: Keep both, create alias
Action: Add alias: estimator-specialist → estimator.v1
```

**Type 4: Content Conflict**
```
AIAD:     description: "Analyzes backlog"
Registry: description: "Estimates project work"

Resolution: User choice or concatenate
Action: Prompt user or combine descriptions
```

### Resolution Strategies

**1. Auto-Resolution** (Default):
- Version conflicts → Higher version wins
- Field conflicts → Union or merge
- ID conflicts → Create aliases
- Content conflicts → AIAD wins

**2. Interactive Resolution**:
```elixir
# Present conflicts to user
conflict = %{
  type: :content,
  field: :description,
  aiad_value: "Analyzes backlog",
  registry_value: "Estimates project work"
}

# User chooses:
# 1. Keep AIAD
# 2. Keep Registry
# 3. Merge both
# 4. Custom value
```

**3. Manual Resolution**:
```elixir
# User provides resolution rules
resolution_rules = %{
  "estimator.v1" => %{
    description: :aiad,     # Use AIAD description
    roles: :merge,          # Merge roles
    capabilities: :registry # Use registry capabilities
  }
}
```

---

## Synchronization

### One-Way Sync (AIAD → Existing)

**Export AIAD to AGENT_REGISTRY.md**:
```elixir
{:ok, updated_registry} = AIAD.Bridge.export_to_registry(aiad_context)
File.write!(".claude/AGENT_REGISTRY.md", updated_registry)
```

**Generated Registry Entry**:
```markdown
## Agent: estimator.v1

**Version**: 1.0.0
**Roles**: estimation, planning
**Capabilities**: statistical_analysis

**Source**: `.aiad/agents/estimator.agent.md`

### Usage
See AIAD documentation for complete usage.
```

### Two-Way Sync (Bidirectional)

**Sync AIAD ↔ AGENT_REGISTRY**:
```elixir
# Read both sources
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry_agents} = AIAD.Bridge.parse_agent_registry(".claude/AGENT_REGISTRY.md")

# Merge with strategy
{:ok, merged} = AIAD.Bridge.merge(aiad_context, registry_agents, strategy: :bidirectional)

# Write back to both
AIAD.Bridge.export_to_aiad(merged, ".aiad")
AIAD.Bridge.export_to_registry(merged, ".claude/AGENT_REGISTRY.md")
```

---

## Migration Path

### Phase 1: Read-Only Integration

**Goal**: Import existing agents into AIAD without modifying originals

```elixir
# Parse existing
{:ok, parsed} = AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md")

# Merge with AIAD
{:ok, merged} = AIAD.Bridge.merge(aiad_context, parsed, write_back: false)

# Export only to adapters
AIAD.Adapters.export_all(merged, plan)
```

**Result**: AIAD gains access to existing agents, no files modified

---

### Phase 2: One-Way Sync (AIAD → Registry)

**Goal**: AIAD is source of truth, update registry from AIAD

```elixir
# AIAD is primary
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")

# Generate updated registry
{:ok, updated_registry} = AIAD.Bridge.export_to_registry(aiad_context)

# Write back
File.write!(".claude/AGENT_REGISTRY.md", updated_registry)
```

**Result**: Registry reflects AIAD definitions

---

### Phase 3: Bidirectional Sync

**Goal**: Keep both in sync, best of both worlds

```elixir
# Read both
{:ok, aiad} = AIAD.Loader.build_runtime_context(".aiad")
{:ok, registry} = AIAD.Bridge.parse_agent_registry(".claude/AGENT_REGISTRY.md")

# Bidirectional merge
{:ok, merged} = AIAD.Bridge.merge(aiad, registry, strategy: :bidirectional)

# Write to both
AIAD.Bridge.sync_bidirectional(merged)
```

**Result**: AIAD and Registry stay synchronized

---

## Configuration

```toml
# .aiad/manifest.toml

[bridge]
enabled = true
mode = "read_only"  # "read_only" | "one_way" | "bidirectional"

[bridge.sources]
agent_registry = ".claude/AGENT_REGISTRY.md"
agents_md = "AGENTS.md"
custom = []

[bridge.merge]
strategy = "aiad_wins"  # "aiad_wins" | "registry_wins" | "manual"
auto_resolve = true
include_guidelines = true

[bridge.sync]
auto_sync = false  # Auto-sync on bootstrap
sync_interval = 0  # 0 = manual only
write_back = false  # Write changes to source files
```

---

## Example Workflow

### Scenario: Import Existing 192 Agents

```elixir
# 1. Parse AGENT_REGISTRY.md (192 agents)
{:ok, registry_agents} = AIAD.Bridge.parse_agent_registry(".claude/AGENT_REGISTRY.md")
# => 192 agents parsed

# 2. Load AIAD entities (2 agents)
{:ok, aiad_context} = AIAD.Loader.build_runtime_context(".aiad")
# => 2 AIAD agents

# 3. Merge (AIAD wins on conflicts)
{:ok, merged} = AIAD.Bridge.merge(aiad_context, %{agents: registry_agents})
# => 194 total agents (2 AIAD + 192 registry)

# 4. Generate merge report
report = AIAD.Bridge.merge_report(aiad_context, %{agents: registry_agents})
# => %{
#   added: 2,          # From AIAD
#   existing: 192,     # From registry
#   modified: 0,       # No conflicts
#   conflicts: 0       # No unresolved conflicts
# }

# 5. Export to all adapters with full agent set
{:ok, plan} = AIAD.Loader.build_merge_plan(merged)
{:ok, _results} = AIAD.Adapters.export_all(merged, plan)
# => All 194 agents available in Claude Code, Zed, Aide
```

---

## Testing Requirements

### Test Cases

1. **Parse AGENTS.md** - Extract guidelines
2. **Parse AGENT_REGISTRY.md** - Extract 192 agents
3. **Merge without conflicts** - Simple union
4. **Merge with conflicts** - Auto-resolution
5. **Generate merge report** - Accurate counts
6. **Export to registry** - Valid markdown
7. **Bidirectional sync** - Consistency maintained

---

## Future Enhancements

- [ ] Watch mode for auto-sync
- [ ] Diff visualization
- [ ] Conflict resolution UI
- [ ] Git integration for version control
- [ ] Backup before write-back
- [ ] Rollback on sync errors

---

## References

- [sequence.md](../bootstrap/sequence.md) - Bootstrap integration
- [ADAPTER-SPEC.md](../adapters/ADAPTER-SPEC.md) - Adapter formats
- [SPEC.md](../SPEC.md) - AIAD specification

---

**Status**: Specification Complete
**Next**: Implementation (W7.2-W7.6)

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

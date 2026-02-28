# AIAD Bidirectional Sync Specification

**Version**: 1.0.0
**Status**: Draft
**Phase**: W9 (Bidirectional Sync)
**Date**: 2025-11-11

---

## Overview

The **Bidirectional Sync** system enables seamless synchronization between AIAD format (`.aiad/agents/*.agent.md`) and external documentation (`.claude/AGENT_REGISTRY.md`). This allows AIAD to serve as the single source of truth while maintaining compatibility with existing agent registries.

### Goals

1. **Write-Back Support**: Export AIAD agents to AGENT_REGISTRY.md format
2. **Sync Validation**: Detect and validate changes between formats
3. **Change Detection**: Track modifications in both directions
4. **Conflict Resolution**: Handle concurrent changes intelligently
5. **Auditability**: Maintain complete sync history

---

## Architecture

### Three-Phase Approach

**Phase 1: Read-Only** (W7 - Complete)
```
AGENT_REGISTRY.md → Parser → AIAD Runtime
(Import only, no modifications)
```

**Phase 2: One-Way Sync** (W9 - Current)
```
.aiad/agents/ → Exporter → AGENT_REGISTRY.md
(AIAD as source of truth, write to registry)
```

**Phase 3: Bidirectional Sync** (W10 - Future)
```
.aiad/agents/ ↔ Sync Engine ↔ AGENT_REGISTRY.md
(Both directions, automatic conflict resolution)
```

---

## W9 Implementation Plan

### W9.1: Sync Specification Design (This Document)

Define:
- Export format specification
- Sync validation rules
- Change detection algorithm
- Conflict resolution strategies

### W9.2: Write-Back Implementation

Create `AIAD.Bridge.Exporter` module:
```elixir
defmodule AIAD.Bridge.Exporter do
  @doc """
  Export AIAD agents to AGENT_REGISTRY.md format.
  """
  @spec export_to_registry(context :: map(), opts :: keyword()) ::
    {:ok, String.t()} | {:error, term()}
  def export_to_registry(context, opts \\ [])

  @doc """
  Convert single agent to registry format.
  """
  @spec agent_to_registry_format(agent :: map()) :: String.t()
  def agent_to_registry_format(agent)

  @doc """
  Write registry content to file with backup.
  """
  @spec write_registry(content :: String.t(), path :: String.t()) ::
    :ok | {:error, term()}
  def write_registry(content, path)
end
```

### W9.3: Sync Validation

Create `AIAD.Bridge.Validator` module:
```elixir
defmodule AIAD.Bridge.Validator do
  @doc """
  Validate sync state between AIAD and registry.
  """
  @spec validate_sync(aiad_context :: map(), registry_path :: String.t()) ::
    {:ok, validation_report :: map()} | {:error, term()}
  def validate_sync(aiad_context, registry_path)

  @doc """
  Detect inconsistencies between formats.
  """
  @spec detect_inconsistencies(aiad_agents :: map(), registry_agents :: list()) ::
    list(inconsistency())
  def detect_inconsistencies(aiad_agents, registry_agents)
end
```

### W9.4: Change Detection

Create `AIAD.Bridge.ChangeDetector` module:
```elixir
defmodule AIAD.Bridge.ChangeDetector do
  @doc """
  Detect changes since last sync.
  """
  @spec detect_changes(current :: map(), previous :: map()) ::
    {:ok, changes :: map()}
  def detect_changes(current, previous)

  @doc """
  Generate change summary report.
  """
  @spec change_summary(changes :: map()) :: String.t()
  def change_summary(changes)
end
```

### W9.5: Comprehensive Testing

Test scenarios:
- Export single agent to registry format
- Export all agents with metadata preservation
- Detect and report sync conflicts
- Validate change detection accuracy
- Test backup and rollback functionality

### W9.6: Documentation

Complete documentation:
- Sync workflow guide
- API reference
- Troubleshooting guide
- Migration examples

---

## Export Format Specification

### AGENT_REGISTRY.md Format

The exporter must produce markdown that matches the existing registry format:

```markdown
#### **AGENT NAME** (`agent-file.md`)
**Classification**: CATEGORY
**Authority Level**: LEVEL
**Specialization**: DOMAIN

**Capabilities**:
- Capability 1: Description
- Capability 2: Description

**Tools Available**: Tool1, Tool2, Tool3

**Description**:
Agent description paragraph.

**Best For**: Use case description

**Example Usage**:
```
/command example
```
```

### Required Fields Mapping

| AIAD Field | Registry Field | Transformation |
|------------|----------------|----------------|
| `id` | Filename reference | `agent.v1` → `agent-v1.md` |
| `name` | Header (bold) | Title case |
| `version` | Metadata comment | `<!-- version: 1.0.0 -->` |
| `roles` | Classification | Join with "/" |
| `capabilities` | Capabilities list | Bullet format |
| `description` | Description | Paragraph |
| `tools` | Tools Available | Comma-separated |
| `metadata.authority` | Authority Level | Direct mapping |
| `metadata.specialization` | Specialization | Direct mapping |

### Optional Fields

- `metadata.classification` → **Classification**
- `metadata.best_for` → **Best For**
- `metadata.example_usage` → **Example Usage**
- `inputs` → Comment: `<!-- inputs: path/to/files -->`
- `outputs` → Comment: `<!-- outputs: path/to/results -->`

---

## Sync Validation Rules

### Validation Checks

**1. ID Consistency**
```elixir
# All agent IDs in AIAD must be representable in registry
def validate_id_consistency(aiad_agents, registry_agents) do
  aiad_ids = Map.keys(aiad_agents)
  registry_ids = Enum.map(registry_agents, & &1["id"])

  missing = aiad_ids -- registry_ids
  extra = registry_ids -- aiad_ids

  %{missing: missing, extra: extra, consistent: missing == [] and extra == []}
end
```

**2. Metadata Completeness**
```elixir
# Required fields must be present in both formats
@required_fields [:id, :version, :roles]

def validate_completeness(agent) do
  Enum.all?(@required_fields, fn field ->
    Map.has_key?(agent, field) and not is_nil(agent[field])
  end)
end
```

**3. Version Compatibility**
```elixir
# Versions must follow semver and match between formats
def validate_version_compatibility(aiad_version, registry_version) do
  case Version.compare(aiad_version, registry_version) do
    :eq -> {:ok, :identical}
    :gt -> {:ok, :aiad_newer}
    :lt -> {:ok, :registry_newer}
  end
end
```

**4. Content Hash Validation**
```elixir
# Detect if content has diverged
def validate_content_hash(aiad_agent, registry_agent) do
  aiad_hash = content_hash(aiad_agent)
  registry_hash = content_hash(registry_agent)

  if aiad_hash == registry_hash do
    {:ok, :identical}
  else
    {:warning, :content_diverged, diff: compute_diff(aiad_agent, registry_agent)}
  end
end
```

### Validation Report Format

```elixir
%{
  status: :valid | :warning | :invalid,
  timestamp: "2025-11-11T21:00:00Z",
  checks: %{
    id_consistency: %{status: :valid, details: %{...}},
    completeness: %{status: :valid, details: %{...}},
    version_compatibility: %{status: :valid, details: %{...}},
    content_hash: %{status: :warning, details: %{diverged: 3}}
  },
  summary: %{
    total_agents: 75,
    valid: 72,
    warnings: 3,
    errors: 0
  },
  recommendations: [
    "Sync 3 agents with diverged content",
    "Update registry version for 2 agents"
  ]
}
```

---

## Change Detection Algorithm

### Change Types

**1. Agent Added**
```elixir
%{
  type: :added,
  agent_id: "new-agent.v1",
  timestamp: ~U[2025-11-11 21:00:00Z],
  source: :aiad,
  details: %{version: "1.0.0", roles: ["new-role"]}
}
```

**2. Agent Removed**
```elixir
%{
  type: :removed,
  agent_id: "old-agent.v1",
  timestamp: ~U[2025-11-11 21:00:00Z],
  source: :aiad,
  last_known_version: "0.9.0"
}
```

**3. Agent Modified**
```elixir
%{
  type: :modified,
  agent_id: "estimator.v1",
  timestamp: ~U[2025-11-11 21:00:00Z],
  source: :aiad,
  changes: %{
    version: {old: "1.0.0", new: "1.1.0"},
    roles: {added: ["planning"], removed: []},
    capabilities: {added: ["complexity-analysis"], removed: []},
    description: {changed: true}
  }
}
```

**4. Metadata Updated**
```elixir
%{
  type: :metadata_updated,
  agent_id: "planner.v1",
  timestamp: ~U[2025-11-11 21:00:00Z],
  source: :aiad,
  metadata_changes: %{
    authority: {old: "tactical", new: "strategic"},
    classification: {old: "standard", new: "specialist"}
  }
}
```

### Change Detection Process

```elixir
defmodule AIAD.Bridge.ChangeDetector do
  @doc """
  Detect changes between current and previous state.

  ## Algorithm

  1. Load previous state from sync history
  2. Compare with current state
  3. Classify each difference by type
  4. Generate change report
  5. Store current state for next sync
  """
  def detect_changes(current_state, previous_state) do
    added = find_added_agents(current_state, previous_state)
    removed = find_removed_agents(current_state, previous_state)
    modified = find_modified_agents(current_state, previous_state)

    %{
      added: added,
      removed: removed,
      modified: modified,
      total_changes: length(added) + length(removed) + length(modified),
      timestamp: DateTime.utc_now()
    }
  end

  defp find_added_agents(current, previous) do
    current_ids = Map.keys(current.agents)
    previous_ids = Map.keys(previous.agents)

    (current_ids -- previous_ids)
    |> Enum.map(fn id ->
      %{
        type: :added,
        agent_id: id,
        timestamp: DateTime.utc_now(),
        details: current.agents[id]
      }
    end)
  end

  defp find_modified_agents(current, previous) do
    current_ids = Map.keys(current.agents)
    previous_ids = Map.keys(previous.agents)
    common_ids = current_ids -- (current_ids -- previous_ids)

    Enum.flat_map(common_ids, fn id ->
      current_agent = current.agents[id]
      previous_agent = previous.agents[id]

      changes = detect_agent_changes(current_agent, previous_agent)

      if changes != %{} do
        [%{
          type: :modified,
          agent_id: id,
          timestamp: DateTime.utc_now(),
          changes: changes
        }]
      else
        []
      end
    end)
  end

  defp detect_agent_changes(current, previous) do
    changes = %{}

    # Version change
    changes = if current.version != previous.version do
      Map.put(changes, :version, %{old: previous.version, new: current.version})
    else
      changes
    end

    # Roles change
    current_roles = current.roles || []
    previous_roles = previous.roles || []
    roles_added = current_roles -- previous_roles
    roles_removed = previous_roles -- current_roles

    changes = if roles_added != [] or roles_removed != [] do
      Map.put(changes, :roles, %{added: roles_added, removed: roles_removed})
    else
      changes
    end

    # Description change
    changes = if current.description != previous.description do
      Map.put(changes, :description, %{changed: true})
    else
      changes
    end

    changes
  end
end
```

---

## Conflict Resolution Strategies

### Conflict Types

**Type 1: Concurrent Modification**
```
Scenario: Both AIAD and registry modified same agent
AIAD:     estimator.v1 (version 1.1.0, roles: ["estimation", "planning"])
Registry: estimator.v1 (version 1.0.1, roles: ["estimation", "analysis"])

Strategies:
1. Last-write-wins (use modification timestamp)
2. Version-wins (use higher version)
3. Manual resolution (prompt user)
```

**Type 2: Add-Remove Conflict**
```
Scenario: Agent added in AIAD, different agent with same ID removed from registry
AIAD:     Added planner.v2
Registry: Removed planner.v2 (different content)

Strategy: Create backup, add new agent with conflict marker
```

**Type 3: Metadata Conflict**
```
Scenario: Metadata fields conflict
AIAD:     authority: "strategic"
Registry: authority: "tactical"

Strategy: Metadata merge with priority (AIAD > Registry by default)
```

### Resolution Algorithm

```elixir
defmodule AIAD.Bridge.ConflictResolver do
  @doc """
  Resolve conflicts between AIAD and registry.

  ## Strategies

  - :aiad_wins - AIAD always takes precedence (default for W9)
  - :registry_wins - Registry takes precedence
  - :version_wins - Higher version wins
  - :timestamp_wins - Most recent modification wins
  - :manual - User must manually resolve
  """
  def resolve_conflict(conflict, strategy \\ :aiad_wins)

  def resolve_conflict(%{type: :concurrent_modification} = conflict, :aiad_wins) do
    {:ok, :use_aiad, "AIAD version is source of truth"}
  end

  def resolve_conflict(%{type: :concurrent_modification} = conflict, :version_wins) do
    aiad_version = Version.parse!(conflict.aiad.version)
    registry_version = Version.parse!(conflict.registry.version)

    case Version.compare(aiad_version, registry_version) do
      :gt -> {:ok, :use_aiad, "AIAD version #{conflict.aiad.version} > registry #{conflict.registry.version}"}
      :lt -> {:ok, :use_registry, "Registry version #{conflict.registry.version} > AIAD #{conflict.aiad.version}"}
      :eq -> {:ok, :merge, "Versions equal, merge metadata"}
    end
  end

  def resolve_conflict(%{type: :metadata_conflict} = conflict, :aiad_wins) do
    {:ok, :merge_aiad_priority, "Merge with AIAD metadata taking precedence"}
  end

  def resolve_conflict(conflict, :manual) do
    {:manual, conflict, "User intervention required"}
  end
end
```

---

## Sync History Tracking

### History Storage

Store sync history in `.aiad/.sync/history/`:
```
.aiad/.sync/
├── history/
│   ├── 2025-11-11T21-00-00Z-sync.json
│   ├── 2025-11-11T22-15-30Z-sync.json
│   └── 2025-11-12T09-30-00Z-sync.json
├── state/
│   ├── last_aiad_state.json
│   └── last_registry_state.json
└── conflicts/
    ├── 2025-11-11T21-00-00Z-conflict-resolution.json
    └── ...
```

### History Entry Format

```json
{
  "sync_id": "sync-2025-11-11T21-00-00Z",
  "timestamp": "2025-11-11T21:00:00Z",
  "direction": "aiad_to_registry",
  "strategy": "aiad_wins",
  "stats": {
    "agents_added": 2,
    "agents_removed": 0,
    "agents_modified": 5,
    "agents_unchanged": 68,
    "conflicts_detected": 1,
    "conflicts_resolved": 1
  },
  "changes": [
    {
      "type": "modified",
      "agent_id": "estimator.v1",
      "changes": {
        "version": {"old": "1.0.0", "new": "1.1.0"}
      }
    }
  ],
  "conflicts": [
    {
      "type": "concurrent_modification",
      "agent_id": "planner.v1",
      "resolution": "used_aiad",
      "reason": "AIAD is source of truth"
    }
  ],
  "registry_backup": ".aiad/.sync/backups/registry-before-2025-11-11T21-00-00Z.md"
}
```

---

## Safety Features

### 1. Automatic Backup

Before any write operation:
```elixir
def write_registry_with_backup(content, registry_path) do
  # Create backup
  timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
  backup_path = ".aiad/.sync/backups/registry-before-#{timestamp}.md"

  with {:ok, _} <- File.mkdir_p(Path.dirname(backup_path)),
       {:ok, _} <- File.copy(registry_path, backup_path),
       :ok <- File.write(registry_path, content) do
    {:ok, %{backup: backup_path, updated: registry_path}}
  else
    error -> {:error, error}
  end
end
```

### 2. Dry-Run Mode

Preview changes without writing:
```elixir
def sync_with_dry_run(aiad_context, registry_path, opts \\ []) do
  dry_run = Keyword.get(opts, :dry_run, false)

  {:ok, changes} = detect_changes(aiad_context, registry_path)
  {:ok, preview} = generate_preview(changes)

  if dry_run do
    {:ok, :dry_run, preview}
  else
    # Actual sync
    perform_sync(aiad_context, registry_path, changes)
  end
end
```

### 3. Rollback Support

Restore from backup:
```elixir
def rollback_sync(sync_id) do
  with {:ok, history} <- load_sync_history(sync_id),
       {:ok, backup_path} <- Map.fetch(history, :registry_backup),
       true <- File.exists?(backup_path),
       {:ok, content} <- File.read(backup_path),
       :ok <- File.write(history.registry_path, content) do
    {:ok, :rolled_back, backup_path}
  else
    error -> {:error, :rollback_failed, error}
  end
end
```

### 4. Integrity Verification

Verify sync completed successfully:
```elixir
def verify_sync_integrity(sync_id) do
  with {:ok, history} <- load_sync_history(sync_id),
       {:ok, current_state} <- load_current_registry_state(),
       {:ok, expected_state} <- compute_expected_state(history) do

    if states_match?(current_state, expected_state) do
      {:ok, :verified}
    else
      {:error, :integrity_mismatch, diff: compute_diff(current_state, expected_state)}
    end
  end
end
```

---

## CLI Commands

### Sync Command

```bash
# Export AIAD to registry (one-way sync)
./.aiad/bin/aiad sync export --to .claude/AGENT_REGISTRY.md

# Dry run (preview changes)
./.aiad/bin/aiad sync export --to .claude/AGENT_REGISTRY.md --dry-run

# Force sync (ignore conflicts)
./.aiad/bin/aiad sync export --to .claude/AGENT_REGISTRY.md --force

# Validate sync status
./.aiad/bin/aiad sync validate

# Show sync history
./.aiad/bin/aiad sync history

# Rollback to previous sync
./.aiad/bin/aiad sync rollback <sync-id>
```

### Example Output

```
$ ./.aiad/bin/aiad sync export --to .claude/AGENT_REGISTRY.md

🔍 Analyzing changes...

Changes detected:
  ✓ 2 agents added (new-agent.v1, another-agent.v1)
  ✓ 5 agents modified (estimator.v1, planner.v1, ...)
  ✓ 0 agents removed
  ✓ 68 agents unchanged

⚠️  1 conflict detected:
  - planner.v1: Concurrent modification (AIAD v1.1.0, Registry v1.0.1)
    Resolution: Using AIAD version (source of truth)

📦 Creating backup...
  Backup: .aiad/.sync/backups/registry-before-2025-11-11T21-00-00Z.md

✍️  Writing to .claude/AGENT_REGISTRY.md...

✅ Sync complete!
  Sync ID: sync-2025-11-11T21-00-00Z
  Duration: 45ms
  Changes applied: 7
  Conflicts resolved: 1

To rollback: ./.aiad/bin/aiad sync rollback sync-2025-11-11T21-00-00Z
```

---

## API Reference

### AIAD.Bridge.Exporter

```elixir
# Export all agents to registry format
{:ok, content} = AIAD.Bridge.Exporter.export_to_registry(aiad_context)
File.write!(".claude/AGENT_REGISTRY.md", content)

# Export with options
{:ok, content} = AIAD.Bridge.Exporter.export_to_registry(aiad_context,
  format: :registry_standard,
  include_metadata: true,
  sort_by: :authority
)

# Convert single agent
agent_markdown = AIAD.Bridge.Exporter.agent_to_registry_format(agent)
```

### AIAD.Bridge.Validator

```elixir
# Validate sync state
{:ok, report} = AIAD.Bridge.Validator.validate_sync(
  aiad_context,
  ".claude/AGENT_REGISTRY.md"
)

# Detect inconsistencies
inconsistencies = AIAD.Bridge.Validator.detect_inconsistencies(
  aiad_agents,
  registry_agents
)
```

### AIAD.Bridge.ChangeDetector

```elixir
# Detect changes
{:ok, changes} = AIAD.Bridge.ChangeDetector.detect_changes(
  current_state,
  previous_state
)

# Generate summary
summary = AIAD.Bridge.ChangeDetector.change_summary(changes)
IO.puts(summary)
```

### AIAD.Bridge.Sync

```elixir
# Main sync function
{:ok, result} = AIAD.Bridge.Sync.sync(
  from: :aiad,
  to: ".claude/AGENT_REGISTRY.md",
  strategy: :aiad_wins,
  dry_run: false,
  backup: true
)

# Rollback
{:ok, :rolled_back} = AIAD.Bridge.Sync.rollback("sync-2025-11-11T21-00-00Z")

# Verify integrity
{:ok, :verified} = AIAD.Bridge.Sync.verify("sync-2025-11-11T21-00-00Z")
```

---

## Performance Targets

- **Export Time**: < 100ms for 75 agents
- **Change Detection**: < 50ms
- **Validation**: < 30ms
- **Write with Backup**: < 20ms
- **Total Sync**: < 200ms end-to-end

---

## Testing Strategy

### Unit Tests

1. Agent export format correctness
2. Metadata preservation
3. Change detection accuracy
4. Conflict resolution logic
5. Backup and rollback functionality

### Integration Tests

1. Full sync workflow (AIAD → registry)
2. Multi-agent sync with conflicts
3. Dry-run mode validation
4. History tracking verification
5. Integrity checks

### Property Tests

1. Export → Import → Export idempotency
2. Sync history completeness
3. Conflict resolution consistency
4. Backup restoration completeness

---

## Migration Guide

### From W7 (Read-Only) to W9 (One-Way Sync)

**Step 1**: Verify current state
```bash
./.aiad/bin/aiad-doctor
```

**Step 2**: Preview sync changes
```bash
./.aiad/bin/aiad sync export --to .claude/AGENT_REGISTRY.md --dry-run
```

**Step 3**: Create manual backup (extra safety)
```bash
cp .claude/AGENT_REGISTRY.md .claude/AGENT_REGISTRY.backup.md
```

**Step 4**: Perform sync
```bash
./.aiad/bin/aiad sync export --to .claude/AGENT_REGISTRY.md
```

**Step 5**: Validate result
```bash
./.aiad/bin/aiad sync validate
git diff .claude/AGENT_REGISTRY.md
```

---

## Future Enhancements (W10+)

### Bidirectional Sync

- Watch mode for automatic sync
- Registry → AIAD import
- Conflict resolution UI
- Real-time sync status dashboard

### Advanced Features

- Git integration (commit sync operations)
- Diff visualization
- Sync templates
- Custom export formats
- Sync scheduling

---

## Success Criteria

✅ **W9.1**: Specification complete (this document)
⏳ **W9.2**: Exporter implemented (~300 LOC)
⏳ **W9.3**: Validator implemented (~200 LOC)
⏳ **W9.4**: Change detector implemented (~250 LOC)
⏳ **W9.5**: Tests passing (15+ tests)
⏳ **W9.6**: Documentation complete

**Target Performance**: < 200ms for full sync of 75 agents
**Target Quality**: 100% metadata preservation, zero data loss

---

**Status**: ✅ W9.1 COMPLETE - Specification designed
**Next**: W9.2 - Implement exporter module
**Overall**: W9 (1/6 tasks) - 16.7% complete

*Specification version 1.0.0 - 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

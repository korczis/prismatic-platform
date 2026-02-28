# Agent Specification Snapshots

This directory contains immutable snapshots of agent specifications, providing version control and rollback capabilities for the 370+ agents in the Prismatic Platform.

## Purpose

The snapshot system addresses a critical issue: **3,838 agent specification changes** were detected, indicating massive churn without proper versioning. This system provides:

1. **Immutability** - Once created, snapshots are never modified
2. **Semantic Versioning** - MAJOR.MINOR.PATCH versioning for all agents
3. **Lineage Tracking** - Complete evolution history with parent/child relationships
4. **Rollback Capability** - Restore any previous version instantly
5. **Change Detection** - Know exactly what changed between versions

## Directory Structure

```
.aiad/
├── agents/                      # Current specs (mutable)
│   └── archer-supreme.agent.md  # version: 3.1.0
├── agent-snapshots/             # Immutable snapshots
│   └── archer-supreme/
│       ├── v1.0.0.agent.md
│       ├── v2.0.0.agent.md
│       └── v3.1.0.agent.md
└── agent-lineage.json           # Evolution history
```

## Commands

### Version Bumping

```bash
# Patch bump (bug fixes)
mix agents.version bump archer-supreme --patch

# Minor bump (new features)
mix agents.version bump archer-supreme --minor --reason "Added tactical capability"

# Major bump (breaking changes)
mix agents.version bump archer-supreme --major \
  --reason "API redesign" \
  --breaking "Changed coordination protocol"
```

### Snapshots

```bash
# Snapshot all agents
mix agents.version snapshot

# Snapshot specific agent
mix agents.version snapshot archer-supreme
```

### History and Lineage

```bash
# View version history
mix agents.version history archer-supreme

# Show ancestor chain
mix agents.version history archer-supreme --ancestors

# Show descendants
mix agents.version history archer-supreme --descendants 2.0.0

# Lineage statistics
mix agents.version stats
```

### Comparison and Rollback

```bash
# Compare versions
mix agents.version diff archer-supreme 2.0.0 3.0.0 --full

# Rollback to previous version
mix agents.version rollback archer-supreme 2.0.0 --reason "Regression in 3.0.0"
```

### Change Detection

```bash
# Check if agent changed since last snapshot
mix agents.version check archer-supreme
```

## Snapshot Format

Each snapshot includes a metadata header:

```markdown
<!-- SNAPSHOT METADATA
version: 2.1.0
created_at: 2025-12-28T10:30:00Z
checksum: sha256:abc123...
-->

# archer-supreme
...original agent content...
```

## Lineage File Format

The `.aiad/agent-lineage.json` tracks all version relationships:

```json
{
  "agents": {
    "archer-supreme": {
      "current_version": "3.1.0",
      "created_at": "2025-01-01T00:00:00Z",
      "versions": [
        {
          "version": "1.0.0",
          "parent": null,
          "created_at": "2025-01-01T00:00:00Z",
          "checksum": "sha256:...",
          "reason": "Initial version",
          "breaking_changes": []
        },
        {
          "version": "2.0.0",
          "parent": "1.0.0",
          "created_at": "2025-06-01T00:00:00Z",
          "checksum": "sha256:...",
          "reason": "Major capability upgrade",
          "breaking_changes": ["Removed legacy tool support"]
        }
      ]
    }
  },
  "metadata": {
    "last_updated": "2025-12-28T12:00:00Z",
    "total_agents": 370,
    "total_versions": 892
  }
}
```

## Pre-Commit Hook Integration

The system includes a pre-commit hook that:

1. Detects agent spec changes
2. Requires version bump for significant changes (>10 lines)
3. Auto-creates snapshots for new versions

### Installation

```bash
# Add to existing pre-commit hook
echo 'source .githooks/pre-commit-agent-versioning' >> .git/hooks/pre-commit

# Or set AGENT_VERSION_AUTO_BUMP for automatic patch bumps
export AGENT_VERSION_AUTO_BUMP=1
```

### Configuration

| Environment Variable | Description |
|---------------------|-------------|
| `AGENT_VERSION_STRICT=1` | Require version bump for ALL changes |
| `AGENT_VERSION_AUTO_BUMP=1` | Auto-bump patch version |
| `AGENT_VERSION_SKIP=1` | Skip hook (emergency only) |

## Versioning Strategy

### MAJOR (X.0.0)
- Breaking changes to agent capabilities
- Incompatible coordination protocol changes
- Removed tool support
- Changed API contracts

### MINOR (x.Y.0)
- New capabilities or tools
- Enhanced coordination patterns
- Non-breaking feature additions
- New knowledge areas

### PATCH (x.y.Z)
- Bug fixes
- Documentation updates
- Minor adjustments
- Typo corrections

## Best Practices

1. **Always bump before major changes** - Create a snapshot of the current state
2. **Use meaningful reasons** - Document why the change was made
3. **List breaking changes** - Help consumers understand migration needs
4. **Review lineage before rollback** - Understand the full history
5. **Keep snapshots in git** - They are part of the version control system

## API Reference

### SpecVersioner Module

```elixir
# Bump version
{:ok, "2.1.0"} = SpecVersioner.bump_version("archer-supreme", :minor)

# Create snapshot
{:ok, path} = SpecVersioner.create_snapshot("archer-supreme")

# Get history
{:ok, versions} = SpecVersioner.get_history("archer-supreme")

# Compare versions
{:ok, diff} = SpecVersioner.diff_versions("archer-supreme", "1.0.0", "2.0.0")

# Rollback
{:ok, "2.0.1"} = SpecVersioner.rollback("archer-supreme", "1.0.0")

# Detect changes
{:ok, :changed | :unchanged | :no_snapshot} = SpecVersioner.detect_changes("archer-supreme")
```

### SpecLineage Module

```elixir
# Record evolution
:ok = SpecLineage.record_evolution("archer-supreme", "1.0.0", "2.0.0", %{
  reason: "Major upgrade",
  breaking_changes: ["Changed API"]
})

# Get lineage
{:ok, versions} = SpecLineage.get_lineage("archer-supreme")

# Get ancestors
{:ok, ["1.0.0"]} = SpecLineage.get_ancestors("archer-supreme", "2.0.0")

# Get descendants
{:ok, ["2.0.0", "2.1.0"]} = SpecLineage.get_descendants("archer-supreme", "1.0.0")

# Get statistics
{:ok, %{total_agents: 370, total_versions: 892}} = SpecLineage.get_statistics()
```

## Related Documentation

- [Agent Registry](../../.claude/AGENT_REGISTRY.md) - Complete agent catalog
- [AIAD Standard](../README.md) - AI-Assisted Development standard
- [PrismaticAgents Module](../../apps/prismatic_agents/CLAUDE.md) - Runtime documentation

---

**Part of the Prismatic Platform Agent Immutability System**

*Prevents specification churn, enables safe evolution, provides complete audit trails.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

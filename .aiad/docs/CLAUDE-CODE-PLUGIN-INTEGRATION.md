# Claude Code Plugin Integration

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-12-18
**Integration**: AIAD ↔ Claude Code Plugin bidirectional sync

---

## Overview

This document describes the integration between **AIAD** (AI-Assisted Development) standard and **Claude Code Plugins**. The integration enables:

- ✅ **Bidirectional Sync** - AIAD agents/commands ↔ Plugin format
- ✅ **Unified Marketplace** - Prismatic Plugin Marketplace for distribution
- ✅ **Auto-Loading Skills** - Model-invoked capabilities from AIAD agents
- ✅ **Quality Hooks** - Automated quality enforcement on tool use
- ✅ **Session Management** - Context preservation across sessions

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Claude Code Plugin                        │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │
│  │  Commands   │  │   Skills    │  │   Hooks     │          │
│  │  /orchestr  │  │  elixir-ex  │  │  quality    │          │
│  │  /evolve    │  │  quality-en │  │  session    │          │
│  │  /quality   │  │  osint-inv  │  │  security   │          │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘          │
│         │                │                │                  │
│         └────────────────┴────────────────┘                  │
│                          │                                   │
│                    ┌─────▼─────┐                             │
│                    │  Bridge   │                             │
│                    └─────┬─────┘                             │
└──────────────────────────┼──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│                      AIAD Standard                           │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │
│  │   Agents    │  │  Commands   │  │  Pipelines  │          │
│  │  335 total  │  │  161 total  │  │  37 total   │          │
│  └─────────────┘  └─────────────┘  └─────────────┘          │
└─────────────────────────────────────────────────────────────┘
```

---

## Component Mapping

### AIAD → Plugin Mapping

| AIAD Component | Plugin Component | Conversion |
|----------------|------------------|------------|
| `.agent.md` | `agents/*.md` | Direct + capabilities extraction |
| `.cmd.md` | `commands/*.md` | Add frontmatter |
| `.pipe.md` | Skills (complex) | Multi-step workflow |
| `.workflow.md` | Skills (orchestrated) | Coordination logic |
| `policies/` | `hooks/hooks.json` | Event-based enforcement |

### Plugin → AIAD Mapping

| Plugin Component | AIAD Component | Notes |
|------------------|----------------|-------|
| `commands/*.md` | `.cmd.md` | Extract spec block |
| `skills/*/SKILL.md` | `.agent.md` | Create agent-spec |
| `hooks/hooks.json` | `policies/` | Policy documentation |
| `mcpServers` | N/A | Plugin-only feature |

---

## Plugin Structure

```
.claude-plugin/
├── plugin.json              # Plugin manifest
├── mcp-servers.json         # MCP server definitions
├── commands/                # Slash commands
│   ├── orchestrate.md      # /orchestrate
│   ├── evolve.md           # /evolve
│   ├── quality-gates.md    # /quality-gates
│   ├── archer-supreme.md   # /archer-supreme
│   ├── investigate.md      # /investigate
│   └── svihadlo.md         # /svihadlo
├── agents/                  # Plugin agents (synced from AIAD)
├── skills/                  # Model-invoked skills
│   ├── elixir-expert/
│   │   └── SKILL.md
│   ├── quality-enforcer/
│   │   └── SKILL.md
│   └── osint-investigator/
│       └── SKILL.md
└── hooks/
    └── hooks.json           # Event handlers
```

---

## Skills (Auto-Invoked Capabilities)

Skills are automatically invoked by Claude based on context. They don't require explicit commands.

### Available Skills

| Skill | Trigger Context |
|-------|-----------------|
| `elixir-expert` | Working with `.ex`, `.exs` files |
| `quality-enforcer` | Any code modification |
| `osint-investigator` | Email/domain investigation |

### Skill Format

```yaml
---
name: skill-name
description: When and how to use this skill
allowed-tools: Read, Edit, Bash  # Optional tool restrictions
---

# Skill Name

## When to Use
[Automatic activation triggers]

## Instructions
[Detailed guidance]

## Examples
[Usage examples]
```

---

## Hooks (Event Handlers)

Hooks automatically run on Claude Code events.

### Configured Events

| Event | Hook | Purpose |
|-------|------|---------|
| `SessionStart` | `session-init.sh` | Initialize session tracking |
| `SessionEnd` | `session-save.sh` | Save session context |
| `UserPromptSubmit` | `session-tracker.sh` | Track activity |
| `PreToolUse` (Write/Edit) | `pre-write-check.sh` | Security check |
| `PostToolUse` (Write/Edit) | `post-write-quality.sh` | Quality check |

### Hook Locations

```
scripts/hooks/
├── session-init.sh        # Session initialization
├── session-save.sh        # Session persistence
├── session-tracker.sh     # Activity tracking
├── pre-write-check.sh     # Pre-write security
├── post-write-quality.sh  # Post-write quality
└── post-bash-verify.sh    # Bash verification
```

---

## Bridge Converter

The bridge converter syncs AIAD ↔ Plugin formats.

### Usage

```bash
# Sync all AIAD to Plugin format
./scripts/plugins/aiad-to-plugin-bridge.sh sync

# Convert single file
./scripts/plugins/aiad-to-plugin-bridge.sh convert path/to/file.cmd.md

# Validate plugin structure
./scripts/plugins/aiad-to-plugin-bridge.sh validate

# Show statistics
./scripts/plugins/aiad-to-plugin-bridge.sh stats
```

### Conversion Process

1. **Command Conversion**
   - Read AIAD `command-spec` block
   - Extract description
   - Add Plugin frontmatter
   - Write to `.claude-plugin/commands/`

2. **Agent Conversion**
   - Read AIAD `agent-spec` block
   - Extract roles as capabilities
   - Add Plugin frontmatter
   - Write to `.claude-plugin/agents/`

---

## Marketplace

### Prismatic Marketplace Location

```
prismatic-marketplace/
└── .claude-plugin/
    └── marketplace.json    # Marketplace manifest
```

### Installing from Marketplace

```bash
# Add marketplace
/plugin marketplace add ./prismatic-marketplace

# Install plugin
/plugin install prismatic-aiad@prismatic-marketplace

# Enable plugin
/plugin enable prismatic-aiad@prismatic-marketplace
```

### Available Plugins

| Plugin | Description |
|--------|-------------|
| `prismatic-aiad` | Full AIAD integration (335 agents) |
| `prismatic-osint` | OSINT toolkit |
| `prismatic-quality` | Quality gates |
| `prismatic-garden` | GARDEN cultivation |
| `prismatic-military` | Military operations |

---

## Integration Commands

### /plugin-sync

Synchronize AIAD and Plugin components:

```bash
/plugin-sync --direction aiad-to-plugin
/plugin-sync --direction plugin-to-aiad
/plugin-sync --bidirectional
/plugin-sync --validate
```

### Plugin Management

```bash
# List installed plugins
/plugin

# Install from marketplace
/plugin install <plugin>@<marketplace>

# Enable/disable
/plugin enable <plugin>
/plugin disable <plugin>

# Update
/plugin update <plugin>
```

---

## Configuration

### Project Settings (`.claude/settings.json`)

```json
{
  "extraKnownMarketplaces": {
    "prismatic-marketplace": {
      "source": {
        "source": "local",
        "path": "./prismatic-marketplace"
      }
    }
  },
  "enabledPlugins": [
    "prismatic-aiad@prismatic-marketplace"
  ]
}
```

### User Settings (`~/.claude/settings.json`)

```json
{
  "enabledPlugins": [
    "prismatic-aiad@prismatic-marketplace"
  ]
}
```

---

## MCP Server Integration

The plugin includes MCP server definitions for extended capabilities.

### Defined Servers

| Server | Purpose |
|--------|---------|
| `prismatic-mcp` | Main Prismatic MCP (27 tools) |
| `prismatic-agents` | Agent registry access |

### Environment Variables

```bash
CLAUDE_PLUGIN_ROOT     # Plugin installation directory
PRISMATIC_ROOT         # Project root
MIX_ENV               # Elixir environment
```

---

## Best Practices

### Plugin Development

1. **Keep focused** - One plugin per capability area
2. **Use skills** - For automatic context-based invocation
3. **Add hooks** - For quality enforcement
4. **Document well** - Include examples in all commands

### AIAD Integration

1. **Sync regularly** - Run bridge converter after AIAD changes
2. **Validate** - Check plugin structure after sync
3. **Test commands** - Verify all commands work in Claude Code

### Quality Enforcement

1. **Pre-write checks** - Catch security issues early
2. **Post-write checks** - Enforce code quality
3. **Session tracking** - Maintain context across sessions

---

## Troubleshooting

### Plugin Not Loading

```bash
# Check plugin structure
./scripts/plugins/aiad-to-plugin-bridge.sh validate

# Debug mode
claude --debug
```

### Hooks Not Running

```bash
# Make scripts executable
chmod +x scripts/hooks/*.sh

# Check hook configuration
cat .claude-plugin/hooks/hooks.json | jq
```

### Commands Missing

```bash
# Resync from AIAD
./scripts/plugins/aiad-to-plugin-bridge.sh sync

# Reinstall plugin
/plugin uninstall prismatic-aiad@prismatic-marketplace
/plugin install prismatic-aiad@prismatic-marketplace
```

---

## References

- [Claude Code Plugin Documentation](https://code.claude.com/docs/en/plugins.md)
- [AIAD Standard](/.aiad/README.md)
- [Agent Registry](/.claude/AGENT_REGISTRY.md)
- [Command Registry](/.claude/COMMAND_REGISTRY.md)

---

**Built with precision. Designed for seamless integration.**

*Version: 1.0.0*
*Last Updated: 2025-12-18*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# CLAUDE.md - Prismatic Claude Integration

## Overview

`prismatic_claude` provides integration with Claude AI assistants, including session context management, AIAD ecosystem coordination, MCP server integration, and analytics for AI-assisted development workflows.

## Purpose

- **Session Context** - Track and persist conversation context across sessions
- **AIAD Integration** - AI-Assisted Development standard implementation
- **MCP Coordination** - Model Context Protocol server management
- **Analytics** - Track AI interaction patterns and effectiveness
- **Hot Reload** - Live AIAD component updates without restart

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticClaude` | Main API |
| `PrismaticClaude.SessionContext` | Session state management |
| `PrismaticClaude.SessionContext.AnalyticsEngine` | Interaction analytics |
| `PrismaticClaude.AIAD.Loader` | AIAD component loading |
| `PrismaticClaude.AIAD.HotReload` | Live component updates |
| `PrismaticClaude.MCP.*` | MCP server coordination |
| `PrismaticClaude.Mendel` | Genetic algorithm integration |

## Usage

```elixir
# Load session context
{:ok, context} = PrismaticClaude.load_session_context()

# Save session
:ok = PrismaticClaude.save_session_context(context, "session-description")

# Get analytics
analytics = PrismaticClaude.SessionContext.AnalyticsEngine.get_metrics()

# Hot reload AIAD components
:ok = PrismaticClaude.AIAD.HotReload.reload_all()
```

## AIAD Integration

The module provides full AIAD standard compliance:
- **Agents** - Load and manage 333+ agents
- **Commands** - 160+ slash commands
- **Workflows** - 101 automation workflows
- **Pipelines** - Multi-step processing

## Dependencies

- `prismatic_core` - Core utilities
- `prismatic_agents` - Agent runtime
- `jason` - JSON encoding
- `phoenix_pubsub` - Event broadcasting

## Testing

```bash
cd apps/prismatic_claude
mix test
```

## Configuration

```elixir
config :prismatic_claude,
  session_dir: ".claude/session-context",
  auto_save_interval: 1800,
  aiad_path: ".aiad"
```

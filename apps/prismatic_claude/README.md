# Prismatic Claude

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Claude AI integration with session context management, AIAD ecosystem coordination, and auto-session sync.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Tooling](../prismatic_tooling/README.md)** - Platform tooling

---

## Overview

Prismatic Claude provides integration with Claude AI assistants, including session context management, AIAD ecosystem coordination, MCP server integration, and analytics for AI-assisted development workflows.

### Key Features

- **Session Context** - Track and persist conversation context across sessions
- **Auto-Session Sync** - Automatic session context synchronization (30-min intervals)
- **AIAD Integration** - AI-Assisted Development standard implementation
- **MCP Coordination** - Model Context Protocol server management
- **Analytics** - Track AI interaction patterns and effectiveness
- **Hot Reload** - Live AIAD component updates without restart

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_claude, in_umbrella: true}
```

### Basic Usage

```bash
# Start auto-sync daemon
mix session.sync start

# Start with description
mix session.sync start --description "Feature implementation"

# Check status
mix session.sync status

# Force immediate save
mix session.sync save --description "Checkpoint"
```

### Programmatic Usage

```elixir
# Start the sync daemon
{:ok, pid} = PrismaticClaude.SessionSync.start_link()

# Force an immediate save
{:ok, file_path} = PrismaticClaude.SessionSync.force_save("checkpoint")

# Load session context
{:ok, context} = PrismaticClaude.load_session_context()

# Hot reload AIAD components
:ok = PrismaticClaude.AIAD.HotReload.reload_all()
```

## AIAD Integration

Full AIAD standard compliance:
- **Agents** - Load and manage 393+ agents
- **Commands** - 189+ slash commands
- **Workflows** - 101 automation workflows
- **Pipelines** - Multi-step processing

## Roadmap

- 3-way semantic merge
- Runtime adapter → LLM router
- LiveView UI panel (Import/Validate/Diff/Dry-Run)
- Round-trip fidelity tests

## AIAD Integration

### Related Agents
- **[claude-integration-specialist](.aiad/agents/)** - Claude integration expertise
- **[session-context-coordinator](.aiad/agents/)** - Session management

### Related Commands
- **/debrief** - Session debrief command
- **/compress** - Context compression

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **AIAD Standard** - Full compliance
- **Stack-Based Conversation** - Frame-based epistemic tracking

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Tooling](../prismatic_tooling/CLAUDE.md)** - Platform tooling
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*
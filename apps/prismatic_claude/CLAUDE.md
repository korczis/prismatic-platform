# CLAUDE.md - Prismatic Claude Integration

## Overview

`prismatic_claude` provides integration with Claude AI assistants, including session context management, AIAD ecosystem coordination, MCP server integration, and analytics for AI-assisted development workflows.

## Purpose

- **Session Context** - Track and persist conversation context across sessions
- **Auto-Session Sync** - Automatic session context synchronization with 30-minute intervals
- **AIAD Integration** - AI-Assisted Development standard implementation
- **MCP Coordination** - Model Context Protocol server management
- **Analytics** - Track AI interaction patterns and effectiveness
- **Hot Reload** - Live AIAD component updates without restart

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticClaude` | Main API |
| `PrismaticClaude.SessionSync` | Auto-session context sync daemon |
| `PrismaticClaude.SessionContextGenerator` | Session context markdown generator |
| `PrismaticClaude.SessionContext` | Session state management |
| `PrismaticClaude.SessionContext.AnalyticsEngine` | Interaction analytics |
| `PrismaticClaude.AIAD.Loader` | AIAD component loading |
| `PrismaticClaude.AIAD.HotReload` | Live component updates |
| `PrismaticClaude.MCP.*` | MCP server coordination |
| `PrismaticClaude.Mendel` | Genetic algorithm integration |

## Auto-Session Sync (NEW)

Automated session context management that eliminates 2,190+ manual session changes:

### Features

- **Auto-saves** every 30 minutes during active work
- **Detects changes** (file modifications, git commits) and triggers saves
- **Manages symlink** - LATEST_SESSION.md always points to current session
- **Parallel safe** - Lock files prevent collisions between Claude sessions
- **Compresses old** - Sessions >7 days automatically compressed

### Mix Task Usage

```bash
# Start auto-sync daemon
mix session.sync start

# Start with description
mix session.sync start --description "Feature implementation"

# Check status
mix session.sync status

# Force immediate save
mix session.sync save --description "Checkpoint"

# List recent sessions
mix session.sync list --limit 20

# Compress old sessions
mix session.sync compress

# Stop daemon
mix session.sync stop
```

### Programmatic Usage

```elixir
# Start the sync daemon
{:ok, pid} = PrismaticClaude.SessionSync.start_link()

# Force an immediate save
{:ok, file_path} = PrismaticClaude.SessionSync.force_save("checkpoint")

# Record file changes (for custom integrations)
:ok = PrismaticClaude.SessionSync.record_file_change("lib/my_module.ex")

# Record git commits
:ok = PrismaticClaude.SessionSync.record_git_commit("abc123")

# Check status
status = PrismaticClaude.SessionSync.status()

# List recent sessions
{:ok, sessions} = PrismaticClaude.SessionSync.list_sessions(limit: 10)

# Stop gracefully (performs final save)
:ok = PrismaticClaude.SessionSync.stop()
```

### Session File Format

Generated files follow the pattern: `YYYY-MM-DD-{description}-session.md`

Contents include:
- Session metadata (ID, timestamps, previous session link)
- Executive summary with activity metrics
- Current objectives (auto-detected)
- Modified files list (grouped by directory for large changesets)
- Git activity (commits with messages)
- Platform status (compilation, quality score)
- Key actions (inferred from changes)
- Next steps (auto-generated recommendations)

### File Locations

- Sessions: `.claude/session-context/YYYY-MM-DD-{description}-session.md`
- Latest: `.claude/session-context/LATEST_SESSION.md` (symlink)
- Lock: `.claude/session-context/.session.lock`
- PID: `.claude/session-context/.session.pid`

## Legacy Usage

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
  aiad_path: ".aiad",
  # SessionSync configuration
  session_sync: [
    interval_ms: 1_800_000,        # 30 minutes auto-save interval
    session_dir: ".claude/session-context",
    compress_after_days: 7,        # Compress sessions older than 7 days
    enable_git_monitoring: true    # Monitor git for new commits
  ]
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

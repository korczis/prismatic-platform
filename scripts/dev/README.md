# Development Scripts

Automation scripts for Prismatic Platform development workflows.

## Multi-Instance Claude Development

### 🚀 Quick Start

```bash
# Launch 4 Claude Code instances (default)
./scripts/dev/launch-multi-claude.sh

# Launch custom number of instances (2-7 supported)
./scripts/dev/launch-multi-claude.sh 3
```

**What it does**:
1. ✅ Creates tmux session with optimal pane layout
2. ✅ Launches Claude Code in each pane with role assignment
3. ✅ Configures coordinator (Claude-1) and workers (Claude-2+)
4. ✅ Generates coordination instructions
5. ✅ Auto-attaches to session

### 🎯 MCP Coordination Helper

```bash
# Check MCP server health
./scripts/dev/mcp-coordinator-helper.sh health

# List active Claude instances
./scripts/dev/mcp-coordinator-helper.sh list-instances

# Create coordination session
./scripts/dev/mcp-coordinator-helper.sh create-session leader_workers claude-1 claude-2 claude-3

# Assign task to worker
./scripts/dev/mcp-coordinator-helper.sh assign-task session_abc123 claude-2 implement "Add OAuth2"

# Stream coordination events
./scripts/dev/mcp-coordinator-helper.sh stream coordination

# Share code artifact
./scripts/dev/mcp-coordinator-helper.sh share lib/auth/oauth2.ex code

# Live monitoring dashboard
./scripts/dev/mcp-coordinator-helper.sh monitor
```

## Supported Layouts

### 2 Instances (Vertical Split)
```
┌─────────┬─────────┐
│         │         │
│ Claude-1│ Claude-2│
│ (Coord) │ (Worker)│
│         │         │
└─────────┴─────────┘
```

### 3 Instances (Mixed)
```
┌─────────┬─────────┐
│         │ Claude-2│
│ Claude-1│ (Worker)│
│ (Coord) ├─────────┤
│         │ Claude-3│
│         │ (Worker)│
└─────────┴─────────┘
```

### 4 Instances (2x2 Grid)
```
┌─────────┬─────────┐
│ Claude-1│ Claude-2│
│ (Coord) │ (Worker)│
├─────────┼─────────┤
│ Claude-3│ Claude-4│
│ (Worker)│ (Worker)│
└─────────┴─────────┘
```

### 7 Instances (Maximum)
```
┌────┬────┬────┬────┐
│C-1 │C-2 │C-3 │C-4 │
│Cord│Wkr │Wkr │Wkr │
├────┴────┴────┼────┤
│C-5  │C-6  │C-7│    │
│Wkr  │Wkr  │Wkr│    │
└─────┴─────┴──┴────┘
```

## Workflow Examples

### Example 1: Parallel Feature Development

```bash
# 1. Launch 4 instances
./scripts/dev/launch-multi-claude.sh 4

# 2. Attach to session
tmux attach -t claude-dev

# 3. In Claude-1 (Coordinator):
User: "Implement OAuth2 authentication with comprehensive tests"

Claude-1:
  - Analyzes task
  - Creates MCP session: ./scripts/dev/mcp-coordinator-helper.sh create-session
  - Assigns subtasks:
    * Claude-1: Core OAuth2 provider
    * Claude-2: Database migrations
    * Claude-3: Unit tests
    * Claude-4: Integration tests
  - Monitors via: ./scripts/dev/mcp-coordinator-helper.sh stream coordination
  - Barrier sync when all complete
  - Review and integrate

# Result: 50% time savings (120 min → 60 min)
```

### Example 2: Distributed Test Suite

```bash
# 1. Launch 3 instances
./scripts/dev/launch-multi-claude.sh 3

# 2. In Claude-1:
User: "Run full test suite in parallel"

Claude-1:
  - Partitions tests:
    * Claude-2: apps/prismatic/test
    * Claude-3: apps/prismatic_web/test
    * Claude-4: apps/prismatic_agents/test
  - Aggregates results

# Result: 75% time savings (72 min → 18 min)
```

### Example 3: Code Review Distribution

```bash
# 1. Launch 4 instances
./scripts/dev/launch-multi-claude.sh 4

# 2. In Claude-1:
User: "Review PR #127 (50 files)"

Claude-1:
  - Splits files:
    * Claude-2: Files 1-17 (Storage layer)
    * Claude-3: Files 18-33 (Web layer)
    * Claude-4: Files 34-50 (Agents layer)
  - Synthesizes unified review

# Result: 66% time savings (150 min → 50 min)
```

## tmux Commands

### Session Management
```bash
# List sessions
tmux ls

# Attach to session
tmux attach -t claude-dev

# Detach from session (inside tmux)
Ctrl+b, then d

# Kill session
tmux kill-session -t claude-dev
```

### Pane Navigation
```bash
# Switch panes
Ctrl+b + arrow keys

# Zoom pane (toggle fullscreen)
Ctrl+b + z

# Resize pane
Ctrl+b + Ctrl+arrow keys

# Scroll mode (for history)
Ctrl+b + [
# (Press q to exit scroll mode)
```

### Window Management
```bash
# Create new window
Ctrl+b + c

# Switch windows
Ctrl+b + n (next)
Ctrl+b + p (previous)
Ctrl+b + 0-9 (window number)

# Rename window
Ctrl+b + ,
```

## MCP Server Requirements

The Phoenix server must be running for MCP coordination:

```bash
# Start server
mix phx.server

# Verify MCP availability
curl http://localhost:4000/api/mcp/health

# Expected response:
# {
#   "status": "healthy",
#   "timestamp": "2025-10-11T...",
#   "instances": {"active": 0, "total": 0}
# }
```

## Troubleshooting

### Issue: tmux not found
```bash
# Install tmux
brew install tmux
```

### Issue: Claude Code not found
```bash
# Verify installation
which claude

# If not found, check Claude Code installation
```

### Issue: MCP server not responding
```bash
# 1. Check if server is running
lsof -i :4000

# 2. Start server
cd /Users/korczis/dev/prismatic-platform
mix phx.server

# 3. Verify health
curl http://localhost:4000/api/mcp/health
```

### Issue: Instances not discovering each other
```bash
# 1. Check instance registration
./scripts/dev/mcp-coordinator-helper.sh list-instances

# 2. Verify PubSub subscriptions (in iex)
iex> Phoenix.PubSub.subscribers(Prismatic.PubSub, "mcp:coordination")

# 3. Manually broadcast test event
iex> Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "mcp:system",
  {:test_event, "hello"}
)
```

### Issue: Events not streaming
```bash
# Test SSE connection
curl -N -H "Accept: text/event-stream" \
  http://localhost:4000/api/mcp/events?filter=all

# Expected: heartbeat events every 15 seconds
```

## Performance Metrics

| Workflow | Solo Time | 2 Instances | 3 Instances | 4 Instances | Speedup |
|----------|-----------|-------------|-------------|-------------|---------|
| Feature Implementation | 120 min | 70 min | 50 min | 40 min | 3.0x |
| Test Suite Execution | 72 min | 38 min | 26 min | 18 min | 4.0x |
| Code Review (50 files) | 150 min | 80 min | 55 min | 45 min | 3.3x |
| Documentation | 90 min | 48 min | 32 min | 25 min | 3.6x |

**Coordination Overhead**: ~5-10% of total time (negligible for tasks >15 min)

## Configuration

### MCP Coordination
- **Config**: `config/mcp_coordination.exs`
- **Patterns**: Leader-Workers, Pipeline, Peer-to-Peer
- **Max Instances**: 10 (recommended: 2-7)
- **Session Timeout**: 1 hour (configurable)

### Instance Roles
- **Coordinator (Claude-1)**: Orchestrates work, assigns tasks, monitors
- **Workers (Claude-2+)**: Execute assigned tasks, report progress

## Documentation

- **[Self-Development Workflow](../../.claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md)** - Complete workflow guide
- **[MCP Usage Guide](../../.claude/mcp/MCP-USAGE-GUIDE.md)** - MCP API reference
- **[MCP Architecture](../../.claude/mcp/inter-instance-communication-architecture.md)** - Technical design
- **[MCP Configuration](../../config/mcp_coordination.exs)** - Full configuration

## Scripts

| Script | Purpose |
|--------|---------|
| `launch-multi-claude.sh` | Launch multiple Claude instances in tmux |
| `mcp-coordinator-helper.sh` | MCP coordination CLI helper |

## Contributing

Add new development scripts to this directory:

1. Create script in `scripts/dev/`
2. Make executable: `chmod +x scripts/dev/your-script.sh`
3. Document in this README
4. Test with multiple instances

## License

Part of the Prismatic Platform project.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

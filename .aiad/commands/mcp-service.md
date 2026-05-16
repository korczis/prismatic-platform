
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

**MANDATORY FIRST ACTION** (binding for `/mcp-service`):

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


# /mcp-service Command

```command-spec
id: mcp-service
version: 1.0.0
name: MCP Service Manager
description: Manage the Prismatic MCP server as a macOS service for persistent operation and Claude Code cooperation
agent: mcp-service-controller
parameters:
  action:
    type: string
    required: false
    default: status
    enum:
      - status
      - start
      - stop
      - restart
      - install
      - uninstall
      - health
      - logs
      - tail
      - info
    description: Service operation to perform
  lines:
    type: integer
    required: false
    default: 100
    description: Number of log lines to show (for logs action)
  json:
    type: boolean
    required: false
    default: false
    description: Output in JSON format
examples:
  - /mcp-service
  - /mcp-service status
  - /mcp-service start
  - /mcp-service health
  - /mcp-service logs 50

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Overview

The `/mcp-service` command provides control over the Prismatic MCP server running as a macOS LaunchAgent service. This enables persistent MCP operation for continuous Claude Code cooperation, multi-instance coordination, and development workflow enhancement.

## Quick Start

```bash
# First-time setup
/mcp-service install

# Start the service
/mcp-service start

# Verify health
/mcp-service health
```

## Actions

### status (default)
Show current service status including:
- Installation status
- Load status in launchd
- Running status with PID
- MCP health endpoint response
- Log file locations and sizes

```bash
/mcp-service
/mcp-service status
```

### start
Start the MCP service. Waits for health endpoint to respond.

```bash
/mcp-service start
```

### stop
Gracefully stop the MCP service (30-second timeout).

```bash
/mcp-service stop
```

### restart
Stop and start the service in sequence.

```bash
/mcp-service restart
```

### install
Install the service as a macOS LaunchAgent:
1. Copy plist to ~/Library/LaunchAgents/
2. Configure paths for current user
3. Load into launchd
4. Enable automatic startup on login

```bash
/mcp-service install
```

### uninstall
Remove the service:
1. Stop the service
2. Unload from launchd
3. Remove plist file
4. Preserve log files

```bash
/mcp-service uninstall
```

### health
Comprehensive health check:
- MCP health endpoint
- Additional endpoint verification
- Response time measurement

```bash
/mcp-service health
```

### logs
Show recent service logs.

```bash
/mcp-service logs        # Last 100 lines
/mcp-service logs 50     # Last 50 lines
```

### tail
Tail logs in real-time (Ctrl+C to stop).

```bash
/mcp-service tail
```

### info
Show service configuration information:
- Service details
- File paths
- Available endpoints
- Feature list

```bash
/mcp-service info
```

## Mix Task Alternative

All operations are also available via Mix task:

```bash
mix mcp.service status
mix mcp.service start
mix mcp.service health --json
mix mcp.service logs --lines 50
```

## Service Benefits

### For Claude Code Cooperation

1. **Persistent Operation**
   - Service runs continuously in background
   - Survives terminal/editor closures
   - Automatic restart on crash

2. **Multi-Instance Coordination**
   - Blackboard shared memory
   - PubSub event streaming
   - Task coordination via MCP protocol

3. **Development Workflow**
   - Always-available MCP endpoints
   - Consistent environment
   - Centralized logging

### Technical Benefits

- **Auto-restart**: LaunchAgent restarts on crash
- **Startup**: Starts automatically on login
- **Resource limits**: Configured file/process limits
- **Logging**: Centralized stdout/stderr logs
- **Graceful shutdown**: 30-second exit timeout

## Troubleshooting

### Service won't start

```bash
# Check error logs
/mcp-service logs

# Check if port 4000 is in use
lsof -i :4000

# Try manual start
cd /Users/korczis/dev/prismatic-platform
mix phx.server
```

### Health check fails

```bash
# Manual check
curl http://localhost:4000/api/mcp/health

# Check Phoenix started
/mcp-service logs | grep "Running PrismaticWeb"
```

### Repeated crashes

```bash
# View error log
cat ~/Library/Logs/prismatic-mcp-server.error.log

# Check compilation
mix compile --warnings-as-errors

# Check dependencies
mix deps.get && mix deps.compile
```

## Integration

### AIAD Ecosystem

The MCP service enables the full AIAD agent ecosystem:
- 268+ agents can be orchestrated
- Blackboard coordination for shared state
- Real-time PubSub events
- Quality gate enforcement

### Claude Code Sessions

Multiple Claude Code instances can cooperate via:
- `/api/mcp/blackboard/*` - Shared memory
- `/api/mcp/events` - Real-time events
- `/api/mcp/jsonrpc` - Tool invocation

## Files

| File | Description |
|------|-------------|
| `scripts/mcp-service/prismatic-mcp-service.sh` | Service management script |
| `scripts/mcp-service/com.prismatic.mcp-server.plist` | LaunchAgent definition |
| `apps/prismatic/lib/mix/tasks/mcp.service.ex` | Mix task |
| `~/Library/LaunchAgents/com.prismatic.mcp-server.plist` | Installed plist |
| `~/Library/Logs/prismatic-mcp-server.log` | Output log |
| `~/Library/Logs/prismatic-mcp-server.error.log` | Error log |

## Related

- [MCP Integration](.claude/docs/MCP-INTEGRATION.md)
- [MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md)
- [Agent: mcp-service-controller](.aiad/agents/mcp-service-controller.agent.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

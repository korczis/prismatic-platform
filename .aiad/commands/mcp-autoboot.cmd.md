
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

**MANDATORY FIRST ACTION** (binding for `/mcp-autoboot`):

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


# MCP Auto-Boot Command

**Version**: 1.0.0
**Category**: Infrastructure
**Authority**: Domain Expertise - Specialized knowledge with tactical autonomy
**Status**: ✅ Production Ready
**Integration**: Prismatic Platform MCP Infrastructure

## Overview

Comprehensive command interface for automatic MCP (Model Context Protocol) infrastructure orchestration. Provides zero-touch startup, health monitoring, and recovery capabilities for 25+ MCP servers integrated with Claude Code sessions.

## Command Specification

```yaml
command-spec:
  name: mcp-autoboot
  aliases: [mcp-auto, autoboot, mcp-orchestrate]
  category: infrastructure
  authority: domain-expertise
  enforcement: mandatory
  integration: prismatic-platform

  subcommands:
    start:
      description: "Start MCP infrastructure with full orchestration"
      flags:
        - "--all-servers": "Start all 25+ configured servers"
        - "--essential-only": "Start only essential tier servers"
        - "--timeout": "Startup timeout in seconds (default: 120)"
        - "--verbose": "Detailed startup progress"

    stop:
      description: "Gracefully stop MCP infrastructure"
      flags:
        - "--force": "Force stop after timeout"
        - "--timeout": "Shutdown timeout in seconds (default: 60)"

    status:
      description: "Display comprehensive infrastructure status"
      flags:
        - "--format": "Output format: text|json|table"
        - "--quick": "Quick status check for automation"
        - "--detailed": "Full status with metrics"

    health:
      description: "Comprehensive health check across all servers"
      flags:
        - "--quiet": "Minimal output for monitoring"
        - "--exit-code": "Set exit code based on health"
        - "--recommendations": "Include recovery recommendations"

    ready:
      description: "Check if infrastructure is ready for sessions"
      flags:
        - "--essential": "Check only essential servers"
        - "--timeout": "Health check timeout (default: 30)"

    recover:
      description: "Attempt automatic recovery of failed servers"
      flags:
        - "--aggressive": "Aggressive recovery including restarts"
        - "--selective": "Recover only critical servers"

  integration:
    mix_tasks: "mix mcp.autoboot"
    hooks: ".claude/hooks/mcp-autostart.sh"
    dashboard: "/mcp/infrastructure (LiveView)"
    api: "/api/mcp/infrastructure/* (REST)"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Architecture Integration

### Core Components

| Component | Role | Implementation |
|-----------|------|----------------|
| **AutoBootOrchestrator** | Main coordination GenServer | `Prismatic.MCP.AutoBootOrchestrator` |
| **ServerManager** | Individual server lifecycle | `Prismatic.MCP.ServerManager` |
| **HealthAggregator** | Unified health monitoring | `Prismatic.MCP.HealthAggregator` |
| **Mix Task Interface** | Command-line interface | `mix mcp.autoboot` |

### 4-Phase Startup Sequence

```mermaid
graph TD
    A[Phase 1: Foundation] --> B[Phase 2: Priority Servers]
    B --> C[Phase 3: External Servers]
    C --> D[Phase 4: Health Validation]

    A --> A1[Start Prismatic.MCP.Daemon]
    A --> A2[Initialize ETS tables]
    A --> A3[Setup supervision tree]

    B --> B1[Start 5 internal HTTP servers]
    B --> B2[Validate essential services]

    C --> C1[Start 20+ external stdio servers]
    C --> C2[Parallel startup optimization]

    D --> D1[Comprehensive health check]
    D --> D2[Generate recommendations]
    D --> D3[Report readiness]
```

## Server Tiers & Priorities

### Essential Tier (P1) - Session Blocking
- **prismatic-mcp** - Core platform integration
- **context7** - Context management
- **filesystem** - File operations
- **github** - Git integration

### Important Tier (P2) - Warn on Failure
- **postgres** - Database operations
- **redis** - Caching and sessions
- **docker** - Container management
- **prismatic-agents** - Agent coordination

### Optional Tier (P3) - Log Only
- **kubernetes** - K8s integration
- **aws** - Cloud services
- **elasticsearch** - Search capabilities
- **monitoring** - Observability tools

## Usage Examples

### Basic Operations

```bash
# Start full infrastructure
mix mcp.autoboot start --all-servers

# Quick health check
mix mcp.autoboot health --quiet

# Check readiness for automation
mix mcp.autoboot ready --essential

# Comprehensive status
mix mcp.autoboot status --format json

# Emergency recovery
mix mcp.autoboot recover --aggressive
```

### Integration with Hooks

```bash
# Pre-session enforcement integration
.claude/hooks/pre-session-aiad-enforcement.sh
  ├── AIAD compliance checks
  ├── Quality gate verification
  └── MCP auto-start (.claude/hooks/mcp-autostart.sh)
      ├── Check existing daemon status
      ├── Execute: mix mcp.autoboot start --essential-only
      └── Validate infrastructure readiness
```

### Dashboard Monitoring

```bash
# Real-time web dashboard
open http://localhost:4000/mcp/infrastructure

# REST API integration
curl -H "Authorization: Bearer $MCP_API_TOKEN" \
  http://localhost:4000/api/mcp/infrastructure/status
```

## Performance Characteristics

### Startup Performance
- **Essential Servers**: <30 seconds (5 servers, sequential)
- **Full Infrastructure**: <120 seconds (25+ servers, parallel)
- **Health Validation**: <30 seconds (comprehensive checks)

### Resource Usage
- **Memory**: ~200MB baseline + ~50MB per active server
- **CPU**: Minimal during steady state, 20-40% during startup
- **Network**: HTTP servers on dedicated ports, stdio via pipes

### Reliability Metrics
- **MTBF**: >72 hours for essential services
- **Recovery Time**: <60 seconds for automatic recovery
- **Health Check Frequency**: Every 30 seconds during operation

## Error Handling & Recovery

### Automatic Recovery Triggers

| Condition | Action | Authority |
|-----------|--------|-----------|
| Essential server failure | Immediate restart + escalation | Blocking |
| Important server failure | Restart + warning | Non-blocking |
| Optional server failure | Log + continue | Background |
| Health degradation | Progressive recovery | Automatic |
| Complete failure | Emergency protocols | Escalation |

### Recovery Strategies

```elixir
# Automatic recovery progression
1. Health check failure detected
2. Attempt graceful restart
3. Force restart if graceful fails
4. Escalate to manual intervention
5. Generate detailed diagnostics
```

## Security & Authentication

### API Protection
- **Optional Token Auth**: `MCP_API_TOKEN` environment variable
- **Bearer Token**: `Authorization: Bearer <token>` header
- **Endpoint Protection**: Control endpoints require authentication

### Process Security
- **Supervised Processes**: Full supervision tree with restart strategies
- **PID Management**: Secure process tracking and cleanup
- **Resource Limits**: Memory and CPU constraints per server

## Monitoring & Observability

### Health Levels

| Level | Score Range | Description | Action |
|-------|-------------|-------------|--------|
| **Healthy** | 90-100% | All services optimal | Monitor only |
| **Warning** | 70-89% | Minor degradation | Automated healing |
| **Degraded** | 50-69% | Significant issues | Active intervention |
| **Critical** | <50% | Major failures | Emergency protocols |

### Metrics Collection

```elixir
%{
  overall_health: %{level: :healthy, score: 95},
  servers: %{
    total: 25,
    running: 23,
    failed: 2,
    essential_healthy: 5
  },
  uptime: %{
    daemon: 7200,
    average_server: 3600
  },
  recommendations: [
    "Restart failed optional servers",
    "Investigate redis connection issues"
  ]
}
```

## Integration Points

### AIAD Ecosystem Integration
- **Agent Coordination**: Full integration with 381 platform agents
- **Workflow Integration**: MCP orchestration within AIAD workflows
- **Quality Gates**: MCP health as platform quality metric
- **Session Management**: Automatic startup/shutdown with sessions

### Phoenix Platform Integration
- **LiveView Dashboard**: Real-time monitoring and control
- **PubSub Events**: Real-time updates across the platform
- **REST API**: External system integration
- **Telemetry**: Comprehensive metrics and logging

### CI/CD Integration
- **Health Endpoints**: Load balancer health checks
- **Readiness Checks**: Deployment automation integration
- **API Control**: Programmatic infrastructure management
- **Monitoring Hooks**: External monitoring system integration

## Command Authority & Escalation

### Authority Levels

| Command | Authority | Escalation Path |
|---------|-----------|-----------------|
| `status` | Read-only | None |
| `health` | Diagnostic | Auto-heal triggers |
| `start` | Infrastructure | Session coordination |
| `recover` | Emergency | Manual intervention |
| `stop` | Infrastructure | Graceful degradation |

### Emergency Protocols
- **Infrastructure Failure**: Escalate to `/emergency` command
- **Session Impact**: Coordinate with session management
- **Platform Impact**: Integrate with `/archer-supreme` authority

## Testing & Validation

### Automated Test Suite

```bash
# Infrastructure testing
mix test apps/prismatic_mcp/test/auto_boot_orchestrator_test.exs
mix test apps/prismatic_mcp/test/server_manager_test.exs
mix test apps/prismatic_mcp/test/health_aggregator_test.exs

# Integration testing
mix test apps/prismatic/test/mix/tasks/mcp.autoboot_test.exs

# End-to-end testing
mix test --only integration:mcp_autoboot
```

### Manual Validation

```bash
# Startup sequence validation
mix mcp.autoboot start --all-servers --verbose

# Failure simulation
pkill -f "prismatic-mcp" && mix mcp.autoboot recover

# Performance testing
time mix mcp.autoboot start --essential-only
```

## Deployment Considerations

### Environment Variables

```bash
# Core configuration
MCP_AUTOBOOT_ENABLED=true
MCP_ESSENTIAL_SERVERS="prismatic-mcp,context7,filesystem,github"
MCP_STARTUP_TIMEOUT=120
MCP_RECOVERY_ENABLED=true

# Optional authentication
MCP_API_TOKEN="your-secure-token"

# Performance tuning
MCP_HEALTH_CHECK_INTERVAL=30
MCP_MAX_CONCURRENT_STARTS=5
```

### Production Setup

```bash
# Service integration (uses existing daemon)
mix mcp.daemon install-launchd    # macOS
mix mcp.daemon install-systemd    # Linux

# No separate service needed - integrates with existing
# Auto-boot hooks into existing daemon lifecycle
```

## Documentation References

### Implementation Files
- **[AutoBootOrchestrator](apps/prismatic_mcp/lib/prismatic/mcp/auto_boot_orchestrator.ex)** - Core orchestration GenServer
- **[ServerManager](apps/prismatic_mcp/lib/prismatic/mcp/server_manager.ex)** - Individual server management
- **[HealthAggregator](apps/prismatic_mcp/lib/prismatic/mcp/health_aggregator.ex)** - Health monitoring
- **[Mix Task](apps/prismatic/lib/mix/tasks/mcp.autoboot.ex)** - Command interface
- **[LiveView Dashboard](apps/prismatic_web/lib/prismatic_web/live/mcp_infrastructure_live.ex)** - Web UI
- **[API Controller](apps/prismatic_web/lib/prismatic_web/controllers/mcp_api_controller.ex)** - REST API

### Integration Documentation
- **[Hook Script](.claude/hooks/mcp-autostart.sh)** - Session integration
- **[Pre-session Enforcement](.claude/hooks/pre-session-aiad-enforcement.sh)** - Hook integration
- **[MCP Configuration](.claude/mcp-servers.json)** - Server definitions

### Platform Integration
- **[Agent Registry](.claude/AGENT_REGISTRY.md)** - Agent ecosystem integration
- **[Command Registry](.claude/COMMAND_REGISTRY.md)** - Command ecosystem
- **[AIAD Standard](.aiad/README.md)** - AIAD compliance documentation

## Success Criteria

### Implementation Success
- ✅ All 8 core modules implemented and tested
- ✅ Integration with existing daemon infrastructure
- ✅ Hook-based session automation
- ✅ Real-time monitoring dashboard
- ✅ Comprehensive REST API
- ✅ AIAD ecosystem integration

### Operational Success
- 🎯 Zero-touch MCP startup with Claude Code sessions
- 🎯 <30 second essential server startup time
- 🎯 >95% infrastructure availability
- 🎯 Automatic recovery of failed services
- 🎯 Comprehensive monitoring and alerting

### Strategic Success
- 🎯 Seamless developer experience (zero manual setup)
- 🎯 Production-ready reliability and monitoring
- 🎯 Full integration with AIAD development workflows
- 🎯 Foundation for future MCP ecosystem expansion

---

**Built for zero-touch MCP infrastructure orchestration with enterprise reliability and comprehensive monitoring.**

*Authority: Domain Expertise | Version: 1.0.0 | Integration: Prismatic Platform*
*Classification: P1 - Essential Infrastructure | Status: Production Ready*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

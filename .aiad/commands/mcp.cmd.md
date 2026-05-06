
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

**MANDATORY FIRST ACTION** (binding for `/mcp`):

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


# MCP Command - Model Context Protocol Operations

## Command Specification

```yaml
command-spec:
  id: "mcp"
  name: "mcp"
  version: "1.0.0"
  category: "infrastructure"
  authority: "tactical"
  classification: "AIAD_ENHANCED"

  description: "Complete Model Context Protocol operations and management"

  agent_id: "mcp-evolution-coordinator"

  parameters:
    - name: "operation"
      type: "string"
      required: true
      enum: ["status", "start", "stop", "reload", "health", "tools", "config", "auto-integrate"]
      description: "MCP operation to perform"

    - name: "server"
      type: "string"
      required: false
      description: "Specific MCP server to target (optional)"

    - name: "options"
      type: "string"
      required: false
      description: "Additional options for the operation"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Purpose

Provides comprehensive Model Context Protocol (MCP) operations for managing the 14+ MCP servers, ensuring 100% auto-integration with Claude Code, AIAD, and development tooling. Based on the ARCHER SUPREME MCP implementation with 1,294 LOC Blackboard client achieving 50-75% development velocity improvement.

## Core Operations

### 1. Status and Health Management

```bash
# Show complete MCP ecosystem status
/mcp status

# Health check for all MCP servers
/mcp health

# Detailed status with performance metrics
/mcp status --detailed

# JSON output for automation
/mcp status --json
```

### 2. Server Lifecycle Management

```bash
# Start all MCP servers
/mcp start

# Stop all MCP servers
/mcp stop

# Reload MCP configuration
/mcp reload

# Restart specific server
/mcp reload server=prismatic-mcp

# Auto-start with Phoenix server
/mcp auto-integrate
```

### 3. Tool and Configuration Discovery

```bash
# List all available MCP tools
/mcp tools

# Show MCP server configuration
/mcp config

# Auto-configure missing MCP servers
/mcp config --auto-setup

# Validate MCP configuration
/mcp config --validate
```

### 4. Development Integration

```bash
# Integrate MCP into Claude Code workflow
/mcp auto-integrate operation=claude-code

# Enable AIAD MCP coordination
/mcp auto-integrate operation=aiad

# Setup development environment
/mcp auto-integrate operation=development
```

## Implementation Mapping

### Mix Tasks Integration

```elixir
# Command maps to existing Mix tasks
%{
  "status" => "mix mcp.status",
  "start" => "mix mcp.load",
  "config" => "mix mcp.config",
  "health" => "mix doctor.mcp_blackboard",
  "tools" => "mix mcp.info",
  "reload" => "mix mcp.load --force"
}
```

### Auto-Integration Targets

1. **Claude Code Startup**: Automatic MCP server loading
2. **AIAD Enhancement**: MCP tools available to all agents
3. **Development Workflow**: MCP status in health checks
4. **Property Testing**: 100% test coverage for critical components

## MCP Server Ecosystem

### Production Servers (Auto-Loaded)
- **prismatic-mcp** - Internal coordination (27 tools)
- **context7** - Documentation and libraries
- **filesystem** - Enhanced file operations
- **github** - Repository management
- **postgres** - Natural language database queries
- **memory** - Persistent knowledge base

### Optional Servers (Environment Dependent)
- **slack** - Team communication
- **linear** - Project management
- **sentry** - Error monitoring
- **brave-search** - Web search capabilities

## Quality Assurance

### Test Coverage Requirements (100%)
- Unit tests for all MCP operations
- Integration tests for server coordination
- Property tests for reliability
- Performance tests for latency/throughput
- E2E tests for complete workflows

### Performance Targets
- **Startup Time**: <5 seconds for all MCP servers
- **Tool Latency**: <100ms for most operations
- **Throughput**: >1000 operations/second
- **Memory Usage**: <50MB per server
- **Error Rate**: <0.1% for production operations

## Agent Integration

The `/mcp` command works with the `mcp-evolution-coordinator` agent to provide:

- **Evolution State Sharing**: Cross-instance coordination via Blackboard
- **Intelligent Tool Selection**: Context-aware MCP tool routing
- **Performance Optimization**: Automatic load balancing and caching
- **Multi-Platform Support**: Zed, Aide, and generic tool integration

## Usage Examples

### Development Workflow Integration

```bash
# Morning routine - start development environment
/mcp auto-integrate operation=development

# Check MCP health before important operations
/mcp health

# Quick status during debugging
/mcp status

# End of day - status report
/mcp status --detailed
```

### Production Deployment

```bash
# Production health monitoring
/mcp health --continuous

# Automated MCP configuration validation
/mcp config --validate --ci

# Production server reload with zero downtime
/mcp reload --rolling-restart
```

## Success Metrics

- ✅ **100% Auto-Integration**: MCP fully integrated into Claude Code workflow
- ✅ **Zero Manual Setup**: Automatic MCP server discovery and configuration
- ✅ **Production Ready**: 100% test coverage with property testing
- ✅ **Performance Optimized**: Sub-100ms operation latency
- ✅ **Multi-Platform**: Ready for Zed, Aide, and generic tools

## Evolution Notes

**Classification**: AIAD_ENHANCED - Critical infrastructure component
**Agent**: mcp-evolution-coordinator (378 LOC)
**Authority**: Tactical - Production infrastructure operations
**Coverage**: 100% test coverage required (critical component)

---

*Complete Model Context Protocol command for ARCHER SUPREME auto-integration with 100% test coverage and property testing.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

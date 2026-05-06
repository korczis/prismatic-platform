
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

**MANDATORY FIRST ACTION** (binding for `/reload`):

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


# /reload - Hot Reload AIAD Ecosystem

**Command**: `/reload` **Agent**: `aiad-hot-reload-coordinator` **Category**: system **Priority**:
critical

## Description

Hot-reload MCP servers, AIAD registry, and platform configuration without Claude session restart.

## Command Specification

`command-spec yaml command-spec: id: "reload" name: "/reload" version: "1.0.0" agent: "aiad-hot-reload-coordinator" invocation: prefix: "/" argument_hint: "[OPTIONS] [COMPONENTS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Read, Grep, Glob] parameters: - name: "dry_run" position: null required: false type: "boolean" flag: "--dry-run" default: false description: "Validate changes without applying reload" - name: "force" position: null required: false type: "boolean" flag: "--force" default: false description: "Skip confirmation prompts and warnings" - name: "preserve_state" position: null required: false type: "boolean" flag: "--preserve-state" default: true description: "Keep blackboard and circuit breaker state" - name: "reset_circuits" position: null required: false type: "boolean" flag: "--reset-circuits" default: false description: "Reset all circuit breakers to closed state" - name: "timeout" position: null required: false type: "integer" flag: "--timeout" default: 30 description: "Maximum reload time in seconds" - name: "verbose" position: null required: false type: "boolean" flag: "--verbose" default: false description: "Enable detailed progress logging" - name: "components" position: 1 required: false type: "string" values: ["mcp", "aiad", "config", "trinity", "all"] default: "all" description: "Components to reload" outputs: - type: "reload_result" description: "Reload operation result with duration and status" - type: "validation_summary" description: "Pre and post-reload validation results"`

## Overview

The `/reload` command provides zero-downtime hot-reloading of the entire AIAD ecosystem including: -
MCP server configurations and tool registrations - AIAD agent registry (325+ agents) - AIAD command
registry (155+ commands) - Platform workflows and pipelines - Trinity Bridge formal verification
components

**Key Features**: - ✅ **Zero Session Restart** - Seamless reload without interrupting Claude session
- ✅ **State Preservation** - Maintains blackboard data and circuit breaker states - ✅ **Rollback
Capability** - Automatic rollback on failure with snapshot recovery - ✅ **MCP Integration** - Full
integration with background `prismatic-mcp` service - ✅ **Trinity Bridge** - Formal verification
compliance throughout reload process

## Command Syntax

```bash
/reload [options] [components]

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Options

| Option | Description | Default | |--------|-------------|---------| | `--dry-run` | Validate
changes without applying reload | `false` | | `--force` | Skip confirmation prompts and warnings |
`false` | | `--preserve-state` | Keep blackboard and circuit breaker state | `true` | |
`--reset-circuits` | Reset all circuit breakers to closed state | `false` | | `--timeout` | Maximum
reload time in seconds | `30` | | `--verbose` | Enable detailed progress logging | `false` |

### Components

| Component | Description | |-----------|-------------| | `mcp` | MCP server configurations and tool
registry | | `aiad` | AIAD agents, commands, workflows, and pipelines | | `config` | Platform
configuration and environment | | `trinity` | Trinity Bridge formal verification system | | `all` |
Complete ecosystem reload (default) |

### Examples

```bash
# Full ecosystem reload with confirmation
/reload

# Dry run to validate changes
/reload --dry-run

# Force reload MCP components only
/reload --force mcp

# Reset circuit breakers during reload
/reload --reset-circuits --timeout 60

# Verbose reload of AIAD components
/reload --verbose aiad
```

## Execution Phases

### Phase 1: Preparation (Pre-Reload)

```yaml
duration: 3-5 seconds
operations:
  - snapshot_current_state: Create restoration point
  - validate_new_configs: Ensure all configs are valid
  - drain_active_requests: Gracefully complete in-flight operations
  - health_check_baseline: Capture current health metrics
  - trinity_bridge_prep: Prepare formal verification
```

### Phase 2: Execution (Reload)

```yaml
duration: 8-15 seconds
operations:
  - aiad_reindex: Execute `./.aiad/bin/aiad index`
  - mcp_config_reload: Call `McpAutoLoader.reload_config()`
  - tool_registry_refresh: Update `Prismatic.MCP.ToolRegistry`
  - blackboard_refresh: Sync `Prismatic.MCP.Blackboard` (preserve data)
  - circuit_breaker_update: Refresh `McpCircuitBreaker` states
  - hot_reload_coordinate: Execute `HotReloadCoordinator`
```

### Phase 3: Verification (Post-Reload)

```yaml
duration: 5-8 seconds
operations:
  - health_checks: Verify all systems operational
  - trinity_compliance: Run Trinity Bridge validation
  - tool_availability: Test MCP tool accessibility
  - agent_registry_verify: Confirm agent availability
  - rollback_if_failed: Auto-rollback on any failure
  - broadcast_completion: Notify all subsystems
```

## Integration Points

### MCP Service Integration

```elixir
# Primary integration with background prismatic-mcp service
endpoint: "http://localhost:4000/mcp"
components:
  - McpAutoLoader: reload_config()
  - McpCircuitBreaker: reset_or_preserve()
  - ToolRegistry: refresh_all()
  - Blackboard: sync_preserve_data()
```

### AIAD Ecosystem Integration

```bash
# AIAD re-indexing command
./.aiad/bin/aiad index

# Registry synchronization
./.aiad/bin/aiad validate
./.aiad/bin/aiad compile
```

### Trinity Bridge Integration

```prolog
% Formal verification during reload
trinity_bridge_validate_reload(Phase, Components, State) :-
    validate_formal_constraints(Phase),
    verify_state_preservation(State),
    ensure_compliance_maintained(Components).
```

## State Preservation Strategy

### Must Preserve - **Blackboard Data**: All ETS-based shared memory - **Circuit Breaker States**:
Current failure counts and timeouts - **Active Connections**: WebSocket and HTTP connections -
**Session Context**: Current Claude session state - **User Workflows**: In-progress user operations

### Can Refresh - **Configuration Cache**: Platform and MCP configs - **Tool Registrations**: MCP
tool mappings - **Health Status**: System health metrics - **Agent Metadata**: Agent descriptions
and capabilities

### Must Reset - **Stale Caches**: Expired TTL entries - **Failed Connections**: Dead connection
pools - **Error Accumulation**: Non-critical error counts

## Error Handling & Rollback

### Failure Detection

```elixir
reload_failures = [
  :config_validation_failed,
  :mcp_server_unreachable,
  :aiad_index_failed,
  :trinity_bridge_violation,
  :health_check_timeout
]
```

### Automatic Rollback

```yaml
trigger_conditions:
  - Any phase exceeds timeout
  - Health checks fail post-reload
  - Trinity Bridge compliance violation
  - MCP service becomes unreachable

rollback_process:
  1. Restore snapshot state
  2. Revert configuration changes
  3. Reset circuit breakers to last known good
  4. Broadcast rollback completion
  5. Generate failure report
```

## Performance Metrics

### Target Performance - **Total Reload Time**: < 30 seconds - **Downtime**: 0 seconds (hot reload)
- **Memory Overhead**: < 50MB during reload - **CPU Spike**: < 2x baseline for duration

### Monitoring

```elixir
ReloadMetrics.track([
  :phase_duration,
  :component_reload_time,
  :state_preservation_success,
  :rollback_frequency,
  :user_impact_score
])
```

## Security & Validation

### Pre-Reload Validation - ✅ Configuration syntax validation - ✅ Agent specification compliance - ✅
MCP tool security checks - ✅ Trinity Bridge formal verification - ✅ Resource availability checks

### Runtime Security - 🔒 **State Isolation**: Prevent cross-contamination - 🔒 **Privilege
Escalation**: Maintain current permissions - 🔒 **Data Integrity**: Cryptographic state checksums - 🔒
**Audit Trail**: Complete reload operation logging

## Usage Scenarios

### Development Workflow

```bash
# After updating .aiad/agents/new-agent.agent.md
/reload --verbose aiad

# After modifying MCP server configuration
/reload mcp

# Complete system refresh
/reload --force all
```

### Production Operations

```bash
# Safe production reload with validation
/reload --dry-run
/reload --timeout 60

# Emergency circuit breaker reset
/reload --reset-circuits --force mcp
```

### Troubleshooting

```bash
# Diagnostic reload with full logging
/reload --verbose --dry-run all

# Component-specific reload
/reload trinity  # Fix formal verification issues
/reload config   # Reload environment changes
```

## Implementation Requirements

### Prerequisites - ✅ Background `prismatic-mcp` service running on localhost:4000 - ✅
`./.aiad/bin/aiad` executable available - ✅ Trinity Bridge components operational - ✅ Sufficient
system resources (CPU/Memory)

### Dependencies

```elixir
# Required Elixir modules
[
  PrismaticClaude.McpAutoLoader,
  PrismaticClaude.McpCircuitBreaker,
  Prismatic.MCP.Blackboard,
  Prismatic.MCP.ToolRegistry,
  Prismatic.Enforcement.HotReloadCoordinator,
  Prismatic.TrinityBridge.Validator
]
```

## Command Integration

This command integrates with the existing AIAD ecosystem via:

1. **Agent Coordination**: Routes through appropriate specialist agents 2. **MCP Protocol**: Uses
standard MCP tool invocation patterns 3. **Trinity Bridge**: Formal verification at each phase 4.
**Quality Gates**: Ensures reload maintains quality standards 5. **Session Context**: Preserves
Claude session state throughout

## Success Criteria

✅ **Zero Downtime**: No interruption to user operations ✅ **State Consistency**: All preserved data
remains intact ✅ **Configuration Sync**: New configs properly loaded ✅ **Tool Availability**: All
MCP tools remain accessible ✅ **Performance Maintained**: No degradation post-reload ✅ **Trinity
Compliance**: Formal verification passes ✅ **Rollback Capability**: Automatic recovery on failure

---

**Command Authority**: ARCHER SUPREME **Integration Level**: Maximum (MCP + AIAD + Trinity Bridge)
**Version**: 1.0.0 **Created**: 2025-12-15 **Maintained by**: ARCHER SUPREME Agent System

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

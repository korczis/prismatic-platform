# Cross-Domain Integration E2E Tests

**Created**: FOXTROT Squad Phase 3 Mission
**Date**: 2025-11-27
**Test Count**: 25 tests across 5 modules

## Overview

This directory contains comprehensive cross-domain integration tests that validate
end-to-end workflows spanning multiple platform domains. These tests ensure that
all platform components work together seamlessly.

## Test Modules

### 1. Investigation + OSINT Workflow (5 tests)
**File**: `investigation_osint_workflow_e2e_test.exs`

Tests integration between Investigation domain and OSINT collection pipelines:
- Complete investigation with OSINT collection and correlation
- Multi-engine OSINT coordination within investigation
- OSINT failure handling in investigation context
- Investigation metadata enrichment from OSINT results
- Cross-domain event propagation verification

### 2. Storage + Web Integration (5 tests)
**File**: `storage_web_integration_e2e_test.exs`

Tests integration between Storage layer and Web dashboard components:
- Real-time data updates via PubSub to dashboard
- Multi-adapter storage operations with dashboard refresh
- Batch operations reflected in dashboard metrics
- Storage health monitoring in admin dashboard
- Cache invalidation and dashboard state consistency

### 3. Agent + Orchestrator Workflow (5 tests)
**File**: `agent_orchestrator_workflow_e2e_test.exs`

Tests integration between Agent system and Orchestrator workflow engine:
- Agent selection based on workflow step requirements
- Parallel agent execution with orchestrator coordination
- Agent failure with orchestrator retry mechanism
- Agent result aggregation across workflow steps
- Agent resource management during orchestrated workflows

### 4. LLM + Investigation Pipeline (5 tests)
**File**: `llm_investigation_pipeline_e2e_test.exs`

Tests integration between LLM services and Investigation pipeline:
- LLM-powered OSINT data analysis in investigation
- Multi-model LLM coordination for synthesis
- LLM failure fallback during investigation
- Streaming LLM responses in investigation UI
- LLM cost tracking during investigation workflow

### 5. Complete Platform Workflow (5 tests)
**File**: `complete_platform_workflow_e2e_test.exs`

Tests full platform integration across all domains:
- Full platform investigation workflow (all domains)
- Multi-user collaboration with real-time sync
- Platform-wide error recovery scenario
- Complete audit trail across all domains
- Platform performance under integrated load

## Running Tests

```bash
# Run all integration tests
mix test test/e2e/integration/ --include e2e --include integration

# Run specific module
mix test test/e2e/integration/investigation_osint_workflow_e2e_test.exs

# Run with tags
mix test --include integration --include cross_domain

# Run smoke tests only
mix test test/e2e/integration/ --include smoke
```

## Test Tags

| Tag | Description |
|-----|-------------|
| `:e2e` | All E2E tests |
| `:integration` | Cross-domain integration tests |
| `:cross_domain` | Tests spanning multiple domains |
| `:smoke` | Critical path smoke tests |
| `:slow` | Long-running tests (>2 min) |
| `:liveview` | Tests requiring LiveView functionality |
| `:perf` | Performance-sensitive tests |

## Mock Services Configuration

Integration tests use comprehensive mock services:

```elixir
# OSINT services with realistic latencies
OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)

# LLM services with synthesis responses
LLMMocks.configure_all_llm(scenario: :success, latency_ms: 500)

# MCP coordination services
MCPMocks.configure_all_mcp(scenario: :success, latency_ms: 50)

# Agent services
AgentMocks.configure_all_agents(scenario: :success, latency_ms: 300)
```

## Performance Baselines

| Metric | Target | Description |
|--------|--------|-------------|
| Cross-domain latency | <500ms | Event propagation between domains |
| Complete workflow | <5 min | Full investigation lifecycle |
| Data correlation | <30s | OSINT correlation completion |
| Report generation | <45s | Comprehensive report creation |

## Integration Points Tested

```
+----------------+     +----------------+     +----------------+
| Investigation  |<--->|     OSINT      |<--->|    Storage     |
|    Domain      |     |    Pipeline    |     |    Layer       |
+----------------+     +----------------+     +----------------+
        ^                      ^                      ^
        |                      |                      |
        v                      v                      v
+----------------+     +----------------+     +----------------+
|  Orchestrator  |<--->|    Agents      |<--->|   Web/LiveView |
|    Engine      |     |    System      |     |   Dashboard    |
+----------------+     +----------------+     +----------------+
        ^                      ^                      ^
        |                      |                      |
        v                      v                      v
+----------------+     +----------------+     +----------------+
|      LLM       |<--->|      MCP       |<--->|    Events      |
|   Services     |     |   Services     |     |   PubSub       |
+----------------+     +----------------+     +----------------+
```

## Troubleshooting

### Common Issues

1. **Timeout failures**: Increase timeout values in `@moduletag timeout: 180_000`
2. **Mock service errors**: Ensure MockServices is started in setup
3. **Database conflicts**: Tests use `async: false` for isolation
4. **LiveView tests failing**: Ensure `[data-phx-main]` loads before assertions

### Debug Mode

```bash
# Run with verbose output
MIX_DEBUG=1 mix test test/e2e/integration/

# Take screenshots on failure
WALLABY_SCREENSHOT_ON_FAILURE=true mix test test/e2e/integration/
```

## Contributing

When adding new integration tests:

1. Use the `PrismaticPlatform.E2ECase` template
2. Configure all required mock services in setup
3. Include appropriate tags (`:integration`, `:cross_domain`)
4. Document integration points in module doc
5. Add performance assertions where applicable

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)

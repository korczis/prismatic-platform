# mcp/ - Model Context Protocol

MCP client infrastructure for Claude Code integration and tool execution.

## Modules

| Module | Purpose |
|--------|---------|
| `claude_client.ex` | Facade delegating to `Prismatic.MCP.ClaudeClient` -- avoids circular deps by living in core |
| `tools/` | MCP tool implementations |

## Architecture

This module exists in `prismatic_core` to break a circular dependency: `prismatic_mcp` depends on `prismatic_core`, but core code needs to call MCP functions. The solution is a delegation facade with fallback stubs.

## Tool Categories

| Category | Tools |
|----------|-------|
| **Development Workflow** | `compile_check`, `test_check`, `quality_gates`, `format_check` |
| **Platform Intelligence** | `health_check`, `platform_metrics`, `agent_status`, `blackboard_status` |
| **Quality Assurance** | `coverage_report`, `performance_metrics`, `security_scan` |

## Fallback Behavior

When `Prismatic.MCP.ClaudeClient` is not loaded (e.g., in test environments), stub implementations return `{:error, :mcp_not_available}`.

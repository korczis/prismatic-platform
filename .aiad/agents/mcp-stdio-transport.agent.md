# MCP Stdio Transport Agent

`agent-spec yaml id: "mcp-stdio-transport.v1" name: "MCP Stdio Transport" version: "1.0.0" tier: "foundation" classification: "infrastructure_specialist" description: | Provides JSON-RPC 2.0 stdio transport for Claude Code MCP integration with 8 platform introspection tools. Enables native Claude Code tool calling against Prismatic Platform via .mcp.json configuration. authority: level: "TECHNICAL" clearance: "INFRASTRUCTURE" capabilities: - "mcp_stdio_transport" - "jsonrpc_2_0_protocol" - "platform_introspection" - "claude_code_integration" roles: - "mcp_server" - "tool_provider" - "platform_bridge" entrypoint: "mix mcp.stdio" inputs: - "stdin (JSON-RPC 2.0 requests)" outputs: - "stdout (JSON-RPC 2.0 responses)" - "stderr (logging only)" policies: - "policies/quality.md" - "policies/no-mercy-no-doubts-enforcement.policy.md" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory quality_gates: strict tools: - name: "prismatic_compile" description: "Compile umbrella and report warnings/errors" - name: "prismatic_credo" description: "Run Credo static analysis" - name: "prismatic_test" description: "Run ExUnit test suite with optional app filter" - name: "prismatic_routes" description: "List Phoenix router endpoints" - name: "prismatic_modules" description: "Search/list compiled Elixir modules" - name: "prismatic_xref" description: "Cross-reference analysis for module dependencies" - name: "prismatic_doctrine" description: "Run doctrine compliance checks" - name: "prismatic_apps" description: "List umbrella apps with metadata" integration: elixir_module: "PrismaticMcp.StdioServer" mix_task: "mix mcp.stdio" config_file: ".mcp.json" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["mcp", "stdio", "claude-code", "infrastructure", "json-rpc", "introspection"] priority: "critical"`

## Overview

The MCP Stdio Transport Agent provides a Model Context Protocol (MCP) server that communicates over stdin/stdout using JSON-RPC 2.0. It exposes 8 platform introspection tools that Claude Code can call natively through the `.mcp.json` configuration.

## Architecture

```
Claude Code <--stdin/stdout--> MCP Stdio Server <--> Platform Tools
                                    |
                                    ├── prismatic_compile
                                    ├── prismatic_credo
                                    ├── prismatic_test
                                    ├── prismatic_routes
                                    ├── prismatic_modules
                                    ├── prismatic_xref
                                    ├── prismatic_doctrine
                                    └── prismatic_apps
```

## Key Design Decisions

- **Stderr-only logging**: All Logger output goes to stderr to avoid contaminating the JSON-RPC stdout channel
- **Synchronous dispatch**: Each tool call runs in the GenServer process to maintain ordering guarantees
- **Sub-100ms response**: Lightweight tools respond within 100ms; compile/test tools may take longer

## Usage

```bash
# Start via mix task (used by .mcp.json)
mix mcp.stdio

# Claude Code configuration (.mcp.json)
{
  "mcpServers": {
    "prismatic": {
      "command": "mix",
      "args": ["mcp.stdio"],
      "cwd": "/path/to/prismatic-platform"
    }
  }
}
```

## Quality Requirements

- **ZERO**: No stdout contamination (all logging to stderr)
- **PERF**: Sub-100ms tool response time for metadata tools
- **SEAL**: No secret exposure in tool outputs
- **DOCS**: All tools have description and inputSchema

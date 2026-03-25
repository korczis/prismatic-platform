# MCP Stdio Server Command

`command-spec yaml id: "mcp-stdio.v1" name: "MCP Stdio Server" version: "1.0.0" category: "infrastructure" description: | Start MCP stdio server for Claude Code integration. Provides 8 platform introspection tools over JSON-RPC 2.0 stdin/stdout transport. usage: "/mcp-stdio" subcommands: [] options: [] examples: - command: "mix mcp.stdio" description: "Start stdio server (used by .mcp.json)" agents: primary: "mcp-stdio-transport.v1" pipelines: [] enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: elixir_module: "Mix.Tasks.Mcp.Stdio" mix_task: "mix mcp.stdio" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["mcp", "stdio", "claude-code", "infrastructure"] priority: "critical"`

## Overview

The `/mcp-stdio` command starts the MCP stdio transport server, enabling Claude Code to call Prismatic Platform tools natively. It reads JSON-RPC 2.0 requests from stdin and writes responses to stdout.

## Usage

```bash
# Direct invocation
mix mcp.stdio

# Via .mcp.json (automatic by Claude Code)
# Configure in .mcp.json:
{
  "mcpServers": {
    "prismatic": {
      "command": "mix",
      "args": ["mcp.stdio"],
      "cwd": "."
    }
  }
}
```

## Available Tools

| Tool | Description |
|------|-------------|
| `prismatic_compile` | Compile umbrella and report warnings/errors |
| `prismatic_credo` | Run Credo static analysis |
| `prismatic_test` | Run ExUnit test suite |
| `prismatic_routes` | List Phoenix router endpoints |
| `prismatic_modules` | Search/list compiled modules |
| `prismatic_xref` | Cross-reference analysis |
| `prismatic_doctrine` | Doctrine compliance checks |
| `prismatic_apps` | List umbrella apps |

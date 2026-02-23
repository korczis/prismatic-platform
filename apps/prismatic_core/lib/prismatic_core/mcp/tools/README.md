# mcp/tools/ - MCP Tool Implementations

Individual MCP tool modules that can be invoked by Claude Code.

## Modules

| Module | Purpose |
|--------|---------|
| `blackboard.ex` | MCP tool for reading/writing the Blackboard shared memory system |

## Tool Pattern

Each tool module exposes a standard interface for MCP invocation:

```elixir
defmodule PrismaticCore.MCP.Tools.Blackboard do
  def execute(params) do
    # Read/write blackboard entries
    # Returns structured result for Claude Code
  end
end
```

## Blackboard Tool

Provides Claude Code access to the platform's shared memory blackboard:

- Read entries by key
- Write structured data
- List available entries
- Query by pattern

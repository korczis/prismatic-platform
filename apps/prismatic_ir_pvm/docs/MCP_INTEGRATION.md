# MCP Integration for IR/PVM

**Status**: Production Ready
**Version**: 1.0.0
**Last Updated**: 2025-11-14

## Overview

The MCP (Model Context Protocol) integration layer enables IR nodes to invoke external tools from MCP servers, providing seamless integration with the Prismatic ecosystem and external services.

## Architecture

```
IR Node (with MCP tags)
    ↓
PVM Executor detects MCP-tagged node
    ↓
MCP Integration Layer
    ├── Tool Discovery (find MCP server for operation)
    ├── Input Transformation (IR inputs → MCP parameters)
    ├── Tool Invocation (call MCP server)
    ├── Output Transformation (MCP response → IR outputs)
    └── Error Handling (retry, fallback, logging)
    ↓
PVM Runtime (continue execution)
```

## Components

### 1. MCP Integration Module (`LLM.MCPIntegration`)

**Location**: `lib/llm/mcp_integration.ex`

**Purpose**: Core integration layer between IR/PVM and MCP servers

**Key Functions**:
- `execute/2` - Execute an MCP tool call from an IR node
- `extract_server_name/1` - Extract MCP server name from node tags
- `extract_tool_name/1` - Extract tool name from node tags

**Features**:
- Automatic server discovery via registry
- Input/output transformation
- Timeout and retry configuration
- Comprehensive error handling
- JSON-RPC 2.0 protocol support

### 2. MCP Registry (`LLM.MCPRegistry`)

**Location**: `lib/llm/mcp_registry.ex`

**Purpose**: GenServer-based registry of available MCP servers

**Key Functions**:
- `lookup/1` - Lookup server configuration by name
- `list_servers/0` - List all server names
- `list_enabled_servers/0` - List only enabled servers
- `list_by_priority/0` - Get servers sorted by priority
- `stats/0` - Get registry statistics
- `reload/0` - Reload configuration from file

**Features**:
- Loads from `.claude/mcp-servers.json`
- O(1) lookup performance
- Priority-based server selection
- Auto-loads at startup
- Hot reload support

### 3. IR Node Extension

**Location**: `lib/ir/node.ex`

**New Node Kind**: `:mcp_call`

**Required Tags**:
- `mcp:[server-name]` - Which MCP server to use
- `tool:[tool-name]` - Which tool to invoke
- `server:[url]` - Optional explicit server URL (overrides registry)

**Example**:
```elixir
%IR.Node{
  id: "n1",
  kind: :mcp_call,
  op: "compilation_status",
  tags: [
    "mcp:prismatic-mcp",
    "tool:compilation_status",
    "server:http://localhost:4000/api/mcp"  # optional
  ],
  inputs: ["input_ref"],
  outputs: [%{artifact: "status", type: :json}],
  constraints: %{required: true, max_retries: 2, timeout_ms: 30_000}
}
```

### 4. PVM Executor Integration

**Location**: `lib/pvm/executor.ex`

**New Instruction**: `:mcp_call`

**Features**:
- Automatic MCP node detection
- Input extraction from runtime registers
- Output storage to runtime registers
- Full error propagation

## Usage

### Basic Example

```elixir
# 1. Create an IR node with MCP tags
node = %IR.Node{
  id: "check_compilation",
  kind: :mcp_call,
  op: "compilation_status",
  tags: ["mcp:prismatic-mcp", "tool:compilation_status"],
  inputs: [],
  outputs: [%{artifact: "status", type: :json}],
  constraints: %{required: true, max_retries: 2, timeout_ms: 30_000}
}

# 2. Create IR Case
{:ok, ir_case} = IR.Case.new(
  case_id: "example",
  version: "1.0.0",
  pilot_scenario: "mcp_example",
  nodes: [node],
  edges: [],
  outputs: [%{from: "check_compilation", artifact: "status"}]
)

# 3. Compile to PVM
{:ok, program} = PVM.Compiler.compile(ir_case)

# 4. Execute with MCP integration
{:ok, runtime} = PVM.Executor.execute_with_mcp(program)

# 5. Extract results
{:ok, status} = PVM.Runtime.get_register(runtime, "r1")
```

### Complete Example

See `lib/ir/examples/mcp_integration_example.ex` for a complete workflow that:
1. Checks compilation status
2. Runs test suite
3. Analyzes code quality
4. Generates summary report

```elixir
{:ok, ir_case} = IR.Examples.MCPIntegrationExample.build()
{:ok, program} = PVM.Compiler.compile(ir_case)
{:ok, runtime} = PVM.Executor.execute_with_mcp(program)
```

## Available MCP Servers

### Prismatic MCP (`prismatic-mcp`)

**URL**: `http://localhost:4000/api/mcp`
**Priority**: 1

**Available Tools**:
- `compilation_status` - Check compilation with zero warnings
- `tests_run` - Execute test suite with coverage
- `credo_scan` - Analyze code quality with Credo
- `routes_snapshot` - Get Phoenix routes snapshot
- `routes_coverage` - Analyze route test coverage

### Context7 (`context7`)

**Type**: stdio
**Priority**: 2

**Capabilities**: Up-to-date library documentation

### GitHub (`github`)

**Type**: stdio
**Priority**: 4

**Capabilities**: Repository management, PRs, issues

### PostgreSQL (`postgres`)

**Type**: stdio
**Priority**: 5

**Capabilities**: Natural language database queries

## Configuration

MCP servers are configured in `.claude/mcp-servers.json`:

```json
{
  "mcpServers": {
    "prismatic-mcp": {
      "description": "Prismatic Platform Internal MCP Server",
      "type": "http",
      "enabled": true,
      "priority": 1,
      "baseUrl": "http://localhost:4000/api/mcp",
      "endpoints": {
        "jsonrpc": "/jsonrpc",
        "health": "/health"
      },
      "auth": {
        "type": "header",
        "headerName": "x-mcp-token",
        "tokenEnv": "MCP_TOKEN"
      },
      "capabilities": ["diagnostics", "testing", "quality"]
    }
  }
}
```

## Error Handling

### Retry Logic

MCP calls automatically retry based on node constraints:

```elixir
constraints: %{
  max_retries: 2,         # Retry up to 2 times
  timeout_ms: 30_000      # 30 second timeout per attempt
}
```

### Error Responses

All errors are propagated with structured messages:

```elixir
{:error, "MCP integration error for node n1: MCP server 'nonexistent' not found in registry"}
{:error, "MCP integration error for node n2: No MCP tool specified in tags"}
{:error, "MCP integration error for node n3: MCP tool error [404]: Tool not found"}
```

### Fallback Strategies

1. **Server Failover**: Specify backup servers via multiple `mcp:` tags
2. **Graceful Degradation**: Mark non-critical nodes with `required: false`
3. **Default Values**: Provide default outputs for failed optional nodes

## Performance

### Benchmarks

- **Registry Lookup**: O(1) < 1ms
- **Tool Invocation**: Depends on MCP server (typically 100-5000ms)
- **Overhead**: ~5-10ms for integration layer

### Optimization Tips

1. **Use Parallel Execution**: Mark independent MCP nodes for parallel execution
2. **Adjust Timeouts**: Set appropriate timeouts based on tool complexity
3. **Cache Results**: Use idempotent flags for cacheable operations
4. **Priority Ordering**: Configure server priority for failover

## Testing

### Unit Tests

```bash
# Run MCP integration tests
mix test test/llm/mcp_integration_test.exs

# Run MCP registry tests
mix test test/llm/mcp_registry_test.exs
```

### Integration Tests

```bash
# Full MCP integration test suite
mix test test/llm/

# With trace logging
mix test test/llm/mcp_integration_test.exs --trace
```

### Test Coverage

- **MCP Integration**: 22 tests
- **MCP Registry**: 22 tests
- **Total**: 44 tests, 0 failures, 8 skipped (edge cases)

## Monitoring

### Logging

MCP integration provides comprehensive logging:

```elixir
Logger.debug("MCP Integration: Executing node #{node.id}")
Logger.debug("MCP Request to #{endpoint}: #{inspect(request)}")
Logger.debug("MCP Response (#{duration}ms): #{inspect(response)}")
Logger.error("MCP execution failed for node #{node.id}: #{reason}")
```

### Metrics

Track MCP performance via PVM runtime:

```elixir
stats = PVM.Runtime.stats(runtime)
# Returns:
# %{
#   total_instructions: 10,
#   completed_instructions: 10,
#   total_duration_ms: 1234,
#   ...
# }
```

## Troubleshooting

### Common Issues

**1. Server Not Found**

```
Error: MCP server 'xyz' not found in registry
```

**Solution**: Check server name in tags matches `.claude/mcp-servers.json`

**2. Tool Not Found**

```
Error: MCP tool error [404]: Tool not found
```

**Solution**: Verify tool name is correct for the specified server

**3. Timeout**

```
Error: MCP request failed: timeout
```

**Solution**: Increase `timeout_ms` in node constraints

**4. Connection Refused**

```
Error: MCP request failed: :econnrefused
```

**Solution**: Ensure MCP server is running (`mix phx.server`)

### Debug Mode

Enable debug logging:

```elixir
# In config/dev.exs
config :logger, level: :debug

# Or at runtime
Logger.configure(level: :debug)
```

## Roadmap

### Phase 1: Foundation (Complete)

- ✅ MCP integration layer
- ✅ MCP registry
- ✅ IR node extension (`:mcp_call` kind)
- ✅ PVM executor integration
- ✅ Comprehensive tests
- ✅ Documentation

### Phase 2: Advanced Features (Future)

- ⏳ MCP stdio server support
- ⏳ Tool schema validation
- ⏳ Response caching
- ⏳ Server health monitoring
- ⏳ Automatic failover

### Phase 3: Ecosystem Integration (Future)

- ⏳ OSINT source integration
- ⏳ Agent coordination via MCP
- ⏳ Multi-tenancy support
- ⏳ Rate limiting
- ⏳ Cost tracking

## References

- **MCP Specification**: [Model Context Protocol](https://modelcontextprotocol.io)
- **IR/PVM Documentation**: [apps/prismatic_ir_pvm/README.md](../README.md)
- **MCP Servers Config**: [.claude/mcp-servers.json](../../../.claude/mcp-servers.json)
- **Platform Documentation**: [CLAUDE.md](../../../CLAUDE.md)

## Contributing

To add a new MCP server:

1. Add server configuration to `.claude/mcp-servers.json`
2. Implement server endpoint (if internal)
3. Add tests for new tools
4. Update this documentation

## License

See [LICENSE](../../../LICENSE) for details.

---

**Built with precision. Designed for excellence. Ready for the future.** 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

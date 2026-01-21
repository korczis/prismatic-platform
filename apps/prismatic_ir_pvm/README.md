# Prismatic IR/PVM

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Intermediate Representation & Process Virtual Machine** - A revolutionary workflow engine that converts natural language into executable bytecode.

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Logic Prolog](../prismatic_logic_prolog/README.md)** - Prolog inference engine
- **[Lean4](../prismatic_lean4/README.md)** - Formal verification

---

## Overview

Prismatic IR/PVM is a backend service that provides:

- **IR Generation**: Convert natural language descriptions into structured Intermediate Representation
- **PVM Compilation**: Transform IR into optimized bytecode for the Process Virtual Machine
- **Workflow Execution**: Execute compiled workflows with state management and error handling
- **LLM Integration**: Support for multiple LLM providers (Anthropic Claude, OpenAI, local models)
- **MCP Support**: Model Context Protocol integration for advanced context management

## Architecture

```
┌─────────────────┐      ┌──────────────┐      ┌─────────────┐
│  Natural Lang   │─────▶│  IR Generator │─────▶│   IR Case   │
│  Description    │      │  (LLM-based)  │      │  (Nodes +   │
└─────────────────┘      └──────────────┘      │   Edges)    │
                                                └──────┬──────┘
                                                       │
                                                       ▼
                         ┌──────────────┐      ┌─────────────┐
                         │ PVM Executor │◀─────│ PVM Compiler│
                         │  (Runtime)   │      │  (Bytecode) │
                         └──────────────┘      └─────────────┘
```

## Features

### IR (Intermediate Representation)
- Graph-based workflow representation
- Node types: Start, Action, Decision, Loop, End
- Edge types: Sequential, Conditional, Parallel
- Validation and optimization
- Serialization (JSON/YAML)

### PVM (Process Virtual Machine)
- Stack-based bytecode execution
- Instructions: Push, Pop, Call, Branch, Loop, Store, Load
- State management and checkpointing
- Error handling and recovery
- Execution history and audit trails

### LLM Integration
- **Anthropic Claude**: Primary provider (Claude 3.5 Sonnet)
- **OpenAI GPT-4**: Alternative provider
- **Local Models**: Ollama, LM Studio support
- Rate limiting and retry logic
- Streaming support

### MCP (Model Context Protocol)
- Tool registry and management
- Context sharing across LLM calls
- Integration with external tools
- Persistent context storage

## Quick Start

### Local Development

```bash
# Clone and setup
git clone <repo-url>
cd apps/prismatic_ir_pvm

# Copy environment template
cp .env.example .env

# Edit .env and add your API keys
# Required: ANTHROPIC_API_KEY or OPENAI_API_KEY

# Start development environment
./scripts/dev/docker-up.sh

# Run tests
mix test

# Start interactive shell
iex -S mix
```

### Docker Development

```bash
# Start all services
docker-compose up

# View logs
docker-compose logs -f ir_pvm

# Run tests in container
docker-compose exec ir_pvm mix test

# Stop services
docker-compose down
```

## Usage Examples

### Generate IR from Natural Language

```elixir
# Start an interactive shell
iex -S mix

# Generate IR from description
{:ok, ir_case} = PrismaticIrPvm.Workflows.generate_ir_from_description("""
Create a workflow that:
1. Fetches user data from API
2. Validates the data
3. If valid, saves to database
4. If invalid, sends error notification
5. Logs the result
""")

# View generated IR
IO.inspect(ir_case)
```

### Compile IR to PVM Bytecode

```elixir
# Compile IR to bytecode
{:ok, program} = PrismaticIrPvm.Workflows.compile_ir_to_pvm(ir_case)

# View compiled bytecode
IO.inspect(program.instructions)
```

### Execute PVM Program

```elixir
# Execute with initial state
{:ok, execution} = PrismaticIrPvm.Workflows.execute_program(
  program,
  %{user_id: 123, api_url: "https://api.example.com"}
)

# Check execution status
IO.inspect(execution.status)  # :completed, :running, :failed
IO.inspect(execution.result)
```

### Complete End-to-End Workflow

```elixir
# Generate, compile, and execute in one step
{:ok, result} = PrismaticIrPvm.Workflows.create_and_execute("""
Process customer order:
1. Validate order data
2. Check inventory
3. If available, create shipment
4. Send confirmation email
5. Update database
""", %{order_id: "ORD-12345"})

IO.inspect(result)
```

## Configuration

### Environment Variables

```bash
# Database
DATABASE_URL=postgresql://user:pass@host/db
POOL_SIZE=10

# LLM Provider
LLM_PROVIDER=anthropic  # Options: anthropic, openai, local, ollama
ANTHROPIC_API_KEY=sk-ant-your-key
OPENAI_API_KEY=sk-your-key

# LLM Configuration
LLM_MAX_RETRIES=3
LLM_TIMEOUT_MS=30000
LLM_RATE_LIMIT_PER_MINUTE=50

# MCP
MCP_ENABLED=true
MCP_REGISTRY_PATH=priv/mcp_registry

# Monitoring
TELEMETRY_ENABLED=true
LOG_LEVEL=debug
```

### Runtime Configuration

```elixir
# config/runtime.exs
config :prismatic_ir_pvm,
  llm_provider: System.get_env("LLM_PROVIDER", "anthropic"),
  llm_max_retries: String.to_integer(System.get_env("LLM_MAX_RETRIES", "3")),
  mcp_enabled: System.get_env("MCP_ENABLED", "true") == "true"
```

## Deployment

### Fly.io Staging

```bash
# First time setup
flyctl auth login
flyctl apps create prismatic-ir-pvm-staging
flyctl postgres create --name prismatic-ir-pvm-staging-db
flyctl postgres attach prismatic-ir-pvm-staging-db
flyctl secrets set ANTHROPIC_API_KEY="your-key"

# Deploy
flyctl deploy --config fly.staging.toml

# Check status
flyctl status --config fly.staging.toml

# View logs
flyctl logs --config fly.staging.toml
```

### Fly.io Production

```bash
# First time setup
flyctl apps create prismatic-ir-pvm-production
flyctl postgres create --name prismatic-ir-pvm-production-db --initial-cluster-size 2
flyctl postgres attach prismatic-ir-pvm-production-db
flyctl secrets set ANTHROPIC_API_KEY="***REMOVED***"

# Deploy with zero downtime
flyctl deploy --config fly.production.toml

# Scale horizontally
flyctl scale count 2 --config fly.production.toml
```

See [DEPLOYMENT.md](docs/DEPLOYMENT.md) for complete deployment guide.

## Testing

### Run Tests

```bash
# All tests
mix test

# Specific test file
mix test test/ir/validator_test.exs

# With coverage
mix test --cover

# Watch mode
mix test.watch
```

### Test Coverage

```bash
# Generate coverage report
mix coveralls

# HTML report
mix coveralls.html
open cover/excoveralls.html
```

## API Documentation

### IR API

```elixir
# Create IR case
{:ok, ir_case} = IR.Case.new("workflow-1", "Process order")

# Add node
{:ok, ir_case} = IR.Case.add_node(ir_case, %IR.Node{
  id: "node-1",
  type: :action,
  action: :validate_order
})

# Add edge
{:ok, ir_case} = IR.Case.add_edge(ir_case, %IR.Edge{
  from: "start",
  to: "node-1",
  type: :sequential
})

# Validate
{:ok, _} = IR.Validator.validate(ir_case)
```

### PVM API

```elixir
# Create program
program = PVM.Program.new()

# Add instructions
program = PVM.Program.add_instruction(program, {:push, 42})
program = PVM.Program.add_instruction(program, {:store, :result})

# Execute
{:ok, runtime} = PVM.Runtime.execute(program, %{})

# Get result
result = PVM.Runtime.get_var(runtime, :result)
```

### LLM API

```elixir
# Generate IR using LLM
{:ok, ir_json} = LLM.IRGenerator.generate("""
Create a workflow that processes customer feedback
""")

# Parse IR
{:ok, ir_case} = Jason.decode(ir_json)
```

## Performance

### Benchmarks

| Operation | Time (avg) | Throughput |
|-----------|------------|------------|
| IR Generation | 2-5s | 12-20/min |
| PVM Compilation | 10-50ms | 1000+/sec |
| PVM Execution | 1-100ms | 500-10000/sec |

### Optimization Tips

1. **Caching**: Cache compiled PVM programs
2. **Batching**: Batch multiple IR generations
3. **Pooling**: Use database connection pooling
4. **Streaming**: Use streaming for large workflows
5. **Parallelization**: Execute independent nodes in parallel

## Monitoring

### Health Checks

```bash
# Docker
docker exec ir-pvm /usr/local/bin/healthcheck

# Fly.io
flyctl ssh console --config fly.staging.toml -C "/usr/local/bin/healthcheck"
```

### Metrics

```elixir
# From IEx console
:observer.start()

# Check telemetry events
:telemetry.list_handlers([:prismatic_ir_pvm])

# Database stats
PrismaticIrPvm.Repo.query("SELECT * FROM pg_stat_activity")
```

## Troubleshooting

### Common Issues

**LLM API Errors**
```bash
# Check API key
echo $ANTHROPIC_API_KEY

# Test connection
curl https://api.anthropic.com/v1/messages \
  -H "x-api-key: $ANTHROPIC_API_KEY" \
  -H "Content-Type: application/json"
```

**Database Connection**
```bash
# Check connection
mix run -e "PrismaticIrPvm.Repo.query!(\"SELECT 1\")"

# Reset database
mix ecto.drop && mix ecto.create && mix ecto.migrate
```

**Memory Issues**
```bash
# Increase VM memory
export ERL_AFLAGS="+hms 32M"

# Monitor memory
:observer.start()
```

## Contributing

See [CONTRIBUTING.md](../../CONTRIBUTING.md) for contribution guidelines.

## License

See [LICENSE](../../LICENSE) for details.

## Resources

- [Deployment Guide](docs/DEPLOYMENT.md)
- [Architecture Documentation](docs/ARCHITECTURE.md)
- [API Reference](https://hexdocs.pm/prismatic_ir_pvm)
- [Elixir Guides](https://elixir-lang.org/getting-started/introduction.html)
- [Phoenix Framework](https://www.phoenixframework.org/)

## Support

- GitHub Issues: [Issues](https://github.com/your-org/prismatic-platform/issues)
- Email: support@prismatic-platform.com
- Docs: [Documentation](https://docs.prismatic-platform.com)

## AIAD Integration

### Related Agents
- **[ir-compiler-specialist](.aiad/agents/)** - IR compilation expertise
- **[pvm-executor-agent](.aiad/agents/)** - PVM execution coordination
- **[workflow-orchestrator](.aiad/agents/)** - Workflow management

### Related Commands
- **/ir-generate** - Generate IR from natural language
- **/ir-validate** - Validate IR programs
- **/pvm-compile** - Compile IR to PVM bytecode
- **/pvm-execute** - Execute PVM programs

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **NABLA Integration** - Epistemic uncertainty handling
- **Darwinization** - Evolutionary workflow optimization

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Logic Prolog](../prismatic_logic_prolog/README.md)** - Inference engine
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade AI Infrastructure*

**Version**: 0.1.0
**Last Updated**: 2024-11-14
**Maintainer**: Prismatic Platform Team

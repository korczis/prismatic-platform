# CLAUDE.md - prismatic_ir_pvm

**Version**: 1.0.0
**Last Updated**: 2025-12-16
**App Statistics**: 170 modules | ~78,147 LOC | 109 test files | Five-stage compiler pipeline

---

## Application Overview

`prismatic_ir_pvm` (Intermediate Representation / Process Virtual Machine) is a **revolutionary compilation framework** that transforms natural language descriptions into executable bytecode. It's the core engine behind Prismatic Platform's workflow automation capabilities.

### Key Features

- **Five-Stage Compiler** - HIR → MIR → LIR → PVM → Execution
- **LLM Integration** - Claude, GPT-4, Ollama, LM Studio support
- **MCP Protocol** - Model Context Protocol for tool execution
- **Darwinization** - Evolutionary workflow optimization
- **Mycelium Network** - Multi-agent coordination and propagation
- **Fair Scheduling** - Priority-aware task scheduling with cost budgeting

---

## Architecture

### Compilation Pipeline

```
Natural Language
      ↓
┌─────────────────────────────────────────────┐
│ HIR (High-level IR)                         │
│ - Workflow intent + strategy                │
│ - Goal, inputs, outputs                     │
└─────────────────────────────────────────────┘
      ↓
┌─────────────────────────────────────────────┐
│ MIR (Mid-level IR)                          │
│ - Phases + operations                       │
│ - Cost estimates                            │
└─────────────────────────────────────────────┘
      ↓
┌─────────────────────────────────────────────┐
│ LIR (Low-level IR)                          │
│ - DAG with nodes + edges                    │
│ - Dependency graph                          │
└─────────────────────────────────────────────┘
      ↓
┌─────────────────────────────────────────────┐
│ PVM (Process Virtual Machine)               │
│ - Bytecode instructions                     │
│ - READ, WRITE, CALL, BRANCH, LOOP          │
└─────────────────────────────────────────────┘
      ↓
Runtime Execution → Results + Audit Trail
```

### Module Structure

```
lib/
├── hir/                    # High-level IR
│   ├── workflow.ex         # Intent representation
│   └── compiler.ex         # HIR → MIR compiler
├── mir/                    # Mid-level IR
│   ├── plan.ex             # Execution plan
│   └── compiler.ex         # MIR → LIR compiler
├── lir/                    # Low-level IR
│   ├── case.ex             # DAG representation
│   ├── node.ex             # Graph nodes
│   ├── edge.ex             # Graph edges
│   └── validator.ex        # Structure validation
├── ir/                     # IR Core
│   ├── case.ex             # Declarative DAG workflow
│   ├── validator.ex        # Multi-layer validation
│   ├── linter.ex           # Best practices
│   ├── serializer.ex       # JSON/YAML persistence
│   ├── flow_analysis.ex    # Graph analysis
│   └── artifact_binding.ex # Input/output tracking
├── pvm/                    # Process Virtual Machine
│   ├── program.ex          # Bytecode container
│   ├── compiler.ex         # IR → Bytecode
│   ├── instruction.ex      # Instruction set
│   ├── executor.ex         # Fetch-decode-execute
│   ├── runtime.ex          # State management
│   ├── scheduler.ex        # Fair scheduling
│   ├── checkpoint.ex       # Execution snapshots
│   └── circuit_breaker.ex  # Fault tolerance
├── llm/                    # LLM Integration
│   ├── client_behaviour.ex # Provider protocol
│   ├── claude_client.ex    # Anthropic Claude
│   ├── gpt4_client.ex      # OpenAI GPT-4
│   ├── ollama_client.ex    # Ollama local
│   ├── ir_generator.ex     # NL → IR generation
│   └── mcp_integration.ex  # MCP support
├── darwinization/          # Evolutionary Optimization
│   ├── darwin_engine.ex    # Core evolution
│   ├── lineage.ex          # Lineage tracking
│   ├── fitness.ex          # Fitness evaluation
│   └── mendel/             # Genetic algorithms
├── ir_pipeline/            # Pipeline Orchestration
│   ├── ir_pipeline.ex      # Main orchestrator
│   ├── mycelium_coordinator.ex
│   └── unified_pipeline.ex
└── prismatic_ir_pvm/       # Application Core
    ├── application.ex      # Supervisor tree
    ├── repo.ex             # Ecto repository
    ├── cache.ex            # ETS caching
    └── workflow_executor.ex # High-level API
```

---

## Public API

### Pipeline Orchestration

```elixir
# Execute from natural language
IRPipeline.execute_from_intent("Investigate target X", opts)

# Execute pre-compiled IR
IRPipeline.execute_ir_case(ir_case, opts)

# Execute with mycelium coordination
IRPipeline.execute_pvm_with_mycelium(pvm, opts)

# Compile only (no execution)
IRPipeline.compile_only("Create investigation workflow", opts)

# Estimate cost/time
IRPipeline.estimate("Comprehensive OSINT analysis", opts)
```

### IR API

```elixir
# Create IR case
case = IR.Case.new("case_001", "Investigation workflow")

# Add nodes and edges
case = IR.Case.add_node(case, %IR.Node{
  id: "node_1",
  action: :search,
  inputs: ["target"],
  outputs: ["results"]
})

case = IR.Case.add_edge(case, %IR.Edge{
  source: "node_1",
  target: "node_2",
  type: :data_flow
})

# Validation & linting
{:ok, _} = IR.Validator.validate(case)
{:ok, warnings} = IR.Linter.lint(case)

# Serialization
json = IR.Serializer.to_json(case)
{:ok, case} = IR.Serializer.from_json(json)

# Flow analysis
false = IR.FlowAnalysis.has_cycle?(case)
```

### PVM API

```elixir
# Compile IR to bytecode
{:ok, program} = PVM.Compiler.compile(ir_case)

# Execute program
{:ok, result} = PVM.Executor.execute(program, opts)

# Create runtime manually
runtime = PVM.Runtime.new(program)
{:ok, runtime} = PVM.Executor.step(runtime)

# Scheduling
scheduled = PVM.Scheduler.schedule(instructions)

# Checkpointing
snapshot = PVM.StateManager.snapshot(runtime)
```

### LLM API

```elixir
# Generate IR from natural language
{:ok, ir_case} = LLM.IRGenerator.generate("Investigate John Doe")

# OSINT-specific generation
{:ok, ir_case} = LLM.OsintIRGenerator.generate_osint("target@email.com", :deep)

# Use specific provider
{:ok, ir_case} = LLM.ClaudeClient.generate_ir("Create workflow")

# Rate limiting
:ok = LLM.RateLimiter.acquire_token(:anthropic)
```

### High-Level Workflow API

```elixir
# Simple execution
{:ok, result} = PrismaticIrPvm.WorkflowExecutor.execute(workflow, inputs)

# Create and execute
{:ok, result} = PrismaticIrPvm.Workflows.create_and_execute(
  "Comprehensive due diligence on Company XYZ",
  %{company: "XYZ Corp"}
)
```

---

## Configuration

### Application Config

```elixir
# config/config.exs

# LLM Configuration
config :prismatic_ir_pvm,
  llm_provider: System.get_env("LLM_PROVIDER", "anthropic"),
  llm_max_retries: 3,
  llm_timeout_ms: 30_000,
  llm_rate_limit_per_minute: 50

# Database Configuration
config :prismatic_ir_pvm, PrismaticIrPvm.Repo,
  database: System.get_env("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE", "10"))

# MCP Configuration
config :prismatic_ir_pvm,
  mcp_enabled: true,
  mcp_registry_path: "priv/mcp_registry"

# PVM Configuration
config :prismatic_ir_pvm, :pvm,
  max_execution_time_ms: 300_000,
  max_memory_mb: 512,
  default_parallelism: 4

# Darwinization
config :prismatic_ir_pvm, :darwinization,
  enabled: true,
  population_size: 20,
  mutation_rate: 0.15,
  crossover_rate: 0.30
```

### Supervision Tree

```
PrismaticIrPvm.Application
├── PrismaticIrPvm.Repo
├── PrismaticIrPvm.Cache
├── PrismaticIrPvm.MyceliumIntegration
└── PVM.ExecutionSupervisor
    └── PVM.RuntimeRegistry
```

---

## PVM Instruction Set

### Available Instructions

| Instruction | Description | Arguments |
|-------------|-------------|-----------|
| `READ` | Read from register/memory | `source, dest` |
| `WRITE` | Write to register/memory | `value, dest` |
| `CALL` | Execute function/tool | `func, args, result` |
| `BRANCH` | Conditional jump | `condition, true_label, false_label` |
| `LOOP` | Loop construct | `count, body_label` |
| `PARALLEL` | Parallel execution | `branches` |
| `JOIN` | Wait for parallel completion | `branch_ids` |
| `CHECKPOINT` | Save execution state | `checkpoint_id` |
| `RETURN` | Return result | `value` |

### Example Program

```elixir
%PVM.Program{
  instructions: [
    %PVM.Instruction{op: :READ, args: ["input", "r0"]},
    %PVM.Instruction{op: :CALL, args: [:search, ["r0"], "r1"]},
    %PVM.Instruction{op: :BRANCH, args: ["r1.empty?", "not_found", "process"]},
    %PVM.Instruction{op: :CALL, args: [:analyze, ["r1"], "r2"]},
    %PVM.Instruction{op: :RETURN, args: ["r2"]}
  ]
}
```

---

## Validation System

### IR Validation Chain

1. **Structural** - Unique IDs, valid references
2. **Artifact Consistency** - Input/output mapping
3. **Graph Properties** - Acyclicity, reachability
4. **Constraints** - Timeouts, retries, resource limits
5. **Type Safety** - Field validators, type guards

### Usage

```elixir
# Full validation
case IR.Validator.validate(ir_case) do
  {:ok, validated_case} -> # proceed
  {:error, errors} -> # handle errors
end

# Linting for best practices
{:ok, warnings} = IR.Linter.lint(ir_case)
Enum.each(warnings, &IO.warn/1)
```

---

## LLM Provider Support

### Supported Providers

| Provider | Module | Features |
|----------|--------|----------|
| Anthropic Claude | `LLM.ClaudeClient` | Full support, tool use |
| OpenAI GPT-4 | `LLM.GPT4Client` | Full support |
| Ollama | `LLM.OllamaClient` | Local models |
| LM Studio | `LLM.LMStudioClient` | Local models |
| Generic | `LLM.LocalClient` | Custom endpoints |

### Custom Provider

```elixir
defmodule MyLLM.CustomClient do
  @behaviour LLM.ClientBehaviour

  @impl true
  def generate_ir(description, opts) do
    # Implementation
  end

  @impl true
  def execute_tool(tool_name, args, opts) do
    # Implementation
  end
end
```

---

## Darwinization (Evolutionary Optimization)

### How It Works

1. **Population** - Multiple workflow variants
2. **Fitness Evaluation** - Execution time, accuracy, cost
3. **Selection** - Tournament selection of best performers
4. **Crossover** - Combine successful patterns
5. **Mutation** - Introduce variations
6. **Evolution** - Iterate until convergence

### Usage

```elixir
# Enable darwinization for a workflow
{:ok, evolved_workflow} = Darwinization.DarwinEngine.evolve(
  workflow,
  generations: 50,
  population_size: 20,
  fitness_fn: &my_fitness_function/1
)

# Track lineage
lineage = Darwinization.Lineage.get_ancestry(workflow)
```

---

## Mycelium Integration

### Multi-Agent Coordination

```elixir
# Initialize mycelium context
context = IRPipeline.MyceliumCoordinator.init_context(opts)

# Execute with agent coordination
{:ok, result} = IRPipeline.execute_pvm_with_mycelium(pvm, %{
  mycelium_context: context,
  agent_allocation: :auto,
  result_aggregation: :merge
})

# Propagate results across network
IRPipeline.MyceliumCoordinator.propagate_results(context, results)
```

---

## Testing

### Test Structure

```
test/
├── llm/                    # LLM provider tests
│   ├── claude_client_test.exs
│   ├── ir_generator_test.exs
│   └── rate_limiter_test.exs
├── ir/                     # IR validation tests
│   ├── validator_test.exs
│   ├── linter_test.exs
│   └── serializer_test.exs
├── pvm/                    # PVM execution tests
├── darwinization/          # Evolution tests
├── integration/            # E2E tests
└── property/               # Property-based tests
```

### Running Tests

```bash
# All tests
mix test

# Specific app
mix test apps/prismatic_ir_pvm/test

# With coverage
mix test --cover

# Property tests only
mix test test/property/
```

---

## Dependencies

### Umbrella Dependencies

- `prismatic_mcp` - MCP protocol support
- `prismatic_core` - Shared utilities
- `prismatic_storage` - Persistence layer

### External Dependencies

- `jason` (~> 1.4) - JSON encoding
- `req` (~> 0.5) - HTTP requests
- `ecto_sql` (~> 3.12) - Database
- `poolboy` (~> 1.5) - Connection pooling
- `stream_data` (~> 1.1) - Property testing

---

## Performance Considerations

### Optimization Tips

1. **Use checkpointing** for long-running workflows
2. **Enable parallelism** where nodes are independent
3. **Cache compiled programs** for repeated executions
4. **Use darwinization** to optimize frequently-used workflows
5. **Monitor memory** with PVM.MemoryAnalyzer

### Benchmarks

| Operation | Time | Memory |
|-----------|------|--------|
| IR Compilation | 10-50ms | 1-5MB |
| PVM Compilation | 5-20ms | 0.5-2MB |
| Simple Execution | 100-500ms | 10-50MB |
| Complex Workflow | 1-30s | 50-500MB |

---

## Troubleshooting

### Common Issues

**IR validation fails**
```elixir
# Check specific errors
{:error, errors} = IR.Validator.validate(case)
IO.inspect(errors, label: "Validation errors")
```

**LLM timeout**
```elixir
# Increase timeout
opts = [timeout: 60_000, retries: 5]
LLM.IRGenerator.generate(description, opts)
```

**PVM execution stuck**
```elixir
# Enable debugging
PVM.Executor.execute(program, debug: true)
```

---

## Related Documentation

- [MCP Integration](../prismatic_mcp/CLAUDE.md)
- [Storage Layer](../prismatic_storage/CLAUDE.md)
- [Agent System](../prismatic_agents/CLAUDE.md)
- [Architecture Overview](../../docs/architecture/IR_PVM_ARCHITECTURE.md)

---

*Documentation generated for Prismatic Platform IR/PVM compilation framework.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

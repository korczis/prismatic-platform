# CLAUDE.md - Prismatic Core

## Overview

`prismatic_core` is the foundational shared library for the Prismatic Platform, providing common functionality, schemas, behaviors, and utilities used across all Prismatic applications. It serves as the single source of truth for shared abstractions and ensures consistency throughout the platform.

## Purpose

This library provides:

- **Shared Schemas** - Common data structures for LLM, Storage, and Agent domains
- **Unified Behaviors** - Consistent interfaces for Storage, LLM, and Agent implementations
- **Core Utilities** - UUID generation, logging, configuration, and telemetry helpers
- **Type Definitions** - Comprehensive type system for platform-wide consistency
- **Test Infrastructure** - Shared test patterns and helpers
- **Monte Carlo Engine** - Probabilistic simulations, risk analysis, and uncertainty quantification

## Architecture

### Key Components

#### 1. Schemas (`PrismaticCore.Schema`)

Domain-specific Ecto schemas for shared data structures:

**LLM Domain:**
- `PrismaticCore.Schema.LLM.Agent` - LLM agent configurations
- `PrismaticCore.Schema.LLM.Memory` - Memory management (short/long/vector/episodic)
- `PrismaticCore.Schema.LLM.Prompt` - Prompt templates with variables

**Storage Domain:**
- `PrismaticCore.Schema.Storage.Adapter` - Storage adapter configurations

**Agent Domain:**
- `PrismaticCore.Schema.Agent.Registry` - Agent registration and discovery
- `PrismaticCore.Schema.Agent.Execution` - Task execution tracking

#### 2. Behaviors (`PrismaticCore.Behaviour`)

Standardized interfaces for platform components:

**Storage Behavior:**
```elixir
@behaviour PrismaticCore.Behaviour.Storage

# Required callbacks
def get(adapter, key), do: # implementation
def put(adapter, key, value), do: # implementation
def delete(adapter, key), do: # implementation
def exists?(adapter, key), do: # implementation
def get_batch(adapter, keys), do: # implementation
def put_batch(adapter, items), do: # implementation
def delete_batch(adapter, keys), do: # implementation
def health_check(adapter), do: # implementation
def stats(adapter), do: # implementation
```

**LLM Behavior:**
```elixir
@behaviour PrismaticCore.Behaviour.LLM

# Required callbacks
def chat(config, messages, options), do: # implementation
def stream(config, messages, options), do: # implementation
def embed(config, text), do: # implementation
def health_check(config), do: # implementation
def list_models(config), do: # implementation
```

**Agent Behavior:**
```elixir
@behaviour PrismaticCore.Behaviour.Agent

# Required callbacks
def start_link(opts), do: # implementation
def handle_task(agent, task), do: # implementation
def get_capabilities(agent), do: # implementation
def health_check(agent), do: # implementation
def get_status(agent), do: # implementation
```

#### 3. Utilities (`PrismaticCore.Utils`)

Essential helper modules for common operations:

**UUID Generation:**
```elixir
# Deterministic UUIDs for consistency
uuid = PrismaticCore.Utils.UUID.from_string("identifier")
osint_uuid = PrismaticCore.Utils.UUID.from_osint_path("data/sources/ares.md")
prompt_uuid = PrismaticCore.Utils.UUID.from_prompt("analysis-prompt", 1)
agent_uuid = PrismaticCore.Utils.UUID.from_agent("coordinator", "osint")
```

**Structured Logging:**
```elixir
# Context-aware logging with metadata
PrismaticCore.Utils.Logging.info("Operation completed", %{
  operation: "data_migration",
  duration_ms: 1250,
  records_processed: 1000
})

# Performance measurement
{result, duration} = PrismaticCore.Utils.Logging.measure(fn ->
  expensive_operation()
end, operation: "data_processing")
```

**Configuration Management:**
```elixir
# Environment-specific configuration
config = PrismaticCore.Utils.Config.get(:my_app, :database, %{
  pool_size: 10,
  timeout: 5000
})

# Configuration validation
{:ok, validated} = PrismaticCore.Utils.Config.validate(:database, config, [
  {:pool_size, :integer, min: 1, max: 100},
  {:timeout, :integer, min: 1000}
])
```

**Telemetry Integration:**
```elixir
# Event emission with measurements
PrismaticCore.Utils.Telemetry.emit(
  [:prismatic, :core, :operation, :complete],
  %{duration: 1250, records: 100},
  %{operation_type: "migration", success: true}
)

# Performance spans
{result, measurements} = PrismaticCore.Utils.Telemetry.span(
  [:prismatic, :storage, :query],
  %{adapter: "ets", query_type: "batch"},
  fn -> perform_query() end
)
```

#### 4. Types (`PrismaticCore.Types`)

Comprehensive type definitions for platform consistency:

```elixir
import PrismaticCore.Types

@spec process_storage_operation(storage_key(), storage_value()) :: result()
def process_storage_operation(key, value) do
  # Type-safe implementation
end

@spec handle_llm_request(llm_messages(), options()) :: result(llm_response())
def handle_llm_request(messages, options) do
  # Type-safe implementation
end
```

#### 5. Monte Carlo Engine (`PrismaticCore.MonteCarlo`)

High-performance probabilistic simulation engine for risk analysis and uncertainty quantification:

**Distribution Sampling:**
```elixir
alias PrismaticCore.MonteCarlo

# Single samples
MonteCarlo.sample(:uniform, min: 0, max: 100)
MonteCarlo.sample(:normal, mean: 100, std: 15)
MonteCarlo.sample(:beta, alpha: 2, beta: 5)
MonteCarlo.sample(:exponential, lambda: 0.1)
MonteCarlo.sample(:poisson, lambda: 5)
MonteCarlo.sample(:bernoulli, p: 0.7)

# Batch sampling
samples = MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 1)
```

**Monte Carlo Simulation:**
```elixir
# Define simulation function
simulation_fn = fn iteration, params ->
  market = MonteCarlo.sample(:normal, mean: params.return, std: params.vol)
  params.initial * (1 + market)
end

# Execute simulation
{:ok, result} = MonteCarlo.simulate(
  simulation_fn,
  %{initial: 1_000_000, return: 0.08, vol: 0.20},
  iterations: 10_000,
  parallel: true
)

# Access statistics
result.statistics.mean
result.statistics.percentile_95
```

**Risk Metrics:**
```elixir
samples = MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 0.2)

# Value at Risk (5% worst case)
var_95 = MonteCarlo.value_at_risk(samples, 0.95)

# Expected Shortfall / CVaR
cvar_95 = MonteCarlo.expected_shortfall(samples, 0.95)
```

**Convergence Detection:**
```elixir
{:ok, result} = MonteCarlo.simulate_until_converged(
  simulation_fn,
  params,
  convergence_threshold: 0.01,
  min_iterations: 100,
  max_iterations: 100_000
)
```

**Sensitivity Analysis:**
```elixir
{:ok, results} = MonteCarlo.sensitivity_analysis(
  simulation_fn,
  base_params,
  :volatility,
  [0.1, 0.15, 0.2, 0.25, 0.3],
  iterations: 5_000
)
```

**Streaming Simulations:**
```elixir
alias PrismaticCore.MonteCarlo.Streaming

# Start streaming simulation
{:ok, stream_id} = Streaming.start_stream(
  simulation_fn,
  params,
  batch_size: 100,
  interval_ms: 50,
  pubsub_topic: "monte_carlo:dashboard"
)

# Subscribe to updates
Streaming.subscribe(stream_id)

# Receive in process mailbox
receive do
  {:monte_carlo_update, ^stream_id, update} ->
    IO.puts("Mean: #{update.statistics.mean}")
end
```

**Mix Task:**
```bash
# Run simulations from command line
mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000
mix monte_carlo risk --var 0.99 --iterations 50000
mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05
mix monte_carlo benchmark
```

## Usage Patterns

### Application Integration

Add to your application's `mix.exs`:

```elixir
defp deps do
  [
    {:prismatic_core, in_umbrella: true},
    # other dependencies...
  ]
end
```

### Schema Usage

```elixir
# Create LLM agent configuration
agent_changeset = PrismaticCore.Schema.LLM.Agent.changeset(%PrismaticCore.Schema.LLM.Agent{}, %{
  name: "GPT-4 Coordinator",
  provider: :openai,
  model: "gpt-4",
  system_prompt: "You are a helpful coordination assistant.",
  memory_policy: %{
    type: :vector,
    max_memories: 1000,
    similarity_threshold: 0.8
  }
})

# Create agent execution record
execution = PrismaticCore.Schema.Agent.Execution.create(
  agent_id,
  "task-123",
  "osint_analysis",
  %{target: "example.com", analysis_type: "domain_intel"}
)
```

### Behavior Implementation

```elixir
defmodule MyStorageAdapter do
  @behaviour PrismaticCore.Behaviour.Storage
  use PrismaticCore.Behaviour.Storage  # Gets default implementations

  @impl true
  def get(adapter, key) do
    # Custom implementation
    case :ets.lookup(adapter.table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def put(adapter, key, value) do
    :ets.insert(adapter.table, {key, value})
    :ok
  end

  # ... other required implementations
end
```

### Utility Integration

```elixir
defmodule MyApp.DataProcessor do
  alias PrismaticCore.Utils.{UUID, Logging, Telemetry}

  def process_data(data) do
    # Generate deterministic ID
    id = UUID.from_string("data:#{data.identifier}")

    # Log with context
    Logging.with_context(%{data_id: id, user_id: data.user_id}, fn ->
      # Measure performance
      {result, duration} = Telemetry.span(
        [:my_app, :data, :process],
        %{data_type: data.type},
        fn -> do_processing(data) end
      )

      Logging.info("Data processed successfully", %{
        duration_ms: duration / 1000,
        records_processed: length(result)
      })

      result
    end)
  end
end
```

## Testing

### Test Infrastructure

The core includes comprehensive test patterns:

```elixir
defmodule MyModuleTest do
  use ExUnit.Case
  doctest MyModule

  test "validates shared functionality" do
    # Test using core utilities
    uuid = PrismaticCore.Utils.UUID.from_string("test")
    assert PrismaticCore.Utils.UUID.valid_uuid?(uuid)
  end
end
```

### Running Tests

```bash
# Run core tests
mix test

# Run with coverage
mix test --cover

# Run specific test files
mix test test/prismatic_core/utils/uuid_test.exs
```

## Configuration

### Application Configuration

```elixir
# config/config.exs
config :prismatic_core,
  environment: Mix.env(),
  telemetry: [
    enabled: true,
    detailed: false
  ],
  logging: [
    level: :info,
    structured: true
  ]
```

### Development Configuration

```elixir
# config/dev.exs
config :prismatic_core,
  logging: [
    level: :debug,
    structured: true
  ],
  telemetry: [
    enabled: true,
    detailed: true
  ]
```

## Performance Characteristics

### Memory Usage

- **Minimal overhead**: Core utilities have minimal memory footprint
- **Efficient schemas**: Ecto schemas with optimized field access
- **Smart caching**: Configuration and UUID caching where appropriate

### Execution Performance

- **Fast UUID generation**: Optimized SHA-256 based deterministic UUIDs
- **Efficient logging**: Structured logging with minimal overhead
- **Optimized telemetry**: Low-overhead event emission and measurement

### Scalability

- **Stateless design**: All utilities are stateless for horizontal scaling
- **Process-safe**: Safe for use across multiple processes and nodes
- **Resource efficient**: Designed for high-concurrency environments

## Dependencies

### Required Dependencies

- `ecto_sql` - Database schemas and changesets
- `jason` - JSON encoding/decoding
- `phoenix_pubsub` - Event broadcasting for configuration changes

### Optional Dependencies

- `telemetry` - Metrics and monitoring (recommended)
- `flow` - Streaming data processing
- `gen_stage` - Backpressure handling

## Development Guidelines

### Adding New Schemas

1. **Create schema module** in appropriate domain directory
2. **Define changeset functions** with proper validation
3. **Add comprehensive tests** including property-based tests
4. **Update main module** to include in schema list
5. **Document thoroughly** with examples and use cases

### Adding New Utilities

1. **Follow naming conventions** (`PrismaticCore.Utils.ModuleName`)
2. **Include comprehensive documentation** with examples
3. **Add extensive tests** including doctests
4. **Consider performance implications** for high-frequency usage
5. **Emit telemetry events** for monitoring

### Adding New Behaviors

1. **Define clear callback specifications** with types
2. **Provide default implementations** where sensible
3. **Include utility functions** for common patterns
4. **Create comprehensive contract tests** for implementations
5. **Document extensively** with implementation examples

## Migration from Existing Code

### Step 1: Identify Shared Code

Look for:
- Duplicate utility functions across apps
- Similar data structures and schemas
- Common interface patterns
- Repeated configuration patterns

### Step 2: Extract to Core

1. **Move utilities** to `PrismaticCore.Utils`
2. **Consolidate schemas** into domain-specific modules
3. **Define behaviors** for common interfaces
4. **Update dependencies** in consuming apps

### Step 3: Update Consumers

1. **Replace direct calls** with core module calls
2. **Update imports and aliases** to use core modules
3. **Implement new behaviors** if applicable
4. **Run comprehensive tests** to ensure compatibility

## Monitoring and Observability

### Telemetry Events

The core emits standardized telemetry events:

```elixir
# UUID generation
[:prismatic, :core, :uuid, :generation, :stop]

# Configuration operations
[:prismatic, :core, :config, :load, :stop]
[:prismatic, :core, :config, :validate, :stop]

# Logging operations
[:prismatic, :core, :logging, :operation, :stop]
```

### Health Checks

```elixir
# Check core functionality
PrismaticCore.info()  # Returns status of all components

# Validate configuration
PrismaticCore.Utils.Config.validate(:my_app, config, validation_spec)

# Test UUID generation
PrismaticCore.Utils.UUID.valid_uuid?(test_uuid)
```

## Security Considerations

### Data Handling

- **Sensitive data filtering** in logging utilities
- **Secure configuration** management with environment variables
- **UUID collision resistance** through SHA-256 hashing

### Access Control

- **Process isolation** for different components
- **Registry-based** service discovery with proper authentication
- **Telemetry data** filtering to prevent information leakage

## Future Roadmap

### Planned Features

- **Enhanced type system** with compile-time validation
- **Advanced caching** for frequently accessed data
- **Distributed coordination** utilities for multi-node deployments
- **Performance profiling** utilities for optimization

### Potential Enhancements

- **GraphQL schema** generation from Ecto schemas
- **OpenAPI specification** generation for behaviors
- **Automatic documentation** generation from types
- **Property-based testing** generators for all types

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall platform architecture
- **[Storage Implementation](../prismatic_storage/CLAUDE.md)** - Storage layer usage
- **[Web Interface](../prismatic_web/CLAUDE.md)** - Web application integration
- **[Agent System](../prismatic_agents/CLAUDE.md)** - Agent coordination usage

## Contributing

### Code Standards

- **Comprehensive documentation** for all public functions
- **Type specifications** for all function signatures
- **Doctests** for all documented examples
- **Property-based tests** for complex logic
- **Performance considerations** for utility functions

### Review Process

1. **API design review** for new behaviors and schemas
2. **Performance testing** for utilities and core functions
3. **Documentation review** for clarity and completeness
4. **Integration testing** with consuming applications
5. **Security review** for data handling and access patterns

---

_This documentation describes the core foundation library of the Prismatic Platform, providing shared functionality and abstractions used throughout the ecosystem._
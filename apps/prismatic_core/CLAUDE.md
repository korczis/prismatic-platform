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

High-performance probabilistic simulation engine for risk analysis and uncertainty quantification. This module provides a unified interface to `PrismaticMonteCarlo` for convenience within the prismatic_core context.

##### 5.1 Complete Distribution Catalog (25 Distributions)

**Continuous Distributions (15):**
| Distribution | Parameters | Description |
|--------------|-----------|-------------|
| `uniform` | `min`, `max` | Uniform distribution over [min, max] |
| `normal` | `mean`, `std` | Gaussian/Normal distribution |
| `exponential` | `rate` | Exponential distribution (memoryless) |
| `gamma` | `shape`, `scale` | Gamma distribution (shape k, scale theta) |
| `beta` | `alpha`, `beta` | Beta distribution on [0, 1] |
| `log_normal` | `mu`, `sigma` | Log-normal distribution (exp of normal) |
| `weibull` | `shape`, `scale` | Weibull distribution (reliability analysis) |
| `cauchy` | `location`, `scale` | Heavy-tailed, no mean |
| `pareto` | `scale`, `shape` | Power-law tail distribution |
| `chi_squared` | `df` | Chi-squared with degrees of freedom |
| `student_t` | `df` | Student's t-distribution |
| `f_distribution` | `df1`, `df2` | F-distribution (two df params) |
| `triangular` | `min`, `mode`, `max` | Triangular with peak at mode |
| `laplace` | `location`, `scale` | Double exponential distribution |
| `gumbel` | `location`, `scale` | Extreme value modeling |

**Discrete Distributions (7):**
| Distribution | Parameters | Description |
|--------------|-----------|-------------|
| `bernoulli` | `p` | Single trial (0 or 1) |
| `binomial` | `n`, `p` | n trials, success probability p |
| `poisson` | `lambda` | Count events in interval |
| `geometric` | `p` | Trials until first success |
| `negative_binomial` | `r`, `p` | Trials until r successes |
| `hypergeometric` | `population`, `successes`, `draws` | Sampling without replacement |
| `zipf` | `s`, `n` | Power-law rank distribution |

**Multivariate Distributions (2):**
| Distribution | Parameters | Description |
|--------------|-----------|-------------|
| `multinomial` | `n`, `probs` | Multi-category trials |
| `dirichlet` | `alpha` | Distribution over probability vectors |

**Circular Distributions (1):**
| Distribution | Parameters | Description |
|--------------|-----------|-------------|
| `von_mises` | `mu`, `kappa` | Directional/circular data |

##### 5.2 Distribution Sampling

```elixir
alias PrismaticCore.MonteCarlo

# Single samples from any distribution
MonteCarlo.sample(:uniform, min: 0, max: 100)
MonteCarlo.sample(:normal, mean: 100, std: 15)
MonteCarlo.sample(:beta, alpha: 2, beta: 5)
MonteCarlo.sample(:exponential, rate: 0.1)
MonteCarlo.sample(:poisson, lambda: 5)
MonteCarlo.sample(:bernoulli, p: 0.7)
MonteCarlo.sample(:triangular, min: 0, mode: 50, max: 100)
MonteCarlo.sample(:gamma, shape: 2, scale: 1.5)
MonteCarlo.sample(:weibull, shape: 2, scale: 10)
MonteCarlo.sample(:cauchy, location: 0, scale: 1)
MonteCarlo.sample(:pareto, scale: 1, shape: 2)
MonteCarlo.sample(:chi_squared, df: 5)
MonteCarlo.sample(:student_t, df: 10)
MonteCarlo.sample(:laplace, location: 0, scale: 1)
MonteCarlo.sample(:gumbel, location: 0, scale: 1)
MonteCarlo.sample(:von_mises, mu: 0, kappa: 2)

# Batch sampling (efficient for large sample sizes)
samples = MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 1)
```

##### 5.3 Statistical Functions

```elixir
# Compute comprehensive statistics on samples
stats = MonteCarlo.compute_statistics(samples)
stats.mean           # Arithmetic mean
stats.std_dev        # Standard deviation
stats.variance       # Sample variance
stats.min            # Minimum value
stats.max            # Maximum value
stats.median         # 50th percentile
stats.percentile_5   # 5th percentile
stats.percentile_25  # 25th percentile (Q1)
stats.percentile_75  # 75th percentile (Q3)
stats.percentile_95  # 95th percentile
stats.skewness       # Distribution skewness
stats.kurtosis       # Distribution kurtosis
stats.count          # Sample count
```

##### 5.4 Monte Carlo Simulation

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
result.samples            # Raw sample data
result.statistics.mean    # Expected value
result.statistics.std_dev # Volatility
result.statistics.percentile_95
result.execution_time_ms  # Performance tracking
```

##### 5.5 Risk Metrics

```elixir
samples = MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 0.2)

# Value at Risk (worst case at confidence level)
var_95 = MonteCarlo.value_at_risk(samples, 0.95)
var_99 = MonteCarlo.value_at_risk(samples, 0.99)

# Expected Shortfall / Conditional VaR (average of tail losses)
cvar_95 = MonteCarlo.expected_shortfall(samples, 0.95)

# Sharpe Ratio (risk-adjusted returns)
sharpe = MonteCarlo.sharpe_ratio(samples, risk_free_rate: 0.02)
```

##### 5.6 Convergence Detection

```elixir
{:ok, result} = MonteCarlo.simulate_until_converged(
  simulation_fn,
  params,
  convergence_threshold: 0.01,  # 1% relative change threshold
  min_iterations: 100,
  max_iterations: 100_000,
  check_interval: 1000
)

result.converged              # true/false
result.iterations_to_converge # Actual iterations used
result.final_std_error        # Standard error at convergence
```

##### 5.7 Sensitivity Analysis

```elixir
{:ok, results} = MonteCarlo.sensitivity_analysis(
  simulation_fn,
  base_params,
  :volatility,
  [0.1, 0.15, 0.2, 0.25, 0.3],
  iterations: 5_000
)

# Results include statistics for each parameter value
Enum.each(results, fn r ->
  IO.puts("Vol: #{r.param_value}, Mean: #{r.statistics.mean}")
end)
```

##### 5.8 Flow-Based Parallel Processing

```elixir
alias PrismaticCore.MonteCarlo.Flow, as: MCFlow

# Parallel simulation with optimal core utilization
{:ok, result} = MCFlow.simulate(
  simulation_fn,
  params,
  iterations: 1_000_000,
  stages: System.schedulers_online(),
  max_demand: 1000
)

# Windowed simulation for periodic statistics
{:ok, windows} = MCFlow.windowed_simulate(
  simulation_fn,
  params,
  iterations: 100_000,
  window_size: 10_000
)

# Custom reducer for streaming aggregation
{:ok, reduced} = MCFlow.reduce_simulate(
  simulation_fn,
  params,
  fn sample, acc -> update_stats(acc, sample) end,
  initial_stats(),
  iterations: 50_000
)

# Sensitivity analysis with Flow parallelization
{:ok, sens} = MCFlow.sensitivity_analysis(
  simulation_fn,
  base_params,
  :volatility,
  [0.1, 0.15, 0.2, 0.25, 0.3],
  iterations: 5000
)

# Create lazy Flow stream for on-demand sampling
stream = MCFlow.stream(simulation_fn, params, stages: 4)
```

##### 5.9 Streaming Simulations

```elixir
alias PrismaticCore.MonteCarlo.Streaming

# Start streaming simulation for real-time dashboards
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
    IO.puts("Running mean: #{update.statistics.mean}")
    IO.puts("Samples processed: #{update.total_samples}")
end

# Stop when done
Streaming.stop_stream(stream_id)
```

##### 5.10 Mix Task CLI

```bash
# Run simulations from command line
mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000

# Risk analysis
mix monte_carlo risk --var 0.99 --cvar 0.99 --iterations 50000

# Sensitivity analysis
mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05

# Performance benchmark
mix monte_carlo benchmark

# JSON output for integration
mix monte_carlo simulate -d normal -n 10000 -o json
```

##### 5.11 Integration with PrismaticMonteCarlo

For advanced features (protocols, behaviours, lambda combinators, tensor/GPU support, mycelial integration), use `PrismaticMonteCarlo` directly. See [prismatic_monte_carlo/CLAUDE.md](../prismatic_monte_carlo/CLAUDE.md) for:
- **6 Core Protocols**: Sampleable, Statistical, Transformable, Composable, Streamable, Inspectable
- **6 Core Behaviours**: Distribution, Sampler, Estimator, Simulator, RiskMetric, Convergence
- **Lambda Combinators**: Functional composition of distributions
- **Meta Layer**: Registry, Inspector, Schema, Validator
- **Tensor/GPU Support**: Nx/EXLA/Axon integration for GPU acceleration
- **Mycelial Integration**: Distributed simulations across the network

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

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

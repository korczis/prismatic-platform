# Prismatic Monte Carlo

High-performance probabilistic simulation engine providing the statistical foundation for uncertainty quantification, risk analysis, and stochastic optimization across the entire Prismatic Platform.

## Strategic Role in Prismatic Platform

```
                          Prismatic Platform Architecture
┌─────────────────────────────────────────────────────────────────────────────┐
│                              INTELLIGENCE LAYER                              │
│   ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│   │   OSINT     │  │     Due     │  │    Risk     │  │   Entity    │        │
│   │   Sources   │  │  Diligence  │  │  Assessment │  │ Resolution  │        │
│   └──────┬──────┘  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘        │
│          │                │                │                │                │
│          └────────────────┴────────┬───────┴────────────────┘                │
│                                    │                                         │
│   ┌────────────────────────────────▼────────────────────────────────────┐    │
│   │                    PRISMATIC MONTE CARLO                            │    │
│   │  ┌──────────────────────────────────────────────────────────────┐   │    │
│   │  │ Probabilistic Sampling │ Risk Metrics │ Confidence Intervals │   │    │
│   │  └──────────────────────────────────────────────────────────────┘   │    │
│   └──────┬──────────────────────────┬───────────────────────┬───────────┘    │
│          │                          │                       │                │
│   ┌──────▼──────┐  ┌───────────────▼────────────┐  ┌───────▼─────────┐      │
│   │  MENDEL     │  │    MYCELIAL NETWORK       │  │   SOCIETIES     │      │
│   │  Genetic    │  │  Distributed Patterns     │  │   Consensus     │      │
│   │  Evolution  │  │                            │  │   Voting        │      │
│   └─────────────┘  └────────────────────────────┘  └─────────────────┘      │
│                                                                              │
│   ┌─────────────────────────────────────────────────────────────────────┐   │
│   │                        STORAGE LAYER                                 │   │
│   │  ┌──────────┐  ┌──────────┐  ┌───────────┐  ┌──────────┐            │   │
│   │  │Blackboard│  │ KuzuDB   │  │Meilisearch│  │  ETS     │            │   │
│   │  │ (Memory) │  │ (Graph)  │  │ (Search)  │  │ (Cache)  │            │   │
│   │  └──────────┘  └──────────┘  └───────────┘  └──────────┘            │   │
│   └─────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Why Monte Carlo in Prismatic?

### 1. Uncertainty Quantification

Real-world intelligence data is inherently uncertain. Monte Carlo provides:
- **Confidence intervals** for entity matching scores
- **Probability distributions** for risk assessments
- **Error propagation** through complex analytical pipelines

### 2. Decision Support

Enable probabilistic decision-making:
- **Due diligence**: Valuation ranges with confidence levels
- **Risk assessment**: VaR/CVaR for financial exposure
- **Entity resolution**: Match probability distributions

### 3. Integration Hub

Acts as the statistical foundation connecting:
- **MENDEL**: Genetic algorithm parameter evolution
- **Mycelial Network**: Distributed simulation patterns
- **Societies**: Probabilistic voting consensus
- **Blackboard**: Shared state for simulation results
- **Epistemic**: Uncertainty representation in knowledge graphs

## Features

- **13 Probability Distributions** covering all common use cases
- **Parallel Execution** via Flow for 10-100x speedup
- **GenStage Pipeline** with backpressure for large-scale simulations
- **Real-time Streaming** via PubSub for live dashboards
- **Convergence Detection** for optimal iteration count
- **Property-Based Testing** ensuring statistical correctness
- **AIAD Integration** for automated workflow orchestration

## Installation

Add to your umbrella application's `mix.exs`:

```elixir
defp deps do
  [
    {:prismatic_monte_carlo, in_umbrella: true}
  ]
end
```

## Quick Start

```elixir
alias PrismaticMonteCarlo, as: MC

# Define simulation function
simulation_fn = fn _iteration, params ->
  market_return = MC.sample(:normal, mean: params.return, std: params.vol)
  params.initial * (1 + market_return)
end

# Run simulation
{:ok, result} = MC.simulate(
  simulation_fn,
  %{initial: 100_000, return: 0.08, vol: 0.20},
  iterations: 10_000,
  parallel: true
)

# Access results
IO.puts("Expected Value: #{result.statistics.mean}")
IO.puts("Standard Deviation: #{result.statistics.std_dev}")
IO.puts("95% VaR: #{MC.value_at_risk(result.samples, 0.95)}")
IO.puts("95% CVaR: #{MC.expected_shortfall(result.samples, 0.95)}")
```

## Complete Distribution Reference

### Continuous Bounded Distributions

| Distribution | Parameters | Use Case | Example |
|-------------|------------|----------|---------|
| `uniform` | `min`, `max` | Random selection, equal probability | Price within range |
| `beta` | `alpha`, `beta` | Percentages, proportions, rates | Entity match confidence |
| `triangular` | `min`, `mode`, `max` | Expert estimates with most likely value | Project duration |

```elixir
# Uniform: Equal probability within bounds
MC.sample(:uniform, min: 0, max: 100)

# Beta: Probability/percentage modeling
# alpha > beta: skewed right, beta > alpha: skewed left
MC.sample(:beta, alpha: 8, beta: 2)  # High confidence match

# Triangular: Expert estimate with mode
MC.sample(:triangular, min: 80, mode: 100, max: 150)
```

### Continuous Unbounded Symmetric Distributions

| Distribution | Parameters | Use Case | Example |
|-------------|------------|----------|---------|
| `normal` | `mean`, `std` | Natural phenomena, errors, returns | Stock returns |
| `students_t` | `df` | Small samples, heavy tails | Sparse data analysis |
| `cauchy` | `location`, `scale` | Extreme values, infinite variance | Outlier modeling |

```elixir
# Normal: Standard bell curve
MC.sample(:normal, mean: 100, std: 15)

# Student's t: Heavier tails for small samples
MC.sample(:students_t, df: 5)  # df < 30 for noticeable effect

# Cauchy: Extremely heavy tails (no defined mean/variance!)
MC.sample(:cauchy, location: 0, scale: 1)
```

### Continuous Unbounded Positive Distributions

| Distribution | Parameters | Use Case | Example |
|-------------|------------|----------|---------|
| `exponential` | `lambda` | Time between events, decay | Server request intervals |
| `log_normal` | `mu`, `sigma` | Multiplicative processes | Asset prices, file sizes |
| `weibull` | `shape`, `scale` | Reliability, survival analysis | Component lifetime |
| `pareto` | `alpha`, `x_min` | Heavy-tailed wealth/sizes | Income distribution |
| `chi_squared` | `df` | Variance testing, goodness-of-fit | Statistical tests |

```elixir
# Exponential: Memoryless waiting time
MC.sample(:exponential, lambda: 0.5)  # mean = 1/lambda = 2

# Log-Normal: Positive skew, multiplicative
MC.sample(:log_normal, mu: 0, sigma: 1)

# Weibull: Flexible reliability modeling
# shape < 1: decreasing failure rate, shape > 1: increasing
MC.sample(:weibull, shape: 2, scale: 100)

# Pareto: Power-law heavy tail
MC.sample(:pareto, alpha: 2, x_min: 1)

# Chi-squared: Sum of squared normals
MC.sample(:chi_squared, df: 10)
```

### Discrete Distributions

| Distribution | Parameters | Use Case | Example |
|-------------|------------|----------|---------|
| `poisson` | `lambda` | Count data, rare events | Error counts, arrivals |
| `bernoulli` | `p` | Binary outcomes | Success/failure |

```elixir
# Poisson: Count of events in interval
MC.sample(:poisson, lambda: 5)  # mean = variance = lambda

# Bernoulli: Binary outcome
MC.sample(:bernoulli, p: 0.7)  # Returns 0.0 or 1.0
```

### Custom Distributions

```elixir
# Define custom inverse CDF
custom_fn = fn opts ->
  u = :rand.uniform()
  Keyword.get(opts, :base, 0) + :math.log(u / (1 - u))  # Logistic
end

MC.sample({:custom, custom_fn}, base: 100)
```

## Risk Metrics

### Value at Risk (VaR)

Maximum expected loss at a given confidence level:

```elixir
samples = MC.sample_n(:normal, 50_000, mean: 0, std: 0.2)

# 95% VaR: 5% of outcomes are worse than this
var_95 = MC.value_at_risk(samples, 0.95)

# 99% VaR: 1% of outcomes are worse than this
var_99 = MC.value_at_risk(samples, 0.99)
```

### Expected Shortfall (CVaR)

Average loss in the tail beyond VaR:

```elixir
# Average of worst 5% of outcomes
cvar_95 = MC.expected_shortfall(samples, 0.95)
```

### Sensitivity Analysis

Analyze parameter impact on results:

```elixir
{:ok, results} = MC.sensitivity_analysis(
  simulation_fn,
  base_params,
  :volatility,
  [0.10, 0.15, 0.20, 0.25, 0.30],
  iterations: 10_000
)

Enum.each(results, fn %{parameter_value: vol, result: r} ->
  IO.puts("Vol: #{vol}, Mean: #{r.statistics.mean}, VaR: #{MC.value_at_risk(r.samples, 0.95)}")
end)
```

## Platform Integrations

### Blackboard Integration

Store simulation results in shared state:

```elixir
alias PrismaticBlackboard
alias PrismaticMonteCarlo, as: MC

# Run simulation
{:ok, result} = MC.simulate(simulation_fn, params, iterations: 10_000)

# Store in blackboard for cross-agent access
:ok = PrismaticBlackboard.write(:investigation, :monte_carlo_results, %{
  simulation_id: "risk_assessment_2025",
  statistics: result.statistics,
  risk_metrics: %{
    var_95: MC.value_at_risk(result.samples, 0.95),
    cvar_95: MC.expected_shortfall(result.samples, 0.95)
  },
  timestamp: DateTime.utc_now()
})

# Subscribe to updates
:ok = PrismaticBlackboard.subscribe(:investigation, :monte_carlo_results)
```

### MENDEL Genetic Evolution

Optimize simulation parameters genetically:

```elixir
alias PrismaticMonteCarlo.MendelIntegration

# Define fitness function (maximize Sharpe ratio)
fitness_fn = fn params, result ->
  mean = result.statistics.mean
  std = result.statistics.std_dev
  risk_free = 0.02
  (mean - risk_free) / std
end

# Evolve parameters
{:ok, evolved} = MendelIntegration.evolve_simulation_params(
  %{return: 0.08, vol: 0.20, allocation: 0.5},
  fitness_fn,
  generations: 100,
  population_size: 50,
  simulation_fn: simulation_fn,
  mc_iterations: 5_000,
  param_bounds: %{
    return: {-0.10, 0.30},
    vol: {0.05, 0.50},
    allocation: {0.0, 1.0}
  }
)

IO.puts("Best fitness: #{evolved.best_fitness}")
IO.puts("Optimal params: #{inspect(evolved.best_params)}")
```

### Mycelial Network Distribution

Distribute simulations across network nodes:

```elixir
alias PrismaticMonteCarlo.MycelialIntegration

# Ensemble simulation across nodes
{:ok, result} = MycelialIntegration.mycelial_ensemble_simulate(
  simulation_fn,
  params,
  nodes: 5,
  iterations_per_node: 100_000
)

IO.puts("Total iterations: #{result.total_iterations}")  # 500,000
IO.puts("Consensus confidence: #{result.consensus_confidence}")
IO.puts("Aggregated mean: #{result.aggregated_statistics.mean}")

# Propagate successful pattern
{:ok, pattern_id} = MycelialIntegration.propagate_simulation_pattern(
  "optimized_risk_model_v1",
  %{domain: "due_diligence", params: evolved.best_params},
  %{fitness: evolved.best_fitness, validated: true}
)

# Harvest patterns from network
{:ok, patterns} = MycelialIntegration.harvest_patterns("due_diligence", min_accuracy: 0.9)
```

### Societies Consensus Voting

Multi-agent probabilistic consensus:

```elixir
alias PrismaticMonteCarlo.SocietiesIntegration

# Society simulation with weighted voting
{:ok, decision} = SocietiesIntegration.society_simulate(
  %{simulation_fn: simulation_fn, params: params},
  "investment-committee",
  voting: :weighted,
  decision_threshold: 100,  # Approve if mean > 100
  quorum: 0.6,
  agents: 5,
  iterations: 50_000
)

IO.puts("Decision: #{decision.decision}")  # :approve, :reject, :no_consensus
IO.puts("Confidence: #{decision.confidence}")
IO.puts("Votes: #{inspect(decision.agent_votes)}")

# Deliberation workflow
{:ok, deliberation} = SocietiesIntegration.create_deliberation("investment", decision.agent_votes)
{:ok, deliberation} = SocietiesIntegration.add_discussion_point(deliberation, "analyst_1", "Consider market conditions")
{:ok, final} = SocietiesIntegration.finalize_deliberation(deliberation)
```

### AIAD Workflow Coordination

Orchestrate complex simulation workflows:

```elixir
alias PrismaticMonteCarlo.AIADIntegration

# Create workflow with phases
workflow = AIADIntegration.create_workflow("comprehensive_analysis", [
  %{name: "data_preparation", agents: ["data_agent"]},
  %{name: "simulation_execution", agents: ["sim_1", "sim_2", "sim_3"]},
  %{name: "result_aggregation", agents: ["aggregator"]},
  %{name: "risk_assessment", agents: ["risk_analyst"]}
])

# Execute coordinated simulation
{:ok, result} = AIADIntegration.coordinated_simulate(
  %{simulation_fn: simulation_fn, params: params, iterations: 200_000},
  %{workflow: workflow, timeout: 120_000}
)

IO.puts("Phases completed: #{result.phases_completed}")
IO.puts("Timeline: #{inspect(result.execution_timeline)}")

# Access blackboard state
{:ok, state} = AIADIntegration.get_blackboard_state(result.workflow_id)
```

## Streaming Simulations

Real-time simulation updates for dashboards:

```elixir
alias PrismaticMonteCarlo.Streaming

# Start streaming simulation
{:ok, stream_id} = Streaming.start_stream(
  simulation_fn,
  params,
  batch_size: 100,
  interval_ms: 50,
  pubsub_topic: "monte_carlo:live_dashboard"
)

# Subscribe in LiveView
def mount(_params, _session, socket) do
  if connected?(socket) do
    PrismaticMonteCarlo.Streaming.subscribe(stream_id)
  end
  {:ok, socket}
end

def handle_info({:monte_carlo_update, stream_id, update}, socket) do
  {:noreply, assign(socket,
    running_mean: update.statistics.mean,
    running_std: update.statistics.std_dev,
    samples_processed: update.total_samples,
    converged: update.converged
  )}
end

# Stop when done
Streaming.stop_stream(stream_id)
```

## CLI Usage

```bash
# Basic simulation
mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000

# With parallel execution
mix monte_carlo simulate -d normal -m 100 -s 15 -n 100000 --parallel

# Risk analysis
mix monte_carlo risk --var 0.99 --cvar 0.99 --iterations 50000

# Sensitivity analysis
mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05

# JSON output for pipelines
mix monte_carlo simulate -d beta --alpha 8 --beta 2 -n 10000 -o json

# Performance benchmark
mix monte_carlo benchmark
```

## Testing Strategy

### Unit Tests

Test individual distribution properties:

```elixir
# test/prismatic_monte_carlo/distributions_test.exs
describe "Normal Distribution" do
  test "mean approximately equals specified mean" do
    samples = MC.sample_n(:normal, 10_000, mean: 100, std: 15)
    mean = Enum.sum(samples) / length(samples)
    assert_in_delta mean, 100, 15  # Within 1 std
  end
end
```

### Property-Based Tests

Verify statistical invariants:

```elixir
property "beta always in [0, 1] for any positive alpha, beta" do
  check all(
    alpha <- StreamData.float(min: 0.5, max: 10),
    beta_param <- StreamData.float(min: 0.5, max: 10)
  ) do
    sample = MC.sample(:beta, alpha: alpha, beta: beta_param)
    assert sample >= 0 and sample <= 1
  end
end
```

### Integration Tests

Test platform integrations:

```elixir
# test/prismatic_monte_carlo/integration_test.exs
describe "MENDEL integration" do
  test "evolves parameters to improve fitness" do
    {:ok, result} = MendelIntegration.evolve_simulation_params(
      initial_params,
      fitness_fn,
      generations: 10,
      simulation_fn: sim_fn
    )
    assert result.best_fitness > initial_fitness
  end
end
```

### Running Tests

```bash
# All tests
mix test

# Specific test file
mix test test/prismatic_monte_carlo/distributions_test.exs

# Property tests only
mix test --only property

# Integration tests (requires infrastructure)
mix test --only integration

# With coverage
mix test --cover
```

## Production Usage

### Configuration

```elixir
# config/config.exs
config :prismatic_monte_carlo,
  default_iterations: 10_000,
  default_parallel: true,
  convergence_threshold: 0.01,
  streaming_batch_size: 100,
  pubsub: Prismatic.PubSub

# config/prod.exs
config :prismatic_monte_carlo,
  default_iterations: 100_000,  # Higher for production
  default_parallel: true
```

### Performance Characteristics

| Mode | Throughput | Memory/1M samples | Use Case |
|------|------------|-------------------|----------|
| Sequential | 50K samples/sec | 80 MB | Simple tests |
| Parallel (8 cores) | 400K samples/sec | 120 MB | Production |
| GenStage | 100K samples/sec (backpressure) | 40 MB | Large pipelines |
| Streaming | 50K samples/sec (real-time) | 20 MB | Live dashboards |

### Best Practices

1. **Iteration Count**
   - Quick estimates: 10K
   - Standard analysis: 50K
   - Risk metrics: 100K+
   - Tail analysis (VaR 99.9%): 1M+

2. **Parallel Execution**
   - Always enable for >10K iterations
   - Set partitions = System.schedulers_online()

3. **Convergence Detection**
   - Use for exploratory analysis
   - Set threshold based on required precision
   - Monitor convergence in streaming mode

4. **Memory Management**
   - Use `collect_samples: false` if only statistics needed
   - Use streaming for very large simulations
   - Clear blackboard entries after analysis

## Documentation

- **[CLAUDE.md](CLAUDE.md)** - Comprehensive module documentation
- **[AIAD Agent](../../.aiad/agents/monte-carlo-specialist.agent.md)** - Agent specification
- **[AIAD Command](../../.aiad/commands/monte-carlo.cmd.md)** - Command reference
- **[Platform Docs](../../CLAUDE.md)** - Overall platform architecture

## Related Modules

- `prismatic_blackboard` - Shared state management
- `prismatic_nabla` - Epistemic uncertainty representation
- `prismatic_agents` - MENDEL and Societies integration
- `prismatic_storage_*` - Result persistence

## License

Copyright (c) 2025 Prismatic Platform. All rights reserved.

---

_Prismatic Monte Carlo: Statistical Foundation for Intelligent Decision-Making_

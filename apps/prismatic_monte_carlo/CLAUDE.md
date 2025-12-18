# CLAUDE.md - Prismatic Monte Carlo

**Version**: 1.0.0
**Last Updated**: 2025-12-18

---

## Overview

`prismatic_monte_carlo` is a high-performance probabilistic simulation engine providing Monte Carlo methods for risk analysis, uncertainty quantification, and stochastic optimization. This dedicated umbrella application extracts and extends the Monte Carlo capabilities from `prismatic_core`, establishing it as the statistical computation foundation for the Prismatic Platform.

## Why Prismatic Monte Carlo?

### Strategic Value for Prismatic Platform

1. **Probabilistic Decision Intelligence**
   - OSINT investigations require confidence intervals, not point estimates
   - Due diligence assessments need risk quantification
   - Entity verification demands probability-based matching

2. **Unified Statistical Foundation**
   - Single source of truth for all probabilistic computations
   - Consistent statistical methods across 55+ apps
   - Standardized risk metrics (VaR, CVaR, Sharpe)

3. **Integration Architecture**
   - **MENDEL Integration**: Genetic algorithm parameter evolution
   - **Mycelial Network**: Distributed simulation patterns
   - **Societies Voting**: Probabilistic consensus mechanisms
   - **AIAD Coordination**: Multi-agent simulation workflows

4. **Performance at Scale**
   - Flow-based parallel processing (10-100x speedup)
   - GenStage backpressure handling for large simulations
   - Real-time streaming for live dashboards
   - Convergence detection for optimal iteration counts

## Architecture

### Core Components

```
prismatic_monte_carlo/
├── lib/
│   ├── prismatic_monte_carlo.ex          # Main API facade
│   ├── prismatic_monte_carlo/
│   │   ├── application.ex                 # OTP Application
│   │   ├── flow.ex                        # Parallel processing with Flow
│   │   ├── gen_stage.ex                   # Backpressure pipeline
│   │   ├── streaming.ex                   # Real-time streaming
│   │   ├── distributions.ex               # Probability distributions
│   │   ├── statistics.ex                  # Statistical analysis
│   │   ├── risk_metrics.ex                # VaR, CVaR, Sharpe
│   │   ├── convergence.ex                 # Convergence detection
│   │   ├── mendel_integration.ex          # Genetic evolution
│   │   ├── mycelial_integration.ex        # Network patterns
│   │   ├── societies_integration.ex       # Voting consensus
│   │   └── aiad_integration.ex            # Agent coordination
│   └── mix/
│       └── tasks/
│           └── monte_carlo.ex             # CLI interface
└── test/
    ├── prismatic_monte_carlo/
    │   ├── flow_test.exs                  # Flow tests
    │   ├── gen_stage_test.exs             # GenStage tests
    │   ├── streaming_test.exs             # Streaming tests
    │   ├── property_test.exs              # Property-based tests
    │   ├── advanced_property_tests_test.exs
    │   └── integration_test.exs           # Integration tests
    └── test_helper.exs
```

### Supervision Tree

```elixir
PrismaticMonteCarlo.Supervisor
└── PrismaticMonteCarlo.StreamingSupervisor (DynamicSupervisor)
    ├── StreamingSimulation[id_1]
    ├── StreamingSimulation[id_2]
    └── ...
```

## Key Features

### 1. Distribution Sampling

**Supported Distributions:**
- `uniform` - Uniform distribution (min, max)
- `normal` - Gaussian distribution (mean, std)
- `log_normal` - Log-normal distribution
- `beta` - Beta distribution (alpha, beta)
- `exponential` - Exponential distribution (lambda)
- `poisson` - Poisson distribution (lambda)
- `bernoulli` - Bernoulli distribution (p)
- `triangular` - Triangular distribution (min, mode, max)
- `custom` - User-defined inverse CDF

```elixir
alias PrismaticMonteCarlo, as: MC

# Single samples
MC.sample(:normal, mean: 100, std: 15)
MC.sample(:beta, alpha: 2, beta: 5)
MC.sample(:triangular, min: 0, mode: 50, max: 100)

# Batch sampling
samples = MC.sample_n(:normal, 10_000, mean: 0, std: 1)
```

### 2. Monte Carlo Simulation

```elixir
# Define simulation function
simulation_fn = fn iteration, params ->
  market_return = MC.sample(:normal, mean: params.return, std: params.vol)
  params.initial * (1 + market_return)
end

# Run simulation
{:ok, result} = MC.simulate(
  simulation_fn,
  %{initial: 1_000_000, return: 0.08, vol: 0.20},
  iterations: 100_000,
  parallel: true
)

# Access results
result.statistics.mean         # Expected value
result.statistics.std_dev      # Volatility
result.statistics.percentile_5 # 5th percentile
```

### 3. Risk Metrics

```elixir
samples = MC.sample_n(:normal, 50_000, mean: 0, std: 0.2)

# Value at Risk (worst case at confidence level)
var_95 = MC.value_at_risk(samples, 0.95)
var_99 = MC.value_at_risk(samples, 0.99)

# Expected Shortfall / Conditional VaR
cvar_95 = MC.expected_shortfall(samples, 0.95)

# Sharpe Ratio
sharpe = MC.sharpe_ratio(samples, risk_free_rate: 0.02)
```

### 4. Parallel Processing with Flow

```elixir
alias PrismaticMonteCarlo.Flow, as: MCFlow

# Parallel simulation with optimal core utilization
{:ok, result} = MCFlow.parallel_simulate(
  simulation_fn,
  params,
  iterations: 1_000_000,
  partitions: System.schedulers_online(),
  window_size: 10_000
)

# Per-partition statistics for distributed analysis
partition_stats = result.partition_statistics
```

### 5. GenStage Pipeline

```elixir
alias PrismaticMonteCarlo.GenStage, as: MCStage

# Start pipeline with backpressure
{:ok, pipeline} = MCStage.start_pipeline(
  simulation_fn,
  params,
  producer_rate: 1000,       # samples/second
  consumer_count: 4,
  buffer_size: 5000
)

# Subscribe to results
MCStage.subscribe(pipeline, self())
```

### 6. Real-time Streaming

```elixir
alias PrismaticMonteCarlo.Streaming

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

receive do
  {:monte_carlo_update, ^stream_id, update} ->
    IO.puts("Running mean: #{update.statistics.mean}")
    IO.puts("Samples processed: #{update.total_samples}")
end

# Stop when done
Streaming.stop_stream(stream_id)
```

### 7. Convergence Detection

```elixir
# Run until convergence
{:ok, result} = MC.simulate_until_converged(
  simulation_fn,
  params,
  convergence_threshold: 0.01,  # 1% relative change
  min_iterations: 1000,
  max_iterations: 1_000_000,
  check_interval: 1000
)

# Result includes convergence info
result.converged           # true/false
result.iterations_to_converge
result.final_std_error
```

### 8. Sensitivity Analysis

```elixir
# Analyze sensitivity to parameter changes
{:ok, results} = MC.sensitivity_analysis(
  simulation_fn,
  base_params,
  :volatility,
  [0.10, 0.15, 0.20, 0.25, 0.30],
  iterations: 10_000
)

# Results include statistics for each parameter value
Enum.each(results, fn r ->
  IO.puts("Vol: #{r.param_value}, Mean: #{r.statistics.mean}")
end)
```

## Platform Integrations

### MENDEL Genetic Evolution

```elixir
alias PrismaticMonteCarlo.MendelIntegration

# Evolve simulation parameters to optimize fitness
{:ok, result} = MendelIntegration.evolve_simulation_params(
  initial_params,
  fitness_fn,
  generations: 50,
  population_size: 100,
  mutation_rate: 0.1,
  crossover_rate: 0.8,
  simulation_fn: sim_fn,
  mc_iterations: 5_000,
  param_bounds: %{
    volatility: {0.05, 0.50},
    return: {-0.10, 0.30}
  }
)

result.best_params          # Optimal parameters
result.best_fitness         # Maximum fitness achieved
result.evolution_history    # Fitness progression
```

### Mycelial Network

```elixir
alias PrismaticMonteCarlo.MycelialIntegration

# Distributed ensemble simulation
{:ok, result} = MycelialIntegration.mycelial_ensemble_simulate(
  simulation_fn,
  params,
  nodes: 5,
  iterations_per_node: 100_000
)

result.total_iterations       # 500,000
result.aggregated_statistics  # Combined results
result.consensus_confidence   # Agreement level (0-1)

# Pattern propagation
{:ok, pattern_id} = MycelialIntegration.propagate_simulation_pattern(
  "volatility_model_v1",
  %{domain: "finance", params: optimized_params},
  %{accuracy: 0.95, validated: true}
)
```

### Societies Voting

```elixir
alias PrismaticMonteCarlo.SocietiesIntegration

# Multi-agent probabilistic consensus
{:ok, result} = SocietiesIntegration.society_simulate(
  %{simulation_fn: sim_fn, params: params},
  "investment-committee",
  voting: :weighted,           # or :democratic, :expert
  decision_threshold: 100,
  quorum: 0.6,
  agents: 5,
  iterations: 50_000
)

result.decision              # :approve, :reject, :no_consensus
result.confidence            # Confidence level
result.agent_votes           # Individual agent votes
result.deliberation_notes    # Reasoning traces
```

### AIAD Workflow Coordination

```elixir
alias PrismaticMonteCarlo.AIADIntegration

# Create coordinated workflow
workflow = AIADIntegration.create_workflow("risk_analysis", [
  %{name: "data_prep", agents: ["data_agent"]},
  %{name: "simulation", agents: ["sim_agent_1", "sim_agent_2", "sim_agent_3"]},
  %{name: "aggregation", agents: ["aggregator"]}
])

# Execute coordinated simulation
{:ok, result} = AIADIntegration.coordinated_simulate(
  %{simulation_fn: sim_fn, params: params, iterations: 100_000},
  %{workflow: workflow, timeout: 60_000}
)

result.workflow_id          # Workflow tracking ID
result.phases_completed     # Number of phases done
result.agent_results        # Per-agent results
result.execution_timeline   # Phase timing
```

## CLI Interface

```bash
# Basic simulation
mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000

# Risk analysis
mix monte_carlo risk --var 0.99 --cvar 0.99 --iterations 50000

# Sensitivity analysis
mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05

# Performance benchmark
mix monte_carlo benchmark

# JSON output
mix monte_carlo simulate -d normal -n 10000 -o json
```

## Use Cases in Prismatic Platform

### 1. OSINT Confidence Scoring

```elixir
# Simulate entity match confidence with uncertainty
{:ok, result} = MC.simulate(
  fn _i, params ->
    base_score = params.match_score
    noise = MC.sample(:normal, mean: 0, std: params.uncertainty)
    max(0, min(1, base_score + noise))
  end,
  %{match_score: 0.75, uncertainty: 0.1},
  iterations: 10_000
)

confidence_interval = {
  result.statistics.percentile_5,
  result.statistics.percentile_95
}
```

### 2. Due Diligence Risk Assessment

```elixir
# Monte Carlo risk assessment for M&A target
{:ok, result} = MC.simulate(
  fn _i, params ->
    revenue = MC.sample(:log_normal, mean: params.base_revenue, std: params.rev_vol)
    costs = MC.sample(:normal, mean: params.base_costs, std: params.cost_vol)
    synergies = MC.sample(:triangular,
      min: params.syn_min, mode: params.syn_mode, max: params.syn_max)
    revenue - costs + synergies
  end,
  %{
    base_revenue: 100_000_000,
    rev_vol: 0.15,
    base_costs: 80_000_000,
    cost_vol: 0.10,
    syn_min: 5_000_000,
    syn_mode: 10_000_000,
    syn_max: 20_000_000
  },
  iterations: 100_000
)

# Risk metrics
var_95 = MC.value_at_risk(result.samples, 0.95)
probability_of_loss = Enum.count(result.samples, &(&1 < 0)) / length(result.samples)
```

### 3. Entity Resolution Disambiguation

```elixir
# Probabilistic entity matching with multiple signals
{:ok, result} = MC.simulate(
  fn _i, params ->
    name_sim = MC.sample(:beta, alpha: params.name_alpha, beta: params.name_beta)
    addr_sim = MC.sample(:beta, alpha: params.addr_alpha, beta: params.addr_beta)
    id_sim = MC.sample(:bernoulli, p: params.id_match_prob)

    # Weighted combination
    0.4 * name_sim + 0.3 * addr_sim + 0.3 * id_sim
  end,
  %{
    name_alpha: 8, name_beta: 2,  # Strong name match
    addr_alpha: 5, addr_beta: 5,  # Medium address match
    id_match_prob: 0.7            # 70% ID match probability
  },
  iterations: 50_000
)

# Decision thresholds
is_match = result.statistics.mean > 0.7 && result.statistics.percentile_5 > 0.5
```

## Testing

### Run All Tests

```bash
cd apps/prismatic_monte_carlo
mix test
```

### Property-Based Tests

```bash
mix test test/prismatic_monte_carlo/property_test.exs
mix test test/prismatic_monte_carlo/advanced_property_tests_test.exs
```

### Integration Tests

```bash
mix test --only integration
```

### Performance Benchmarks

```bash
mix monte_carlo benchmark
```

## Configuration

```elixir
# config/config.exs
config :prismatic_monte_carlo,
  default_iterations: 10_000,
  default_parallel: true,
  convergence_threshold: 0.01,
  streaming_batch_size: 100,
  pubsub: Prismatic.PubSub

# config/test.exs
config :prismatic_monte_carlo,
  default_iterations: 100,  # Faster tests
  default_parallel: false
```

## Dependencies

```elixir
# mix.exs
defp deps do
  [
    {:flow, "~> 1.2"},           # Parallel processing
    {:gen_stage, "~> 1.2"},      # Backpressure handling
    {:phoenix_pubsub, "~> 2.1"}, # Event broadcasting
    {:jason, "~> 1.4"},          # JSON encoding
    {:stream_data, "~> 1.0", only: [:dev, :test]}  # Property testing
  ]
end
```

## Performance Characteristics

### Throughput

| Mode | Samples/sec | Memory/1M samples |
|------|-------------|-------------------|
| Sequential | 50K | 80 MB |
| Parallel (8 cores) | 400K | 120 MB |
| GenStage | 100K (backpressure) | 40 MB |
| Streaming | 50K (real-time) | 20 MB |

### Scalability

- Linear scaling up to 16 cores
- Sub-linear scaling beyond (memory bandwidth)
- Convergence detection reduces unnecessary iterations by 30-50%

## Migration from prismatic_core

If you were using Monte Carlo from `prismatic_core`:

```elixir
# Before
alias PrismaticCore.MonteCarlo

# After
alias PrismaticMonteCarlo, as: MonteCarlo
```

All API functions remain identical.

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall platform
- **[MENDEL Genetics](../prismatic/CLAUDE.md)** - Genetic algorithms
- **[Mycelial Network](../../.aiad/guides/)** - Pattern propagation
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

_Prismatic Monte Carlo: Statistical Foundation for Intelligent Decision-Making_

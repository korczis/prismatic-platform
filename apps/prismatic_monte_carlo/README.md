# Prismatic Monte Carlo

High-performance probabilistic simulation engine for risk analysis, uncertainty quantification, and stochastic optimization.

## Features

- **13 Probability Distributions**: Uniform, Normal, Log-Normal, Beta, Exponential, Triangular, Weibull, Pareto, Cauchy, Student's t, Chi-Squared, Poisson, Bernoulli
- **Parallel Execution**: Flow-based parallel simulations for 10-100x speedup
- **Risk Metrics**: VaR, CVaR/Expected Shortfall, Sharpe Ratio
- **Convergence Detection**: Automatic early stopping when results stabilize
- **Real-time Streaming**: Live simulation updates via PubSub
- **GenStage Pipeline**: Backpressure handling for large-scale simulations

## Installation

Add to your umbrella application's `mix.exs`:

```elixir
{:prismatic_monte_carlo, in_umbrella: true}
```

## Quick Start

```elixir
alias PrismaticMonteCarlo, as: MC

# Simple simulation
simulation_fn = fn _i, params ->
  MC.sample(:normal, mean: params.return, std: params.vol) * params.initial
end

{:ok, result} = MC.simulate(
  simulation_fn,
  %{initial: 100_000, return: 0.08, vol: 0.20},
  iterations: 10_000,
  parallel: true
)

IO.puts("Expected Value: #{result.statistics.mean}")
IO.puts("95% VaR: #{MC.value_at_risk(result.samples, 0.95)}")
```

## Supported Distributions

### Continuous Bounded
- `uniform` - min, max
- `beta` - alpha, beta
- `triangular` - min, mode, max

### Continuous Unbounded Symmetric
- `normal` - mean, std
- `students_t` - df
- `cauchy` - location, scale

### Continuous Unbounded Positive
- `exponential` - lambda
- `log_normal` - mu, sigma
- `weibull` - shape, scale
- `pareto` - alpha, x_min
- `chi_squared` - df

### Discrete
- `poisson` - lambda
- `bernoulli` - p

## CLI Usage

```bash
# Basic simulation
mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000

# Risk analysis
mix monte_carlo risk --var 0.99 --iterations 50000

# Sensitivity analysis
mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05

# Benchmark
mix monte_carlo benchmark
```

## Platform Integrations

### MENDEL Genetic Evolution

```elixir
{:ok, result} = MendelIntegration.evolve_simulation_params(
  initial_params,
  fitness_fn,
  generations: 50,
  population_size: 100
)
```

### Mycelial Network

```elixir
{:ok, result} = MycelialIntegration.mycelial_ensemble_simulate(
  simulation_fn, params,
  nodes: 5,
  iterations_per_node: 100_000
)
```

### Societies Consensus

```elixir
{:ok, decision} = SocietiesIntegration.society_simulate(
  %{simulation_fn: sim_fn, params: params},
  "investment-committee",
  voting: :weighted
)
```

## Testing

```bash
mix test                          # All tests
mix test --only property          # Property-based tests
mix test --only integration       # Integration tests
```

## Documentation

- [CLAUDE.md](CLAUDE.md) - Comprehensive module documentation
- [AIAD Agent](.aiad/agents/monte-carlo-specialist.agent.md) - Agent specification
- [AIAD Command](.aiad/commands/monte-carlo.cmd.md) - Command reference

## License

Copyright (c) 2025 Prismatic Platform. All rights reserved.

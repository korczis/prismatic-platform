# monte_carlo/ - Probabilistic Simulation Engine

High-performance Monte Carlo simulation engine supporting 25 probability distributions, DSL-driven workflows, streaming execution, and Flow-based parallelization.

## Module Map

| Module | Purpose |
|--------|---------|
| `distribution.ex` | Distribution catalog (25 distributions) with sampling, PDF, CDF |
| `flow.ex` | `Flow`-based parallel simulation with optimal core utilization |
| `gen_stage.ex` | GenStage producer for backpressure-aware sampling |
| `streaming.ex` | Real-time streaming simulations with PubSub delivery |
| `benchmark.ex` | Performance benchmarking facade |
| `test_suite.ex` | Test infrastructure for Monte Carlo modules |
| `dsl.ex` | Domain-Specific Language entry point |
| `aiad_integration.ex` | AIAD agent system integration |
| `mendel_integration.ex` | Evolutionary algorithm (Mendel) integration |
| `mycelial_integration.ex` | Mycelial network pattern propagation |
| `societies_integration.ex` | Agent societies simulation bridge |

## Subdirectories

| Directory | Purpose |
|-----------|---------|
| `benchmark/` | Benchmark runner, CI integration, memory profiler |
| `distributions/` | Individual distribution implementations (Normal, Beta, Gamma, etc.) |
| `documentation/` | Auto-documentation generation with math notation and charts |
| `dsl/` | DSL modules for sampling, simulation workflows, and testing |

## Distribution Catalog (25)

**Continuous (15)**: Uniform, Normal, Exponential, Gamma, Beta, Log-Normal, Weibull, Cauchy, Pareto, Chi-Squared, Student-t, F, Triangular, Laplace, Gumbel

**Discrete (7)**: Bernoulli, Binomial, Poisson, Geometric, Negative Binomial, Hypergeometric, Zipf

**Multivariate (2)**: Multinomial, Dirichlet

**Circular (1)**: Von Mises

## Streaming Architecture

```
Producer (Sampler) ──▶ Processor (Statistics) ──▶ Consumer (Subscriber)
         │                       │                        │
         └───────────────────────┴────────────────────────┘
                          Phoenix.PubSub
```

## Usage

```elixir
# Simple sampling
PrismaticCore.MonteCarlo.sample(:normal, mean: 100, std: 15)

# Full simulation with convergence
{:ok, result} = PrismaticCore.MonteCarlo.simulate_until_converged(
  simulation_fn, params,
  convergence_threshold: 0.01,
  max_iterations: 100_000
)

# Risk metrics
var_95 = PrismaticCore.MonteCarlo.value_at_risk(samples, 0.95)
cvar_95 = PrismaticCore.MonteCarlo.expected_shortfall(samples, 0.95)
```

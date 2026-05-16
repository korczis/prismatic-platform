# /evo-stats - Unified Evolutionary Optimization Command

## Overview

EvoStats provides unified Monte Carlo + Genetics evolutionary optimization. Combines probabilistic
simulation with genetic algorithms for parameter optimization, Bayesian genetics, multi-objective
Pareto optimization, and adaptive convergence.

## Command Specification

```yaml
command-spec:
  name: evo-stats
  version: 1.0.0
  category: optimization
  domain: monte-carlo, genetics
  priority: high

  actions:
    - evolve      # Run evolutionary optimization
    - bayesian    # Bayesian parameter optimization
    - robust      # Find robust parameters
    - pareto      # Multi-objective Pareto optimization
    - landscape   # Analyze fitness landscape
    - status      # Show system status

  options:
    --generations: Number of generations (default: 50)
    --population: Population size (default: 50)
    --mc-iterations: MC iterations per fitness eval (default: 10000)
    --mutation-rate: Mutation rate 0-1 (default: 0.1)
    --crossover-rate: Crossover rate 0-1 (default: 0.8)
    --variance-penalty: Penalty for variance in robust search (default: 0.5)
    --objectives: Comma-separated list of objectives for Pareto
    --demo: Run with built-in demo function
    --export: Export results to JSON file

  examples:
    - "/evo-stats status"
    - "/evo-stats evolve --demo --generations 20"
    - "/evo-stats bayesian --demo --generations 30"
    - "/evo-stats robust --variance-penalty 0.7"
    - "/evo-stats pareto --objectives sharpe,volatility"
    - "/evo-stats landscape --export landscape.json"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Actions

### evolve

Run unified evolution combining genetic optimization with Monte Carlo fitness evaluation.

**Parameters:**

- `simulation_fn` - Function `(params, opts) -> numeric_result`
- `initial_params` - Initial parameter set
- `--generations` - Number of generations
- `--population` - Population size
- `--mc-iterations` - MC samples per fitness eval

**Example:**

```
/evo-stats evolve --demo --generations 50 --population 100
```

### bayesian

Bayesian optimization with distribution-valued parameters. Parameters are represented as
distributions for uncertainty quantification.

**Distribution formats:**

- `{:normal, mean: 0.15, std: 0.03}`
- `{:truncated_normal, mean: 0.08, std: 0.02, bounds: {0.0, 0.2}}`
- `{:uniform, min: 0.01, max: 0.03}`

**Example:**

```
/evo-stats bayesian --demo --generations 30
```

### robust

Find parameters with high mean fitness AND low variance. Useful for parameters that perform
consistently, not just on average.

**Parameters:**

- `--variance-penalty` - Weight for variance penalty (0-1)
- `--min-samples` - Minimum MC samples for variance estimate

**Example:**

```
/evo-stats robust --demo --variance-penalty 0.5
```

### pareto

Multi-objective optimization using Pareto dominance. Finds the Pareto frontier of non-dominated
solutions.

**Parameters:**

- `--objectives` - Comma-separated list of objectives
- `--generations` - Number of generations
- `--population` - Population size (larger for Pareto, e.g., 100)

**Example:**

```
/evo-stats pareto --objectives sharpe,drawdown,volatility --population 200
```

### landscape

Analyze and visualize the fitness landscape. Export for external visualization.

**Parameters:**

- `--export` - Export to JSON file
- `--query` - Query cached fitness evaluations

**Example:**

```
/evo-stats landscape --export fitness_landscape.json
```

### status

Show EvoStats system status including:

- Component health (Coordinator, FitnessLandscape, TelemetryBridge)
- Evolution metrics (total evolutions, best fitness)
- Cache statistics (hits, misses, size)
- Pheromone trails for stigmergy guidance

**Example:**

```
/evo-stats status
```

## Architecture

EvoStats provides a thin facade over:

- `Prismatic.EvoStats.Coordinator` - Main GenServer for evolution cycles
- `Prismatic.EvoStats.FitnessLandscape` - ETS-backed fitness cache
- `Prismatic.EvoStats.TelemetryBridge` - Unified telemetry
- `PrismaticMonteCarlo` - Monte Carlo simulations
- `Prismatic.Genetics.Commander` - Genetic operations

## Key Features

### Stigmergy

Indirect coordination via pheromone trails. Successful parameter configurations leave "trails" that
guide future exploration.

### Adaptive Convergence

Uses statistical methods to detect when evolution has converged:

- Fitness stagnation detection
- MC confidence intervals for improvement significance
- Effective sample size calculation

### Pareto Optimization

NSGA-II style multi-objective optimization:

- Pareto dominance for solution ranking
- Crowding distance for diversity preservation
- Hypervolume indicator for quality assessment

### Distributed Evolution

Supports evolution across Mycelial network nodes for parallel fitness evaluation.

## Mix Tasks

Equivalent mix tasks are available:

```bash
mix evo_stats.status
mix evo_stats.evolve --demo --generations 20
mix evo_stats.benchmark --iterations 10000
```

## Telemetry Events

All evolution operations emit telemetry:

- `[:evo_stats, :evolution, :start | :complete | :error]`
- `[:evo_stats, :generation, :complete]`
- `[:evo_stats, :fitness, :evaluated]`
- `[:evo_stats, :convergence, :detected]`

## Integration

### With Monte Carlo

```elixir
# Use MC distributions for fitness evaluation
Prismatic.EvoStats.evolve_and_validate(
  &portfolio_simulator/2,
  %{volatility: 0.15, return: 0.08},
  mc_iterations: 50_000
)
```

### With Genetics

```elixir
# Delegates to Genetics.Commander for population operations
# while using MC for fitness evaluation
```

### With Mycelial Network

```elixir
# Distributed evolution across nodes
Prismatic.EvoStats.distributed_evolve(
  sim_fn, params, Node.list()
)
```

## Best Practices

1. **Start with demo** - Use `--demo` to verify system works
1. **Tune MC iterations** - More iterations = more accurate but slower
1. **Balance exploration** - Higher mutation rate for wider search
1. **Monitor convergence** - Check telemetry for fitness stagnation
1. **Use robust for production** - Lower variance = more reliable parameters

## See Also

- [Monte Carlo Documentation](../apps/prismatic_monte_carlo/CLAUDE.md)
- [Genetics Documentation](../apps/prismatic/lib/prismatic/genetics/)
- [Mycelial Integration](../.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/monte-carlo`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# Monte Carlo Simulation Command

```yaml
command-spec:
  name: monte-carlo
  version: 1.0.0
  category: Analysis
  priority: 2
  status: active

  synopsis: /monte-carlo [mode] [options]

  modes:
    - simulate: Run Monte Carlo simulation
    - risk: Calculate risk metrics
    - sensitivity: Sensitivity analysis
    - evolve: MENDEL parameter evolution
    - ensemble: Distributed ensemble simulation

  options:
    common:
      --iterations, -n: Number of iterations (default: 10000)
      --parallel, -p: Enable parallel execution
      --output, -o: Output format (summary, json, full)
      --seed: Random seed for reproducibility

    simulate:
      --distribution, -d: Distribution type
      --mean, -m: Mean (normal)
      --std, -s: Standard deviation (normal)
      --min: Minimum (uniform, triangular)
      --max: Maximum (uniform, triangular)
      --mode: Mode (triangular)
      --alpha: Alpha parameter (beta, pareto)
      --beta: Beta parameter (beta)
      --lambda: Lambda (exponential, poisson)
      --shape: Shape (weibull)
      --scale: Scale (weibull, cauchy)
      --df: Degrees of freedom (students_t, chi_squared)

    risk:
      --var: VaR confidence level (default: 0.95)
      --cvar: CVaR confidence level (default: 0.95)

    sensitivity:
      --param: Parameter to vary
      --values: Comma-separated values
      --range: Range as start:end:step

    evolve:
      --generations: Number of generations
      --population: Population size
      --fitness: Fitness metric to optimize

    ensemble:
      --nodes: Number of nodes
      --iterations-per-node: Iterations per node

  examples:
    - /monte-carlo simulate -d normal -m 100 -s 15 -n 10000
    - /monte-carlo risk --var 0.99 --iterations 50000
    - /monte-carlo sensitivity --param volatility --range 0.1:0.3:0.05
    - /monte-carlo evolve --generations 50 --population 100 --fitness sharpe
    - /monte-carlo ensemble --nodes 5 --iterations-per-node 100000

  agents:
    primary: monte-carlo-specialist
    supporting:
      - mendel-evolution-specialist (evolve mode)
      - mycelial-network-coordinator (ensemble mode)

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Command: /monte-carlo

Comprehensive Monte Carlo simulation command for probabilistic analysis, risk assessment, and parameter optimization.

## Usage

```
/monte-carlo [mode] [options]
```

## Modes

### simulate - Basic Simulation

Run Monte Carlo simulation with specified distribution:

```
/monte-carlo simulate -d normal -m 100 -s 15 -n 10000
```

**Supported Distributions:**

| Distribution | Parameters | Example |
|-------------|------------|---------|
| uniform | min, max | \`-d uniform --min 0 --max 100\` |
| normal | mean, std | \`-d normal -m 50 -s 10\` |
| log_normal | mu, sigma | \`-d log_normal --mu 0 --sigma 1\` |
| beta | alpha, beta | \`-d beta --alpha 2 --beta 5\` |
| exponential | lambda | \`-d exponential --lambda 0.5\` |
| triangular | min, mode, max | \`-d triangular --min 0 --mode 50 --max 100\` |
| weibull | shape, scale | \`-d weibull --shape 2 --scale 1\` |
| pareto | alpha, x_min | \`-d pareto --alpha 2 --x-min 1\` |
| cauchy | location, scale | \`-d cauchy --location 0 --scale 1\` |
| students_t | df | \`-d students_t --df 5\` |
| chi_squared | df | \`-d chi_squared --df 10\` |
| poisson | lambda | \`-d poisson --lambda 5\` |
| bernoulli | p | \`-d bernoulli --p 0.7\` |

### risk - Risk Metrics

Calculate Value at Risk and Expected Shortfall:

```
/monte-carlo risk --var 0.99 --cvar 0.95 --iterations 50000
```

**Output:**
- VaR at specified confidence level
- CVaR/Expected Shortfall
- Mean and standard deviation
- Percentile distribution

### sensitivity - Sensitivity Analysis

Analyze how results vary with parameter changes:

```
/monte-carlo sensitivity --param volatility --range 0.1:0.3:0.05
```

### evolve - MENDEL Evolution

Optimize parameters using genetic algorithms:

```
/monte-carlo evolve --generations 50 --population 100 --fitness sharpe
```

### ensemble - Distributed Simulation

Run ensemble simulation across network nodes:

```
/monte-carlo ensemble --nodes 5 --iterations-per-node 100000
```

## Best Practices

1. **Iteration Count**: Use 10K for quick estimates, 50K+ for risk metrics
2. **Parallel**: Always enable for >5K iterations
3. **Seeds**: Set explicit seed for reproducible results
4. **Validation**: Cross-check with analytical solutions where available
5. **Convergence**: Monitor convergence for critical decisions

---

_Monte Carlo Command: Probabilistic Intelligence at Your Fingertips_

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

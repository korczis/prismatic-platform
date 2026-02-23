+++
title = "Prismatic Monte Carlo"
weight = 27
[extra]
icon = "chart-bar"
color = "orange"
description = "Monte Carlo simulation engine for probabilistic analysis and risk modeling"
category = "Analytics"
files = "130"
status = "Production"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
word_count = 990
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["Prismatic", "Monte", "Carlo", "apps", "Analytics", "Prismatic Platform", "Distributions", "PrismaticMonteCarlo", "Monte Carlo", "Distribution"]
tags = ["apps", "analytics", "prismatic-monte-carlo", "prismatic"]
quality_score = 80
see_also = ["technologies", "agents", "glossary"]
image = "/images/sections/apps.png"
image_alt = "Prismatic Monte Carlo - Prismatic Platform"
+++

## Overview

Prismatic Monte Carlo provides a comprehensive probabilistic simulation engine for risk analysis, uncertainty quantification, and evidence-based decision support across the Prismatic Platform. By running thousands to millions of simulations with varying parameters sampled from configurable probability distributions, the engine models outcome distributions that capture the full range of possible results -- enabling the platform to express security assessments and threat probabilities with statistical rigor rather than point estimates.

In security and intelligence contexts, uncertainty is not a weakness but a fundamental property of the problem domain. A [security rating](@/glossary/security-rating.md) of "B" is far more informative when accompanied by a confidence interval showing the 95th percentile range. Monte Carlo simulation makes this possible by sampling from probability distributions that model real-world variability in vulnerability discovery rates, patch deployment times, attacker capabilities, and defensive effectiveness. The difference between a rating with a narrow confidence interval and one with a wide interval fundamentally changes the risk management response.

The engine operates as part of the platform's [QEVE](@/glossary/qeve.md) (Quantitative Epistemic Verification Engine) alongside [Prismatic Lean](@/apps/prismatic-lean.md) for formal proof. Where Lean verifies that properties hold with mathematical certainty, Monte Carlo quantifies the likelihood of outcomes under uncertainty -- complementary approaches that together provide both rigor and practical utility. This duality is central to the platform's [Trinity Gate](@/glossary/trinity-gate.md) verification architecture.

## Architecture

```
PrismaticMonteCarlo.Application
+-- PrismaticMonteCarlo.UnifiedOrchestrator (GenServer)
|   +-- Model registry and lifecycle management
|   +-- Simulation scheduling and resource allocation
|   +-- Result aggregation and convergence monitoring
|
+-- PrismaticMonteCarlo.Pipeline (GenStage)
|   +-- Pipeline.Producer (distribution sampling)
|   +-- Pipeline.Processor (simulation execution)
|   +-- Pipeline.Consumer (result collection)
|
+-- PrismaticMonteCarlo.Streaming (GenServer)
|   +-- Real-time result streaming via PubSub
|   +-- Live convergence monitoring
|
+-- PrismaticMonteCarlo.NablaIntegration (GenServer)
|   +-- Epistemic calibration pipeline
|   +-- Trinity Gate integration
|   +-- Confidence interval validation
|
+-- PrismaticMonteCarlo.MendelIntegration (GenServer)
    +-- Genetic algorithm parameter optimization
    +-- Evolutionary distribution fitting
```

```
Model Definition --> Parameter Sampling --> Simulation Engine --> Result Analysis
       |                  |                    |                   |
  Distribution       Random Variable      Parallel Execution   Distribution
  Specifications     Generation           Across CPU Cores     Statistics
  Correlation        Seed Management      Early Convergence    Confidence
  Matrices           Stratified Sampling  Detection            Intervals
       |                  |                    |                   |
       +------------------+--------------------+-------------------+
                                |
                    NABLA Epistemic Calibration --> Trinity Gate
                                |
                    Mendel Evolutionary Optimization
```

The simulation engine leverages [Elixir](@/glossary/elixir.md)'s concurrency model to distribute iterations across all available CPU cores through [OTP](@/glossary/otp.md) task supervision. The GenStage pipeline provides demand-driven [backpressure](@/glossary/backpressure.md) management, ensuring that result collection does not fall behind simulation execution. Early convergence detection monitors result stability and terminates simulation runs once statistical significance thresholds are met, avoiding unnecessary computation.

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticMonteCarlo` | Main API facade for simulation definition and execution |
| `PrismaticMonteCarlo.Application` | OTP application entry point with supervision tree |
| `PrismaticMonteCarlo.UnifiedOrchestrator` | Central simulation coordinator managing model lifecycle and resource allocation |
| `PrismaticMonteCarlo.Pipeline` | GenStage-based streaming simulation pipeline with producer/processor/consumer topology |
| `PrismaticMonteCarlo.Streaming` | Real-time result streaming and live convergence monitoring via PubSub |
| `PrismaticMonteCarlo.NablaIntegration` | Epistemic calibration aligning simulation confidence with NABLA axioms |
| `PrismaticMonteCarlo.TrinityIntegration` | Trinity Gate formal verification of simulation model properties |
| `PrismaticMonteCarlo.MendelIntegration` | Genetic algorithm optimization for simulation parameter fitting |
| `PrismaticMonteCarlo.EpistemicCalibration` | Calibration engine ensuring simulation confidence aligns with observed frequencies |
| `PrismaticMonteCarlo.AdvancedStatistics` | Statistical analysis including VaR, CVaR, sensitivity analysis, tornado diagrams |
| `PrismaticMonteCarlo.Flow` | Flow-based parallel simulation execution for large-scale runs |
| `PrismaticMonteCarlo.Tensor` | Nx tensor integration for vectorized distribution sampling |

## Distribution Library

The engine implements a comprehensive library of probability distributions, each conforming to the `Distribution` behaviour with callbacks for sampling, PDF/CDF computation, moment calculation, and parameter estimation.

### Continuous Distributions

| Distribution | Module | Parameters | Primary Use Case |
|-------------|--------|-----------|-----------------|
| Normal | `Distributions.Normal` | mean, std_dev | General-purpose symmetric uncertainty |
| Log-Normal | `Distributions.LogNormal` | mu, sigma | Positive-valued outcomes (costs, durations) |
| Beta | `Distributions.Beta` | alpha, beta | Probability and proportion modeling |
| Exponential | `Distributions.Exponential` | lambda | Time-between-events (attack intervals) |
| Gamma | `Distributions.Gamma` | shape, rate | Aggregate wait times, severity distributions |
| Uniform | `Distributions.Uniform` | min, max | Maximum uncertainty within bounds |
| Weibull | `Distributions.Weibull` | shape, scale | Failure time modeling |
| Cauchy | `Distributions.Cauchy` | location, scale | Heavy-tailed risk scenarios |
| Pareto | `Distributions.Pareto` | shape, scale | Extreme value modeling (breach costs) |
| Triangular | `Distributions.Triangular` | min, mode, max | Expert elicitation with mode estimate |
| Student-t | `Distributions.StudentT` | degrees_of_freedom | Small-sample uncertainty |
| Gumbel | `Distributions.Gumbel` | location, scale | Extreme value analysis |
| Laplace | `Distributions.Laplace` | location, scale | Double-exponential risk modeling |
| Von Mises | `Distributions.VonMises` | mu, kappa | Directional data (timing patterns) |

### Discrete Distributions

| Distribution | Module | Parameters | Primary Use Case |
|-------------|--------|-----------|-----------------|
| Poisson | `Distributions.Poisson` | lambda | Event count modeling (attacks per period) |
| Bernoulli | `Distributions.Bernoulli` | probability | Binary outcome simulation |
| Binomial | `Distributions.Binomial` | n, p | Success count from fixed trials |
| Geometric | `Distributions.Geometric` | p | Trials until first success |
| Negative Binomial | `Distributions.NegativeBinomial` | r, p | Trials until r successes |
| Hypergeometric | `Distributions.Hypergeometric` | N, K, n | Sampling without replacement |
| Multinomial | `Distributions.Multinomial` | n, probabilities | Multi-category classification |
| Zipf | `Distributions.Zipf` | s, n | Power-law frequency modeling |

### Multivariate Distributions

| Distribution | Module | Parameters | Primary Use Case |
|-------------|--------|-----------|-----------------|
| Dirichlet | `Distributions.Dirichlet` | alpha_vector | Probability simplex sampling |
| F-Distribution | `Distributions.FDistribution` | d1, d2 | Variance ratio testing |
| Chi-Squared | `Distributions.ChiSquared` | degrees_of_freedom | Goodness-of-fit testing |

## Configuration

```elixir
config :prismatic_monte_carlo,
  # Simulation defaults
  default_iterations: 100_000,
  max_iterations: 1_000_000,
  convergence_threshold: 0.001,
  convergence_check_interval: 1_000,

  # Parallelism
  max_concurrent_simulations: 4,
  task_pool_size: System.schedulers_online(),

  # Seed management
  seed_strategy: :reproducible,
  default_seed: 42,

  # Streaming
  streaming_enabled: true,
  streaming_interval_ms: 100,

  # NABLA integration
  epistemic_calibration: true,
  trinity_gate_validation: true
```

## API Reference

```elixir
# Risk simulation with multiple uncertain parameters
{:ok, result} = PrismaticMonteCarlo.simulate(%{
  model: :breach_probability,
  parameters: %{
    vuln_count: {:normal, 12, 3},
    patch_time: {:lognormal, 30, 10},
    attack_frequency: {:poisson, 0.1}
  },
  iterations: 100_000
})
# => %{mean: 0.23, median: 0.21, p95: 0.41, p99: 0.58, std_dev: 0.09}

# Sensitivity analysis identifying key risk drivers
{:ok, sensitivity} = PrismaticMonteCarlo.sensitivity(result)
# => %{patch_time: 0.62, vuln_count: 0.31, attack_frequency: 0.07}

# Security investment ROI analysis
{:ok, roi} = PrismaticMonteCarlo.simulate(%{
  model: :investment_roi,
  parameters: %{cost: {:fixed, 50_000}, risk_reduction: {:beta, 2, 5}},
  iterations: 50_000
})

# Streaming simulation with live updates
PrismaticMonteCarlo.simulate_streaming(%{
  model: :security_rating_trajectory,
  parameters: rating_params,
  iterations: 500_000,
  callback: fn partial_result -> update_dashboard(partial_result) end
})

# Epistemic calibration check
{:ok, calibration} = PrismaticMonteCarlo.calibrate(result, observed_outcomes)
# => %{calibration_score: 0.92, adjustments: [...]}
```

## Testing

```bash
# Run all Monte Carlo tests
cd apps/prismatic_monte_carlo && mix test

# Run with coverage
mix test --cover

# Run distribution property tests
mix test test/prismatic_monte_carlo/distributions

# Run convergence tests
mix test test/prismatic_monte_carlo/convergence_test.exs

# Run epistemic calibration tests
mix test test/prismatic_monte_carlo/epistemic_calibration_test.exs
```

Testing includes property-based tests for distribution sampling correctness (verifying moments match theoretical values), convergence detection accuracy tests, sensitivity analysis validation against known models, and epistemic calibration tests ensuring simulation confidence intervals align with observed outcome frequencies. The distribution library has dedicated benchmark suites measuring sampling throughput per distribution type.

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| [Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md) | Risk scoring with uncertainty quantification for security ratings |
| [Prismatic Lean](@/apps/prismatic-lean.md) | Complementary verification: simulation (Monte Carlo) + proof (Lean) in QEVE |
| [Prismatic Signals](@/apps/prismatic-signals.md) | Threat probability modeling from signal stream data |
| [Prismatic Detection Engine](@/apps/prismatic-detection-engine.md) | Statistical thresholds for anomaly detection calibration |
| [Prismatic Nabla](@/apps/prismatic-nabla.md) | Epistemic confidence scoring informed by simulation results |
| [Prismatic Mycelial Nx](@/apps/prismatic-mycelial-nx.md) | Tensor integration for vectorized sampling operations |

## NABLA Compliance

| NABLA Axiom | Enforcement | Implementation |
|-------------|------------|----------------|
| Signal Plurality | HARD -- simulation results are one signal among many, not sole decision basis | Results tagged as Monte Carlo signals requiring corroboration |
| Contradiction Preservation | HARD -- bimodal distributions and conflicting scenarios preserved | Multi-modal result distributions surfaced explicitly |
| Provenance Mandatory | HARD -- every simulation traceable to model definition and seed | Full model spec, seed, iteration count recorded per run |
| Unknown Valid | HARD -- uncertainty ranges explicitly reported | Confidence intervals mandatory in all simulation outputs |
| Time Decay | SOFT -- simulation validity decreases as input parameters age | Staleness warnings when input distributions use outdated data |

The NABLA integration ensures that Monte Carlo results are never treated as ground truth. Simulation outputs are registered as probabilistic signals in the belief graph with explicit provenance linking to the model definition, parameter distributions, and random seed used. This allows downstream consumers to assess the epistemic status of simulation-derived conclusions and request re-simulation when input conditions change.

## Performance

| Metric | Value | Notes |
|--------|-------|-------|
| Simple simulation (10K iterations) | < 100ms | Single parameter, single core |
| Complex simulation (100K iterations) | 1-5s | Multi-parameter, parallel execution |
| Large-scale simulation (1M iterations) | 10-30s | Full parallelism with streaming |
| Distribution sampling | 1M+ samples/s | Per distribution, single core |
| Sensitivity analysis | < 500ms | Post-simulation computation |
| Convergence detection | < 1ms | Per check interval |
| Epistemic calibration | 50-200ms | Per calibration cycle |

## Related Resources

- [Prismatic Algorithms](@/apps/prismatic-algorithms.md) -- Mathematical foundations for distribution sampling and statistical analysis
- [Prismatic Nabla](@/apps/prismatic-nabla.md) -- Epistemic confidence scoring informed by simulation results
- [Prismatic Storage DuckDB](@/apps/prismatic-storage-duckdb.md) -- Analytical storage for simulation result datasets
- [Trinity Gate](@/capabilities/trinity-gate.md) -- Monte Carlo provides the probabilistic complement to Lean4 formal proofs in QEVE
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Simulation-based confidence intervals enrich intelligence assessments
- [Multi-Paradigm Solving](@/capabilities/multi-paradigm-solving.md) -- Statistical simulation combined with formal verification

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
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
+++

## Overview

Prismatic Monte Carlo provides probabilistic simulation capabilities for risk analysis, uncertainty quantification, and evidence-based decision support. By running thousands to millions of simulations with varying parameters, the engine models outcome distributions that capture the full range of possible results -- enabling the platform to express security assessments and threat probabilities with statistical rigor rather than point estimates.

In security and intelligence contexts, uncertainty is not a weakness but a fundamental property of the problem domain. A [security rating](@/glossary/security-rating.md) of "B" is far more informative when accompanied by a confidence interval showing the 95th percentile range. Monte Carlo simulation makes this possible by sampling from probability distributions that model real-world variability in vulnerability discovery rates, patch deployment times, attacker capabilities, and defensive effectiveness.

The engine operates as part of the platform's [QEVE](@/glossary/qeve.md) (Quantitative Epistemic Verification Engine) alongside [Prismatic Lean](@/apps/prismatic-lean.md) for formal proof. Where Lean verifies that properties hold with mathematical certainty, Monte Carlo quantifies the likelihood of outcomes under uncertainty -- complementary approaches that together provide both rigor and practical utility.

## Architecture

```
Model Definition → Parameter Sampling → Simulation Engine → Result Analysis
       ↓                  ↓                    ↓                   ↓
  Distribution       Random Variable      Parallel Execution   Distribution
  Specifications     Generation           Across CPU Cores     Statistics
  Correlation        Seed Management      Early Convergence    Confidence
  Matrices           Stratified Sampling  Detection            Intervals
```

The simulation engine leverages [Elixir](@/glossary/elixir.md)'s concurrency model to distribute iterations across all available CPU cores through [OTP](@/glossary/otp.md) task supervision. Early convergence detection monitors result stability and terminates simulation runs once statistical significance thresholds are met, avoiding unnecessary computation.

## Key Features

### Simulation Engine
- Configurable simulation count from 1,000 to 1,000,000 iterations
- Parallel execution across all available CPU cores via Task.async_stream
- Early convergence detection with configurable stability thresholds
- Reproducible results with explicit seed management for auditability

### Distribution Support
- Normal, log-normal, uniform, beta, Poisson, and exponential distributions
- Custom empirical distributions fitted from historical platform data
- Correlated variable sampling using Cholesky decomposition
- Time-dependent parameter evolution for dynamic risk scenarios

### Analysis Output
- Full probability distributions for all modeled outcomes
- Confidence intervals at configurable significance levels (90%, 95%, 99%)
- Sensitivity analysis with tornado diagrams identifying dominant factors
- Value-at-Risk (VaR) and Conditional VaR calculations for risk quantification

## Usage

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
```

## Integration Points

- **[Prismatic Perimeter Core](@/apps/prismatic-perimeter-core.md)** -- Risk scoring with uncertainty quantification for security ratings
- **[Prismatic Lean](@/apps/prismatic-lean.md)** -- Complementary verification: simulation (Monte Carlo) + proof (Lean)
- **[Prismatic Signals](@/apps/prismatic-signals.md)** -- Threat probability modeling from signal stream data
- **[Prismatic Detection Engine](@/apps/prismatic-detection-engine.md)** -- Statistical thresholds for anomaly detection calibration

## Related Components

- [Prismatic Algorithms](@/apps/prismatic-algorithms.md) -- Mathematical foundations for distribution sampling and analysis
- [Prismatic Nabla](@/apps/prismatic-nabla.md) -- Epistemic [confidence scoring](@/glossary/confidence-scoring.md) informed by simulation results
- [Prismatic Storage DuckDB](@/apps/prismatic-storage-duckdb.md) -- Analytical storage for simulation result datasets

## Related Agents

- [Evidence Enforcement Agent](@/agents/evidence-enforcement-agent.md) -- Ensures simulation results meet evidence standards before informing security assessments and risk models
- [Evolution Analyzer Specialist](@/agents/evolution-analyzer-specialist.md) -- Analyzes simulation output distributions to identify evolving risk patterns and trend shifts
- [Cross-Pollination Specialist](@/agents/cross-pollination-specialist.md) -- Transfers probabilistic analysis techniques across security, compliance, and intelligence domains

## Related Capabilities

- [Trinity Gate](@/capabilities/trinity-gate.md) -- Monte Carlo provides the probabilistic complement to Lean4 formal proofs in the QEVE verification engine
- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Simulation-based confidence intervals enrich intelligence assessments with statistical rigor
- [Multi-Paradigm Solving](@/capabilities/multi-paradigm-solving.md) -- Combines statistical simulation with formal verification for comprehensive uncertainty quantification

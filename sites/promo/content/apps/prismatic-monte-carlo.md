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

Prismatic Monte Carlo provides probabilistic simulation capabilities for risk analysis, uncertainty quantification, and decision support. It runs thousands of simulations with varying parameters to model outcome distributions, enabling the platform to express security assessments and threat probabilities with statistical rigor rather than point estimates.

## Key Features

### Simulation Engine
- Configurable simulation count (1K to 1M iterations)
- Parallel execution across available cores
- Early convergence detection
- Reproducible results with seed management

### Distribution Support
- Normal, log-normal, uniform, beta distributions
- Custom empirical distributions from historical data
- Correlated variable sampling
- Time-dependent parameter evolution

### Analysis Output
- Probability distributions for outcomes
- Confidence intervals at configurable levels
- Sensitivity analysis (tornado diagrams)
- Value-at-Risk (VaR) calculations

## Usage

```elixir
# Risk simulation
{:ok, result} = PrismaticMonteCarlo.simulate(%{
  model: :breach_probability,
  parameters: %{
    vuln_count: {:normal, 12, 3},
    patch_time: {:lognormal, 30, 10},
    attack_frequency: {:poisson, 0.1}
  },
  iterations: 100_000
})
# => %{mean: 0.23, p95: 0.41, p99: 0.58}

# Sensitivity analysis
{:ok, sensitivity} = PrismaticMonteCarlo.sensitivity(result)
```

## Integration Points

- Perimeter risk scoring with uncertainty quantification
- Threat probability modeling for intelligence assessments
- Security investment ROI analysis
- Compliance risk estimation

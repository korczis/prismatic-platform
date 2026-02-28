# monte_carlo/distributions/ - Probability Distribution Implementations

Individual probability distribution modules, each implementing sampling, PDF, CDF, and moment computation.

## Modules

| Module | Distribution | Key Parameters | Use Case |
|--------|-------------|----------------|----------|
| `normal.ex` | Normal (Gaussian) | `mean`, `std` | General modeling, error terms, natural phenomena |
| `beta.ex` | Beta | `alpha`, `beta` | Probability of probabilities, Bayesian priors |
| `gamma.ex` | Gamma | `shape`, `scale` | Wait times, insurance claims, rainfall |
| `exponential.ex` | Exponential | `rate` | Time between events, memoryless decay |
| `uniform.ex` | Uniform | `min`, `max` | Equal likelihood, random initialization |

## Interface Pattern

Each distribution module provides:

```elixir
# Sample a single value
sample(params)

# Sample N values efficiently
sample_n(n, params)

# Probability density/mass function
pdf(x, params)

# Cumulative distribution function
cdf(x, params)

# Distribution moments
mean(params)
variance(params)
```

## Design

- Pure functions -- no state, no side effects
- Numerically stable implementations (log-space computation where needed)
- Consistent parameter validation across all distributions
- Additional 20 distributions available through the parent `distribution.ex` catalog

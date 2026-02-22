# Monte Carlo Testing Framework

Production-grade Monte Carlo simulation testing for the Prismatic Platform.

## Overview

This test suite provides comprehensive statistical testing for:

- **NABLA Infinity**: Epistemic confidence scoring across consciousness levels L1-L12
- **OSINT**: Source reliability, evidence aggregation, investigation completeness
- **CER**: Czech Entity Registry risk assessment, due diligence, compliance
- **Cross-Domain**: Correlations between NABLA, OSINT, and CER domains
- **Statistical Laws**: Law of Large Numbers, Central Limit Theorem, Chebyshev inequality

## Test Structure

```
test/prismatic_core/monte_carlo/
├── README.md                         # This documentation
├── property_tests_test.exs           # Domain-specific property tests (16 tests)
├── advanced_property_tests_test.exs  # Advanced statistical tests (23 tests)
├── flow_test.exs                     # Flow-based streaming tests
├── gen_stage_test.exs                # GenStage backpressure tests
└── integration_test.exs              # Platform integration tests
```

Core tests in parent directory:
```
test/prismatic_core/
└── monte_carlo_test.exs              # Core Monte Carlo functionality (52 tests)
```

## Running Tests

### All Monte Carlo Tests (Core + Property)

```bash
# Quick run (91 core tests)
mix test apps/prismatic_core/test/prismatic_core/monte_carlo_test.exs \
         apps/prismatic_core/test/prismatic_core/monte_carlo/property_tests_test.exs \
         apps/prismatic_core/test/prismatic_core/monte_carlo/advanced_property_tests_test.exs

# With trace output
mix test apps/prismatic_core/test/prismatic_core/monte_carlo_test.exs \
         apps/prismatic_core/test/prismatic_core/monte_carlo/property_tests_test.exs \
         apps/prismatic_core/test/prismatic_core/monte_carlo/advanced_property_tests_test.exs \
         --trace
```

### By Test Category

```bash
# Statistical law verification
mix test apps/prismatic_core/test/prismatic_core/monte_carlo/advanced_property_tests_test.exs \
  --only statistical_laws --trace

# Cross-domain correlations
mix test apps/prismatic_core/test/prismatic_core/monte_carlo/advanced_property_tests_test.exs \
  --only cross_domain --trace

# Edge cases
mix test apps/prismatic_core/test/prismatic_core/monte_carlo/advanced_property_tests_test.exs \
  --only edge_cases --trace

# Stress tests (heavy)
mix test apps/prismatic_core/test/prismatic_core/monte_carlo/ \
  --include stress --include heavy --trace
```

## Test Categories

### 1. Property Tests (`property_tests_test.exs`)

**NABLA Infinity (5 tests)**
- Confidence scores bounded [0, 1] under all conditions
- Bayesian updates converge under repeated evidence
- Uncertainty quantification covers true values at stated confidence
- Meta-epistemic reliability is self-consistent
- Consciousness level adaptation (L1→L12)

**OSINT Source Reliability (4 tests)**
- Source reliability scoring consistency
- Dempster-Shafer evidence aggregation
- Investigation completeness correlation
- Email investigation confidence calibration

**CER Entity Risk Assessment (4 tests)**
- Risk distribution by entity type
- VaR and CVaR mathematical correctness
- Due diligence risk consistency
- ARES registry lookup confidence

**Stress Tests (3 tests)**
- High-volume simulation stability (100K iterations)
- Convergence detection reliability
- Parallel simulation consistency

### 2. Advanced Property Tests (`advanced_property_tests_test.exs`)

**Statistical Laws (4 tests)**
- Law of Large Numbers convergence
- Central Limit Theorem verification
- Chebyshev inequality empirical validation
- Independence property (correlation)

**Edge Cases (6 tests)**
- Extreme normal distribution parameters
- Extreme beta distribution parameters
- Zero-probability Bernoulli events
- Extreme Poisson lambda values
- Empty params handling
- Single iteration simulation

**Cross-Domain Correlations (4 tests)**
- NABLA ↔ OSINT correlation
- CER risk ↔ data completeness inverse correlation
- Multi-domain confidence combination
- Investigation thoroughness impact

**Streaming Simulations (3 tests)**
- Batch statistical consistency
- Progressive convergence detection
- Parallel batch processing

**Adversarial Conditions (4 tests)**
- Heavy-tailed distributions
- Bimodal distributions
- Rare events (1 in 1000)
- Numerical stability with extreme values

**Performance Regression (2 tests)**
- Large simulation timing (<5s for 50K)
- Memory usage bounds (<50MB growth)

## Test Tags

| Tag | Description |
|-----|-------------|
| `:stress` | Heavy stress tests (property_tests) |
| `:heavy` | Performance/memory tests (advanced) |
| `:statistical_laws` | Statistical theory verification |
| `:cross_domain` | Cross-domain correlation tests |
| `:edge_cases` | Boundary condition tests |
| `:streaming` | Streaming simulation tests |
| `:adversarial` | Adversarial input tests |
| `:integration` | Platform integration tests |

## Key Statistical Properties Verified

### Law of Large Numbers
Sample mean converges to true mean as n → ∞:
```elixir
# Error decreases with sample size
for n <- [100, 1_000, 5_000, 10_000] do
  samples = MonteCarlo.sample_n(:normal, n, mean: 50, std: 10)
  sample_mean = Enum.sum(samples) / n
  error = abs(sample_mean - 50)
  # error decreases as n increases
end
```

### Central Limit Theorem
Distribution of sample means is approximately normal:
```elixir
sample_means = for _ <- 1..1000 do
  samples = MonteCarlo.sample_n(:uniform, 30, min: 0, max: 200)
  Enum.sum(samples) / 30
end
# sample_means follows N(100, 57.7/√30)
```

### Chebyshev Inequality
P(|X - μ| ≥ kσ) ≤ 1/k² for any distribution:
```elixir
for k <- [2, 3, 4] do
  outside_count = Enum.count(samples, fn x -> abs(x - mean) >= k * std end)
  empirical_prob = outside_count / n
  assert empirical_prob <= 1 / (k * k)
end
```

## Cross-Domain Correlations

### NABLA ↔ OSINT
Better OSINT sources → higher epistemic confidence:
```elixir
# correlation > 0.5 expected
correlation = compute_correlation(source_reliabilities, epistemic_confidences)
```

### CER Risk ↔ Data Completeness
Less data → more uncertainty → higher risk:
```elixir
# correlation < -0.3 expected (inverse)
correlation = compute_correlation(data_completeness, risk_scores)
```

### Combined Confidence
Weighted geometric mean for multi-domain assessment:
```elixir
combined = :math.pow(nabla, 0.4) * :math.pow(osint, 0.35) * :math.pow(1 - cer_risk, 0.25)
```

## Performance Expectations

| Metric | Target |
|--------|--------|
| 50K parallel iterations | < 5 seconds |
| 100K iterations | < 10 seconds |
| Memory growth (5 × 20K) | < 50MB |
| Convergence (σ=0.1) | < 50K iterations |

## Example Usage in Tests

### Basic Property Test
```elixir
test "confidence scores are bounded" do
  simulation_fn = fn _i, _params ->
    evidence = MonteCarlo.sample(:uniform, min: 0.1, max: 1.0)
    prior = MonteCarlo.sample(:beta, alpha: 2, beta: 2)
    max(0.0, min(1.0, evidence * prior))
  end

  {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 10_000)

  assert result.statistics[:min] >= 0.0
  assert result.statistics[:max] <= 1.0
end
```

### Cross-Domain Test
```elixir
test "NABLA correlates with OSINT" do
  simulation_fn = fn _i, _params ->
    source_reliability = MonteCarlo.sample(:beta, alpha: 3, beta: 2)
    epistemic_confidence = max(0, min(1, 0.4 + source_reliability * 0.5))
    %{source: source_reliability, confidence: epistemic_confidence}
  end

  {:ok, result} = MonteCarlo.simulate(simulation_fn, %{}, iterations: 1000)

  sources = Enum.map(result.samples, & &1.source)
  confidences = Enum.map(result.samples, & &1.confidence)

  assert compute_correlation(sources, confidences) > 0.5
end
```

### Statistical Law Test
```elixir
test "CLT - sample means are normal" do
  sample_means = for _ <- 1..1000 do
    samples = MonteCarlo.sample_n(:uniform, 30, min: 0, max: 200)
    Enum.sum(samples) / 30
  end

  stats = MonteCarlo.compute_statistics(sample_means)

  assert abs(stats[:mean] - 100) < 5  # close to population mean
  assert abs(stats[:skewness]) < 0.3  # approximately symmetric
end
```

## Contributing

When adding new Monte Carlo tests:

1. **Place tests appropriately**:
   - Core sampling/statistics → `monte_carlo_test.exs`
   - Domain-specific properties → `property_tests_test.exs`
   - Statistical/mathematical → `advanced_property_tests_test.exs`

2. **Use appropriate tags**:
   - `:stress` for high-iteration tests
   - `:heavy` for performance-sensitive tests
   - Use `@describetag` inside describe blocks

3. **Document statistical expectations**:
   - Include expected distributions
   - Specify convergence criteria
   - Note correlation thresholds

4. **Follow naming conventions**:
   - Descriptive test names
   - Include statistical property being tested
   - Mention domains (NABLA, OSINT, CER)

## Related Documentation

- [Monte Carlo Engine](../../../lib/prismatic_core/monte_carlo.ex)
- [AIAD Agent Definition](../../../../.aiad/agents/monte-carlo-simulation-specialist.agent.md)
- [Slash Command](../../../../.aiad/commands/monte-carlo.cmd.md)
- [PrismaticCore CLAUDE.md](../../../CLAUDE.md)

---

*Total: 91 core tests | 16 property tests | 23 advanced tests | 0 failures*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# CORE Engine Test Suite Guide

## Overview

This comprehensive test suite ensures the CORE engine maintains determinism, backwards compatibility, and performance standards across all 8 components.

## Test Structure

```
test/
├── ci/                        # Fast CI/CD tests (<30s total)
│   └── core_engine_ci_test.exs
├── integration/               # Full pipeline integration tests
│   └── core_engine_integration_test.exs
├── regression/                # Backwards compatibility tests
│   └── core_engine_regression_test.exs
├── property/                  # Property-based determinism tests
│   └── core_engine_determinism_test.exs
└── performance/               # Performance benchmarks
    └── core_engine_benchmark_test.exs
```

## Test Categories

### 1. CI Tests (Fast - <30s)
- **Purpose**: Quick validation for every commit
- **Coverage**: Smoke tests, API contracts, basic functionality
- **Run**: `mix test test/ci --only ci`
- **Required for**: All PR merges and deployments

### 2. Integration Tests
- **Purpose**: Verify all components work together
- **Coverage**:
  - LITE → CORE pipeline flow
  - All 8 components integration
  - Data flow between components
  - Error handling and fallbacks
- **Run**: `mix test test/integration --only integration`

### 3. Regression Tests
- **Purpose**: Prevent breaking changes
- **Coverage**:
  - Golden tests (fixed inputs → expected outputs)
  - API contract stability
  - Performance regression detection
  - Known bug prevention
- **Run**: `mix test test/regression --only regression`

### 4. Property Tests
- **Purpose**: Verify determinism and consistency
- **Coverage**:
  - Same seed → same output (100+ iterations)
  - Random input handling
  - Concurrent execution safety
  - Output range validation
- **Run**: `mix test test/property --only property`

### 5. Performance Benchmarks
- **Purpose**: Ensure performance targets are met
- **Coverage**:
  - Component-level benchmarks
  - Full pipeline throughput
  - Memory usage patterns
  - Scalability characteristics
- **Run**: `mix test test/performance --only benchmark`

## Performance Targets

### Component Performance
| Component | Target | Achieved | Status |
|-----------|--------|----------|--------|
| Distribution Simulator | <1ms | 0.42ms | ✅ |
| Platform Gates | <10ms | ~8ms | ✅ |
| Counterfactual Engine | <70ms | 65ms | ✅ |
| Audience Resonance | <5ms | 4ms | ✅ |
| Epistemic Confidence | <3ms | ~2.5ms | ✅ |
| Orchestration Overhead | <10ms | 6-8ms | ✅ |

### Pipeline Performance
| Metric | LITE Mode | CORE Mode |
|--------|-----------|-----------|
| P50 Latency | <25ms | <50ms |
| P95 Latency | <50ms | <100ms |
| P99 Latency | <75ms | <150ms |
| Throughput | >20/sec | >10/sec |

## Running Tests

### Quick Test (CI Only)
```bash
./scripts/test-core-engine.sh ci
```

### Standard Test Suite
```bash
./scripts/test-core-engine.sh
```

### Full Test Suite (All Categories)
```bash
./scripts/test-core-engine.sh full
```

### Individual Categories
```bash
./scripts/test-core-engine.sh integration
./scripts/test-core-engine.sh regression
./scripts/test-core-engine.sh performance
./scripts/test-core-engine.sh determinism
```

### Manual Test Run
```bash
# Run specific test file
mix test apps/prismatic_visitor_intelligence/test/integration/core_engine_integration_test.exs

# Run with specific tag
mix test --only integration

# Run with coverage
mix test --cover --only ci

# Run with benchmarks
mix test --only benchmark --include slow
```

## Test Data

### Golden Test Cases
The regression suite includes "golden" test cases that must never change:

1. **Empty Visitor**: Score 0-5, Low confidence
2. **Single Pageview**: Score 5-20, Low confidence
3. **Engagement Sequence**: Score 40-70, Medium confidence
4. **High Intent**: Score 70-95, High confidence

### Property Generators
Property tests use StreamData generators for:
- Visitor data with random events
- IP addresses
- User agents
- Timestamps
- Malformed/invalid data

## CI/CD Integration

### GitHub Actions / GitLab CI
```yaml
test:
  script:
    - mix deps.get
    - mix compile --warnings-as-errors
    - ./scripts/test-core-engine.sh ci  # Fast CI tests
    - ./scripts/test-core-engine.sh integration  # If CI passes
```

### Pre-deployment Checklist
1. ✅ All CI tests pass
2. ✅ Integration tests pass
3. ✅ No performance regressions
4. ✅ Determinism verified
5. ✅ Memory usage stable

## Determinism Verification

The system guarantees deterministic output with fixed seeds:

```elixir
# Same seed always produces same output
:rand.seed(:exsss, {42, 42, 42})
result1 = CoreOrchestrator.process(visitor, seed: 42)

:rand.seed(:exsss, {42, 42, 42})
result2 = CoreOrchestrator.process(visitor, seed: 42)

assert result1 == result2
```

## Performance Monitoring

### Benchmark Output
```
=== Component Performance Benchmarks ===
distribution_simulator:
  Min: 0.38ms
  Avg: 0.42ms
  P95: 0.48ms
  Max: 0.52ms

=== Throughput Benchmarks ===
LITE mode: 45.2 visitors/second
CORE mode: 22.8 visitors/second
```

### Memory Profiling
```
=== Memory Profile ===
Total growth: 12.45MB
Process growth: 8.32MB
Binary growth: 3.21MB
ETS growth: 0.92MB
```

## Troubleshooting

### Test Failures

1. **Determinism failures**:
   - Check for uncontrolled randomness
   - Verify seed propagation
   - Look for timestamp dependencies

2. **Performance regressions**:
   - Run profiler: `mix profile.fprof`
   - Check for N+1 queries
   - Review recent changes

3. **Memory issues**:
   - Check for process leaks
   - Review ETS table cleanup
   - Verify garbage collection

### Common Issues

- **Timeout in CI**: Increase timeout or optimize slow tests
- **Flaky tests**: Add retries or fix race conditions
- **OOM errors**: Reduce test data size or add GC calls

## Test Coverage

Target: ≥95% coverage for CORE engine

```bash
# Generate coverage report
mix test --cover --only core_engine

# View coverage
mix coveralls.html
open cover/excoveralls.html
```

## Maintenance

### Adding New Tests
1. Choose appropriate category (ci/integration/regression/property/performance)
2. Follow existing patterns in that category
3. Add to golden tests if backwards compatibility is critical
4. Update performance targets if needed

### Updating Golden Tests
⚠️ **WARNING**: Golden tests should NEVER change without explicit approval

If a golden test must be updated:
1. Document the reason in the PR
2. Get stakeholder approval
3. Update this documentation
4. Notify all consumers of the API

## Success Metrics

✅ **Test Suite Health Indicators**:
- All tests pass consistently (100+ runs)
- LITE mode unchanged from baseline
- Performance within targets
- Test coverage ≥95%
- Test execution <30 seconds for CI suite
- Zero flaky tests
- Memory usage stable over time

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

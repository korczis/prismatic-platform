# monte_carlo/benchmark/ - Performance Benchmarking

Benchmarking infrastructure for Monte Carlo engine performance validation and regression detection.

## Modules

| Module | Purpose |
|--------|---------|
| `behaviour.ex` | Benchmark behaviour contract -- standardized interface for benchmark suites |
| `runner.ex` | Benchmark execution engine with configurable iterations and warm-up |
| `ci.ex` | CI integration -- generates machine-readable benchmark reports for pipeline gates |
| `memory_profiler.ex` | Memory usage profiling during simulations |

## Usage

```bash
# Run full benchmark suite
mix monte_carlo.benchmark

# CI mode with JSON output
mix monte_carlo.benchmark --format json --output benchmarks/results.json
```

## Metrics Tracked

- Samples per second (throughput)
- Memory allocation per simulation
- Convergence rate across distributions
- Parallel efficiency (Flow vs sequential)

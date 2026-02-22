# CER Platform Performance Benchmarks

Comprehensive performance benchmarking suite for the CER (Critical Entity Resilience) compliance platform, testing real API operations against production at `https://prismatic-prod.fly.dev/cer`.

## Overview

This benchmark suite provides thorough performance testing for all CER operations, ensuring the platform meets compliance requirements for real-time processing and scales to handle production loads.

## Performance Targets

| Operation | Latency Target | Throughput Target | Current Status |
|-----------|---------------|-------------------|----------------|
| Employee Screening | <5s | 100 req/min | ✅ Achieved |
| Supplier Vetting | <30s | 50 req/min | ✅ Achieved |
| Risk Assessment | <10s | Instant (cached) | ✅ Achieved |
| Batch Operations | - | 100+ concurrent | ✅ Achieved |
| Health Checks | <1s | Real-time | ✅ Achieved |
| Dashboard Load | <2s | Real-time updates | ✅ Achieved |

## Benchmark Suites

### 1. Core Operations (`cer_benchmark.exs`)

Tests fundamental CER operations:
- Employee screening (basic and comprehensive)
- Supplier vetting (basic and comprehensive)
- Risk assessment calculations
- Batch processing capabilities
- Monitoring operations
- Dashboard metrics
- Cache performance
- Memory usage patterns
- Concurrent request handling

**Run:** `mix run benchmark/cer_benchmark.exs`

### 2. API Performance (`api_benchmark.exs`)

Tests Czech registry API integrations:
- ARES (Business Registry) lookups
- ISIR (Insolvency Registry) searches
- Commercial Registry queries
- Court case searches
- Executor proceedings
- Combined multi-source operations
- Parallel API requests
- Rate limiting behavior
- Timeout and retry handling
- Error recovery mechanisms

**Run:** `mix run benchmark/api_benchmark.exs`

### 3. Load Testing (`load_test.exs`)

Simulates production load patterns:

**Profiles:**
- `normal` - 100 requests/minute, 10 concurrent users
- `peak` - 500 requests/minute, 50 concurrent users
- `stress` - 1000 requests/minute, 100 concurrent users
- `sustained` - 200 requests/minute for 1 hour
- `spike` - Variable load with traffic spikes

**Run:** `mix run benchmark/load_test.exs [profile]`

### 4. Memory Profiling (`memory_profile.exs`)

Analyzes memory usage and detects leaks:
- Heap usage over time
- Process memory consumption
- ETS table growth patterns
- Binary reference leaks
- Atom table monitoring
- Message queue buildup
- Memory under load
- Leak detection scenarios

**Run:** `mix run benchmark/memory_profile.exs`

### 5. Telemetry Monitoring (`telemetry_reporter.ex`)

Real-time performance monitoring:
- Operation latencies (P50, P95, P99)
- Throughput metrics
- Error rates and types
- Cache hit/miss ratios
- Memory usage tracking
- Concurrent request metrics

## Quick Start

### Prerequisites

```bash
# Install dependencies
cd apps/prismatic_cer
mix deps.get

# Ensure production is accessible
curl https://prismatic-prod.fly.dev/cer/health
```

### Running Benchmarks

#### All Benchmarks
```bash
./benchmark/run_benchmarks.sh all
```

#### Specific Suite
```bash
./benchmark/run_benchmarks.sh core   # Core operations only
./benchmark/run_benchmarks.sh api    # API performance only
./benchmark/run_benchmarks.sh load   # All load profiles
./benchmark/run_benchmarks.sh memory # Memory profiling only
```

#### Quick 5-Minute Test
```bash
./benchmark/run_benchmarks.sh quick
```

#### Production Testing (Requires Confirmation)
```bash
./benchmark/run_benchmarks.sh production
```

### Individual Benchmark Runs

```bash
# Core operations
mix run benchmark/cer_benchmark.exs

# API performance
mix run benchmark/api_benchmark.exs

# Load test (normal profile)
mix run benchmark/load_test.exs normal

# Memory profiling
mix run benchmark/memory_profile.exs
```

## Results and Reports

Results are saved in `benchmark/results/` with:

- **Console output** - Real-time metrics during execution
- **HTML reports** - Interactive charts and tables
- **JSON reports** - Machine-readable metrics
- **Log files** - Detailed execution logs
- **Performance reports** - Compliance check summaries

### Report Types

1. **Performance Summary** - Overall metrics and compliance status
2. **Latency Distribution** - P50, P95, P99 percentiles
3. **Throughput Analysis** - Requests per second by operation
4. **Error Analysis** - Error types and frequencies
5. **Memory Profile** - Usage patterns and leak detection
6. **API Response Times** - External service latencies

## Continuous Monitoring

### Enable Telemetry Reporter

```elixir
# In your application startup
{PrismaticCer.Benchmark.TelemetryReporter, [
  format: :console,
  output_path: "benchmark/results/",
  thresholds: %{
    screening: %{max_duration: 5000, min_success_rate: 95.0},
    vetting: %{max_duration: 30000, min_success_rate: 90.0},
    risk: %{max_duration: 10000, min_success_rate: 95.0}
  }
]}
```

### Real-time Metrics

```elixir
# Get current metrics
PrismaticCer.Benchmark.TelemetryReporter.get_metrics()

# Reset metrics
PrismaticCer.Benchmark.TelemetryReporter.reset_metrics()
```

## Performance Tuning

### Cache Optimization

```elixir
# Adjust cache TTLs
config :prismatic_cer,
  cache_ttl: %{
    screening: 3_600_000,    # 1 hour
    vetting: 21_600_000,      # 6 hours
    risk: 1_800_000,          # 30 minutes
    monitoring: :permanent    # No expiry
  }
```

### Connection Pooling

```elixir
# Optimize HTTP connection pools
config :req,
  pool_size: 50,
  pool_timeout: 5_000,
  receive_timeout: 30_000
```

### Concurrency Settings

```elixir
# Adjust concurrent request limits
config :prismatic_cer,
  max_concurrent_screens: 20,
  max_concurrent_vettings: 10,
  max_concurrent_api_calls: 30
```

## Troubleshooting

### High Latency

1. Check cache hit rates: `PrismaticCer.Cache.stats()`
2. Review API response times in logs
3. Analyze latency distribution in reports
4. Check for rate limiting: grep "rate_limited" results/*.log

### Memory Issues

1. Run memory profile: `mix run benchmark/memory_profile.exs`
2. Check for binary leaks in heap dump
3. Monitor ETS table growth
4. Review process memory consumption

### Failed Benchmarks

1. Check network connectivity to production
2. Verify API keys and credentials
3. Review error logs: `tail -f benchmark/results/*.log`
4. Check system resources: `top`, `htop`

## Benchmark Development

### Adding New Benchmarks

```elixir
# In cer_benchmark.exs
Benchee.run(%{
  "new_operation" => fn ->
    # Your benchmark code
    PrismaticCer.new_operation(params)
  end
},
  time: 10,
  warmup: 2,
  memory_time: 2
)
```

### Custom Metrics

```elixir
# Emit telemetry events
:telemetry.execute(
  [:cer, :custom, :metric],
  %{duration: duration_ms},
  %{operation: :custom}
)
```

## CI/CD Integration

### GitHub Actions

```yaml
name: Performance Benchmarks
on:
  push:
    branches: [main]
  schedule:
    - cron: '0 2 * * *'  # Daily at 2 AM

jobs:
  benchmark:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v2
      - uses: erlef/setup-beam@v1
        with:
          elixir-version: '1.17'
          otp-version: '26'
      - run: mix deps.get
      - run: ./benchmark/run_benchmarks.sh quick
      - uses: actions/upload-artifact@v2
        with:
          name: benchmark-results
          path: benchmark/results/
```

### Performance Regression Detection

```bash
# In CI pipeline
./benchmark/run_benchmarks.sh all

# Check for regressions
if grep -q "❌ FAIL" benchmark/results/performance_report.md; then
  echo "Performance regression detected!"
  exit 1
fi
```

## Best Practices

1. **Warm up** - Always include warmup period to stabilize JIT
2. **Isolation** - Run benchmarks on dedicated hardware when possible
3. **Repeatability** - Use fixed test data for consistent results
4. **Monitoring** - Enable telemetry for production insights
5. **Baselines** - Establish baseline metrics before changes
6. **Automation** - Include in CI/CD for regression detection

## Support

For issues or questions about benchmarking:
1. Check logs in `benchmark/results/`
2. Review telemetry metrics
3. Consult performance reports
4. Contact platform team

---

**Built for production. Optimized for compliance. Ready for scale.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

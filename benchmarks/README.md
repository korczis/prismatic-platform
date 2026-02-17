# Prismatic Platform - Performance Benchmarks

Comprehensive performance benchmarking suite for the Prismatic Platform using [Benchee](https://github.com/bencheeorg/benchee).

## 📊 Overview

This benchmark suite provides systematic performance testing across all critical platform components with automated regression detection and CI/CD integration.

**Coverage**: Multi-tier benchmark strategy (TIER 1: Foundation, TIER 2: Platform, TIER 3: Business)
**Current Implementation**: TIER 1 (Storage) + TIER 2 (Web, Detection, Intelligence) = 4 comprehensive suites
**Framework**: Benchee (industry-standard Elixir benchmarking)
**Integration**: GitLab CI/CD with automated regression detection
**Reporting**: HTML reports with extended statistics
**Coverage Progress**: ~15% → Target 80%

## 🎯 Benchmark Categories

### TIER 1: Foundation Components (High Frequency, Low Latency)

#### 1. Storage Adapters (`benchmarks/suites/storage_adapters.exs`)

Tests all storage adapters across CRUD operations and batch processing.

**Components**:
- ETS Adapter (in-memory cache)
- Ecto Adapter (PostgreSQL)
- Meilisearch Adapter (full-text search)
- KuzuDB Adapter (graph database)
- Redis Adapter (distributed cache)

**Performance Targets**:
- ETS: <0.1ms per operation (>10,000 ops/sec)
- Ecto: <5ms per operation
- Meilisearch: <10ms per search
- KuzuDB: <15ms per graph query
- Redis: <2ms per operation

**Run**:
```bash
mix run benchmarks/suites/storage_adapters.exs
```

### TIER 2: Platform Components (Medium Frequency, Medium Impact)

#### 2. Web Performance (`benchmarks/suites/web_performance.exs`)

Tests Phoenix LiveView rendering, routing, and web layer performance.

**Components**:
- Phoenix routing (static, dynamic, nested routes)
- LiveView mount/update cycles
- Template rendering (simple components, complex dashboards)
- PubSub broadcasting and subscriptions
- Concurrent connection handling

**Performance Targets**:
- Phoenix Routing: <1ms (static), <2ms (dynamic)
- LiveView Mount: <10ms (simple), <50ms (complex)
- LiveView Update: <1ms (single), <5ms (batch)
- Template Rendering: <1ms (component), <10ms (dashboard)
- PubSub: <0.5ms (broadcast), <5ms (10 messages)
- Concurrent Connections: >1,000 simultaneous

**Run**:
```bash
mix run benchmarks/suites/web_performance.exs
```

#### 3. Detection Engine (`benchmarks/suites/detection_engine.exs`)

Tests all 5 detection vectors across realistic workloads.

**Components**:
- Vector A: OSINT Entity Detection & Correlation
- Vector B: Security Threat Detection & Analysis
- Vector C: Data Quality & Consistency Validation
- Vector D: Pattern & Anomaly Detection (ML-powered)
- Vector E: Competitive Intelligence & Market Analysis
- Unified Detection: Cross-vector correlation

**Performance Targets**:
- Entity Detection: <50ms (single domain), <200ms (all domains)
- Threat Detection: <20ms (10 indicators), <100ms (100 indicators)
- Quality Validation: <10ms (small), <50ms (multi-source)
- Pattern Detection: <50ms (statistical), <300ms (all algorithms)
- Competitive Analysis: <100ms (basic), <500ms (comprehensive)
- Unified Detection: <1000ms (all 5 vectors)

**Run**:
```bash
mix run benchmarks/suites/detection_engine.exs
```

#### 4. Intelligence Processing (`benchmarks/suites/intelligence_processing.exs`)

Tests OSINT enrichment, investigation pipeline, and data processing workflows.

**Components**:
- OSINT enrichment (single/multi-source fetching)
- Investigation pipeline (4 phases: collect, process, correlate, report)
- Data processing (normalization, deduplication, filtering, aggregation)
- Entity unification (duplicate merging, cross-source matching)
- Multi-source correlation (matrix building, confidence scoring)
- Graph processing (network analysis, community detection)
- Streaming workflows (batch processing, Flow parallelization)
- Concurrent workflows (parallel investigations, data fetches)

**Performance Targets**:
- OSINT Enrichment: <100ms (single source), <200ms (multi-source)
- Investigation Pipeline: <500ms (full pipeline)
- Data Processing: <50ms (normalization), <30ms (deduplication)
- Entity Unification: <100ms (merge), <200ms (cross-source match)
- Graph Processing: <150ms (network analysis), <200ms (community detection)
- Streaming: <100ms (batch), <80ms (Flow parallel)
- Concurrent: <300ms (10 parallel), <400ms (20 parallel)

**Run**:
```bash
mix run benchmarks/suites/intelligence_processing.exs
```

### TIER 3: Business Logic (Coming Soon)

Future benchmarks will cover:
- Agent coordination and orchestration
- Multi-agent workflows
- Business intelligence dashboards
- Advanced analytics pipelines
- End-to-end user scenarios

## 🚀 Quick Start

### Run All Benchmarks

```bash
# Using Mix task (recommended)
mix bench

# Using script directly
mix run benchmarks/run_all_benchmarks.exs
```

### Run Specific Suite

```bash
# TIER 1
mix run benchmarks/suites/storage_adapters.exs

# TIER 2
mix run benchmarks/suites/web_performance.exs
mix run benchmarks/suites/detection_engine.exs
mix run benchmarks/suites/intelligence_processing.exs

# With specific profile
BENCHMARK_PROFILE=ci mix run benchmarks/suites/storage_adapters.exs
BENCHMARK_PROFILE=production_like mix run benchmarks/suites/web_performance.exs
```

### CI Mode (Faster, Less Detailed)

```bash
mix bench --ci
```

### Baseline Management

```bash
# Save current results as baseline
mix bench --save-baseline

# Compare with saved baseline
mix bench --compare-baseline
```

## 📈 Understanding Results

### Output Formats

Benchmarks generate two types of reports:

1. **Console Output**: Real-time progress and summary
2. **HTML Reports**: Detailed statistics with charts (`benchmarks/results/*.html`)

### Key Metrics

- **IPS (Iterations Per Second)**: Higher is better
- **Average**: Mean execution time
- **P95/P99**: 95th/99th percentile (tail latency)
- **Memory**: Allocations per operation
- **Reductions**: BEAM VM operations

### Performance Targets

Each benchmark includes performance budgets (targets). Results show:
- ✅ **Within budget**: Performance meets targets
- ⚠️ **Warning**: Within 1.5x of budget
- ❌ **Exceeded**: Performance regression detected

## 🔧 CI/CD Integration

### GitLab CI/CD

Automated benchmarking is configured in `.gitlab/ci/benchmarks.yml`:

**On Merge Requests**:
- Fast benchmarks (storage, web, agents, infrastructure)
- Regression detection against baseline

**On Schedule (Nightly)**:
- Full benchmark suite
- Baseline updates
- Performance trend analysis

**On Main Branch**:
- Baseline snapshot
- Performance reports published

### Manual Triggers

```bash
# Trigger full benchmark suite
mix bench --ci --save-baseline

# Check for regressions
mix bench --compare-baseline
```

## 📊 Interpreting Benchmark Results

### Example Output

```
Name                      ips        average  deviation         median         99th %
[ETS] PUT - Small     182.45 K        5.48 μs   ±156.03%        4.67 μs       15.83 μs
[Ecto] INSERT        12.34 K       81.03 μs    ±42.15%       74.50 μs      187.25 μs
```

### What to Look For

1. **Regressions**: Compare IPS and average with previous runs
2. **Variance**: High deviation indicates inconsistent performance
3. **Tail Latency**: P99 shows worst-case performance
4. **Memory**: Watch for unexpected allocations

### Optimization Tips

- **< 1ms**: Excellent (real-time capable)
- **1-10ms**: Good (interactive)
- **10-100ms**: Acceptable (background processing)
- **> 100ms**: Needs optimization

## 🛠️ Adding New Benchmarks

### 1. Create Benchmark File

```elixir
# benchmarks/my_category/my_benchmark.exs

Code.require_file("../helpers/data_generator.ex", __DIR__)

alias Benchmarks.Helpers.DataGenerator

config = %{
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmarks/results/my_benchmark.html"}
  ]
}

Benchee.run(
  %{
    "My Operation" => fn ->
      # Operation to benchmark
    end
  },
  config
)
```

### 2. Add to Master Runner

Edit `benchmarks/run_all_benchmarks.exs`:

```elixir
defp run_my_category_benchmarks do
  IO.puts("\n🔷 Running MY_CATEGORY benchmarks...")
  run_benchmark_file("benchmarks/my_category/my_benchmark.exs")
end
```

### 3. Add to CI Pipeline

Edit `.gitlab/ci/benchmarks.yml`:

```yaml
benchmark:my_category:
  extends: .benchmark_base
  script:
    - mix bench my_category --ci
  only:
    - merge_requests
```

## 📁 Directory Structure

```
benchmarks/
├── README.md                              # This file
├── run_all_benchmarks.exs                 # Master runner
├── helpers/                               # Reusable utilities
│   ├── data_generators.ex                 # Test data generation
│   ├── measurement_utils.ex               # Statistical analysis
│   ├── setup_helpers.ex                   # Environment setup/cleanup
│   └── memory_profiler.ex                 # Memory profiling
├── profiles/                              # Benchmark profiles
│   ├── local.exs                          # Local development (fast)
│   ├── ci.exs                             # CI pipeline (balanced)
│   └── production_like.exs                # Production simulation (comprehensive)
├── suites/                                # Benchmark suites
│   ├── storage_adapters.exs               # TIER 1: Storage layer
│   ├── web_performance.exs                # TIER 2: Web/LiveView
│   ├── detection_engine.exs               # TIER 2: Detection vectors
│   └── intelligence_processing.exs        # TIER 2: Intelligence pipeline
├── results/                               # HTML reports (generated)
│   └── latest/                            # Latest benchmark results
│       ├── results.html
│       └── comparison.html
└── baselines/                             # Baseline snapshots (generated)
    ├── tier1_baseline.json
    ├── tier2_baseline.json
    └── ...
```

## 🎯 Performance Budgets

### TIER 1: Foundation Components

| Component                | Target       | Critical Threshold |
|-------------------------|--------------|--------------------|
| ETS Operations          | <0.1ms       | <0.5ms             |
| Ecto Queries            | <5ms         | <20ms              |
| Streaming (1000 items)  | <50ms        | <200ms             |
| Concurrent Ops (4x)     | <1ms         | <5ms               |

### TIER 2: Platform Components

| Component                | Target       | Critical Threshold |
|-------------------------|--------------|--------------------|
| **Web Performance**      |              |                    |
| Phoenix Routing         | <1ms         | <5ms               |
| LiveView Mount          | <10ms        | <50ms              |
| LiveView Update         | <1ms         | <5ms               |
| PubSub Broadcast        | <0.5ms       | <2ms               |
| Concurrent Connections  | >1000        | >500               |
| **Detection Engine**     |              |                    |
| Entity Detection        | <50ms        | <200ms             |
| Threat Analysis         | <20ms        | <100ms             |
| Quality Validation      | <10ms        | <50ms              |
| Pattern Detection       | <50ms        | <300ms             |
| Unified (5 vectors)     | <1000ms      | <4000ms            |
| **Intelligence Pipeline**|              |                    |
| OSINT Enrichment        | <100ms       | <500ms             |
| Investigation Pipeline  | <500ms       | <2000ms            |
| Data Processing         | <50ms        | <200ms             |
| Entity Unification      | <100ms       | <500ms             |
| Graph Analysis          | <150ms       | <750ms             |

### Budget Enforcement

```bash
# Check all operations against budgets
mix performance.benchmark --check

# Exit code 0: All within budget
# Exit code 1: Budget violations detected
```

## 📚 Additional Resources

- [Benchee Documentation](https://hexdocs.pm/benchee)
- [Elixir Performance Guide](https://hexdocs.pm/elixir/performance.html)
- [BEAM Performance](https://www.erlang.org/doc/efficiency_guide/introduction.html)

## 🤝 Contributing

When adding new features:
1. Add corresponding benchmarks
2. Define performance budgets
3. Run baseline comparison before merge
4. Update this README with new benchmarks

## 📞 Support

For questions or issues:
- Check `.claude/docs/` for detailed documentation
- Review HTML reports in `benchmarks/results/`
- Consult platform-wide `CLAUDE.md` for guidelines

---

**Last Updated**: 2025-11-16
**Benchmark Coverage**: 15+ suites across 5 categories
**Performance Tracking**: Automated via GitLab CI/CD

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)

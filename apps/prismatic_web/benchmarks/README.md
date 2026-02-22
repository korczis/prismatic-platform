# Metrics System Benchmarking Suite

**ARCHER SUPREME Performance Validation Ecosystem**

NO MERCY / NO DOUBTS Doctrine Enforcement

---

## Overview

This comprehensive benchmarking suite validates the performance of ALL components in the metrics system. Every aspect of the system is benchmarked to ensure production readiness under the strictest performance standards.

## Directory Structure

```
benchmarks/
├── README.md                              # This file
├── run_all_benchmarks.exs                 # Master orchestrator
├── metrics_history_benchmark.exs          # HistoryManager benchmarks
├── metrics_collector_benchmark.exs        # Collector benchmarks
├── metrics_integration_benchmark.exs      # End-to-end integration benchmarks
├── metrics_storage_benchmark.exs          # ETS storage benchmarks
├── metrics_session_context_benchmark.exs  # Session context I/O benchmarks
├── results/                               # HTML benchmark results
└── reports/                               # Unified markdown reports
```

## Benchmark Suites

### 1. HistoryManager Benchmark (`metrics_history_benchmark.exs`)

Tests the `PrismaticWeb.Metrics.HistoryManager` GenServer:

- **Recording Performance**: Single, batch, concurrent metric recording
- **Retrieval Performance**: Different data sizes, limit variations
- **Analysis Performance**: 3NL framework, NABLA integration, trend analysis
- **Memory Performance**: GC impact, buffer limits, memory growth
- **Session Context**: Save/load operations
- **Concurrency Testing**: Multi-process access patterns
- **Stress Testing**: Sustained load scenarios

**Performance Targets**:
- Recording: >10,000 ops/sec
- Retrieval (100 entries): <10ms
- Analysis (1000 points): <100ms
- Memory growth: <50MB for 10,000 entries

### 2. Collector Benchmark (`metrics_collector_benchmark.exs`)

Tests the `PrismaticWeb.Metrics.Collector` GenServer:

- **Recording Performance**: Latency, throughput, error recording
- **Cast Performance**: Fire-and-forget operations
- **Call Performance**: Synchronous metric retrieval
- **Summary Calculation**: Aggregation at various scales
- **Concurrent Collection**: Multi-producer scenarios
- **Threshold Processing**: Alert handling
- **Circuit Breaker**: State management
- **Telemetry Handlers**: Event processing

**Performance Targets**:
- Event throughput: >50,000 events/sec
- Recording latency: <100us per event
- Summary calculation: <10ms
- Concurrent scaling: >80% efficiency

### 3. Integration Benchmark (`metrics_integration_benchmark.exs`)

Tests the complete metrics flow end-to-end:

- **End-to-End Flow**: Collector -> HistoryManager -> Storage
- **Data Consistency**: Verification across layers
- **Cross-Session**: Persistence and recovery
- **PubSub Integration**: Broadcast performance
- **3NL Integration**: Framework connectivity
- **Recovery Performance**: State restoration
- **Stress Integration**: System-wide load testing

**Performance Targets**:
- End-to-end latency: <5ms per metric
- Flow throughput: >20,000 events/sec
- Persistence (10k entries): <100ms
- Recovery: <500ms for full state

### 4. Storage Benchmark (`metrics_storage_benchmark.exs`)

Tests raw ETS storage operations:

- **Insert Performance**: Various table types, batch operations
- **Lookup Performance**: Different access patterns
- **Update Performance**: In-place modifications
- **Delete Performance**: Single and bulk operations
- **Select/Query**: Pattern matching, aggregations
- **Memory Performance**: Growth patterns, GC impact
- **Concurrent Access**: Read/write concurrency options
- **Buffer Management**: FIFO, rolling buffers
- **Cleanup/Retention**: Time-based, pattern-based

**Performance Targets**:
- ETS operations: >100,000 ops/sec
- Insert latency: <10us per operation
- Lookup latency: <5us per operation
- Concurrent efficiency: >80%

### 5. Session Context Benchmark (`metrics_session_context_benchmark.exs`)

Tests JSON serialization and file I/O:

- **JSON Encoding**: Various data sizes
- **JSON Decoding**: Parsing performance
- **File Write**: Throughput and latency
- **File Read**: Sequential and streaming
- **Full Persistence Cycle**: Complete save/load
- **Data Size Scaling**: Linear scaling analysis
- **Compression**: Gzip integration
- **Recovery Scenarios**: Corruption detection, merging

**Performance Targets**:
- Session save (10k entries): <100ms
- Session load (10k entries): <100ms
- JSON encoding: >100,000 entries/sec
- JSON decoding: >100,000 entries/sec
- File write: >50MB/sec
- File read: >100MB/sec

## Running Benchmarks

### Run All Benchmarks (Master Orchestrator)

```bash
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs
```

### Run All Benchmarks (Quick Mode)

```bash
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --quick
```

### Run All Benchmarks (Full Mode)

```bash
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --full
```

### Run Specific Suite

```bash
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --suite HistoryManager
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --suite Storage
```

### Run Individual Benchmarks

```bash
mix run apps/prismatic_web/benchmarks/metrics_history_benchmark.exs
mix run apps/prismatic_web/benchmarks/metrics_collector_benchmark.exs
mix run apps/prismatic_web/benchmarks/metrics_integration_benchmark.exs
mix run apps/prismatic_web/benchmarks/metrics_storage_benchmark.exs
mix run apps/prismatic_web/benchmarks/metrics_session_context_benchmark.exs
```

## Output

### HTML Reports

Benchee generates detailed HTML reports in `results/`:

- `recording_TIMESTAMP.html`
- `retrieval_TIMESTAMP.html`
- `analysis_TIMESTAMP.html`
- `collector_recording_TIMESTAMP.html`
- `integration_e2e_TIMESTAMP.html`
- `storage_insert_TIMESTAMP.html`
- `session_json_encode_TIMESTAMP.html`
- ... and many more

### Unified Reports

The orchestrator generates markdown reports in `reports/`:

- `benchmark-report-TIMESTAMP.md` - Timestamped report
- `LATEST_BENCHMARK_REPORT.md` - Always points to latest run

## Performance Regression Tracking

### Baseline Comparison

To track regressions, save baseline results:

```bash
# Run benchmarks and save as baseline
mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs
cp benchmarks/reports/LATEST_BENCHMARK_REPORT.md benchmarks/reports/BASELINE.md
```

### Compare Against Baseline

Manually compare HTML reports or use Benchee's comparison features.

## CI/CD Integration

### GitHub Actions Example

```yaml
- name: Run Performance Benchmarks
  run: |
    mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --quick

- name: Upload Benchmark Results
  uses: actions/upload-artifact@v3
  with:
    name: benchmark-results
    path: apps/prismatic_web/benchmarks/results/
```

### GitLab CI Example

```yaml
benchmark:
  stage: performance
  script:
    - mix run apps/prismatic_web/benchmarks/run_all_benchmarks.exs --quick
  artifacts:
    paths:
      - apps/prismatic_web/benchmarks/results/
      - apps/prismatic_web/benchmarks/reports/
```

## NO MERCY / NO DOUBTS Standards

All performance targets are **absolute minimums**:

1. **No Exceptions**: Every target must be met
2. **No Exemptions**: No component is exempt from benchmarking
3. **Immediate Action**: Regressions require immediate resolution
4. **Continuous Validation**: Benchmarks run on every significant change
5. **Production First**: Performance is a first-class requirement

## Dependencies

Ensure `benchee` and `benchee_html` are in your dependencies:

```elixir
# mix.exs
defp deps do
  [
    {:benchee, "~> 1.0", only: :dev},
    {:benchee_html, "~> 1.0", only: :dev}
  ]
end
```

## Architecture

```
                    ┌─────────────────────────────────────┐
                    │     Master Orchestrator             │
                    │   (run_all_benchmarks.exs)          │
                    └────────────────┬────────────────────┘
                                     │
          ┌──────────────────────────┼──────────────────────────┐
          │                          │                          │
          ▼                          ▼                          ▼
┌─────────────────┐       ┌─────────────────┐       ┌─────────────────┐
│  HistoryManager │       │    Collector    │       │   Integration   │
│   Benchmark     │       │   Benchmark     │       │   Benchmark     │
└─────────────────┘       └─────────────────┘       └─────────────────┘
          │                          │                          │
          ▼                          ▼                          ▼
┌─────────────────┐       ┌─────────────────┐       ┌─────────────────┐
│    Storage      │       │ Session Context │       │    Unified      │
│   Benchmark     │       │   Benchmark     │       │    Reports      │
└─────────────────┘       └─────────────────┘       └─────────────────┘
```

## Contributing

When adding new benchmarks:

1. Follow the existing file structure
2. Include comprehensive documentation
3. Set realistic but strict performance targets
4. Use Benchee with HTML output
5. Add to the orchestrator suite list
6. Update this README

---

**ARCHER SUPREME Performance Validation Suite**

*AIAD Compliant | NO MERCY / NO DOUBTS*

*Generated: 2025-12-28*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

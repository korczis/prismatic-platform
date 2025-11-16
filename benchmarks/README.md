# Prismatic Platform - Performance Benchmarks

Comprehensive performance benchmarking suite for the Prismatic Platform using [Benchee](https://github.com/bencheeorg/benchee).

## 📊 Overview

This benchmark suite provides systematic performance testing across all critical platform components with automated regression detection and CI/CD integration.

**Coverage**: 15+ benchmark suites across 5 major categories
**Framework**: Benchee (industry-standard Elixir benchmarking)
**Integration**: GitLab CI/CD with automated regression detection
**Reporting**: HTML reports with extended statistics

## 🎯 Benchmark Categories

### 1. Storage Benchmarks (`benchmarks/storage/`)

Tests all storage adapters across CRUD operations and batch processing.

**File**: `storage_adapters_benchmark.exs`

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
mix bench storage
# or
mix run benchmarks/storage/storage_adapters_benchmark.exs
```

### 2. Web Benchmarks (`benchmarks/web/`)

Tests Phoenix LiveView rendering, real-time updates, and web performance.

**File**: `liveview_performance_benchmark.exs`

**Components**:
- LiveView mount/render cycles
- Component rendering
- PubSub broadcasts
- Form validation
- Real-time dashboard updates

**Performance Targets**:
- Initial mount: <50ms
- Render cycle: <10ms
- Update patch: <5ms
- PubSub broadcast: <2ms
- Component render: <3ms

**Run**:
```bash
mix bench web
# or
mix run benchmarks/web/liveview_performance_benchmark.exs
```

### 3. Agent Benchmarks (`benchmarks/agents/`)

Tests agent coordination, orchestration, and multi-agent systems.

**File**: `agent_coordination_benchmark.exs`

**Components**:
- Agent registry operations
- Task queue management
- Load balancing
- Workflow orchestration
- Agent-to-agent communication

**Performance Targets**:
- Agent registration: <1ms
- Task enqueue: <2ms
- Agent selection: <5ms
- Workflow submission: <10ms
- Task execution overhead: <20ms

**Run**:
```bash
mix bench agents
# or
mix run benchmarks/agents/agent_coordination_benchmark.exs
```

### 4. Intelligence Benchmarks (`benchmarks/intelligence/`)

Tests OSINT collection, correlation, and intelligence processing.

**File**: `intelligence_processing_benchmark.exs`

**Components**:
- OSINT data collection (multiple sources)
- Entity correlation and matching
- Threat detection and analysis
- Data quality validation
- Report generation

**Performance Targets**:
- Single source collection: <500ms
- Multi-source correlation: <2000ms
- Entity matching: <100ms
- Threat analysis: <200ms
- Report generation: <1000ms

**Run**:
```bash
mix bench intelligence
# or
mix run benchmarks/intelligence/intelligence_processing_benchmark.exs
```

### 5. Infrastructure Benchmarks (`benchmarks/infrastructure/`)

Tests core infrastructure: Blackboard, NanoPubSub, and mycelial event spine.

**Files**:
- `blackboard_benchmark.exs` - In-memory coordination
- `mycelial_event_spine_benchmark.exs` - Event infrastructure

**Components**:
- Blackboard ETS operations (PUT, GET, QUERY, DELETE)
- NanoPubSub (publish, subscribe, broadcast)
- Mycelial event emission and propagation
- Multi-orchestrator coordination

**Performance Targets**:
- Blackboard PUT: <0.05ms (>20,000 ops/sec)
- Blackboard GET: <0.01ms (>100,000 ops/sec)
- NanoPubSub publish: <0.1ms (>10,000 msgs/sec)
- Event emission: <0.5ms
- Event propagation: <1ms

**Run**:
```bash
mix bench infrastructure
# or
mix run benchmarks/infrastructure/blackboard_benchmark.exs
mix run benchmarks/infrastructure/mycelial_event_spine_benchmark.exs
```

## 🚀 Quick Start

### Run All Benchmarks

```bash
# Using Mix task (recommended)
mix bench

# Using script directly
mix run benchmarks/run_all_benchmarks.exs
```

### Run Specific Category

```bash
mix bench storage
mix bench web
mix bench agents
mix bench intelligence
mix bench infrastructure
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
├── README.md                          # This file
├── run_all_benchmarks.exs             # Master runner
├── helpers/
│   └── data_generator.ex              # Test data generators
├── storage/
│   └── storage_adapters_benchmark.exs # Storage benchmarks
├── web/
│   └── liveview_performance_benchmark.exs # Web benchmarks
├── agents/
│   └── agent_coordination_benchmark.exs # Agent benchmarks
├── intelligence/
│   └── intelligence_processing_benchmark.exs # OSINT benchmarks
├── infrastructure/
│   ├── blackboard_benchmark.exs       # Blackboard benchmarks
│   └── mycelial_event_spine_benchmark.exs # Event spine benchmarks
├── results/                           # HTML reports (generated)
│   ├── storage_adapters.html
│   ├── liveview_performance.html
│   └── ...
└── baselines/                         # Baseline snapshots (generated)
    ├── baseline_2025-11-16.json
    └── ...
```

## 🎯 Performance Budgets

### Current Targets

| Component                | Target       | Critical Threshold |
|-------------------------|--------------|--------------------|
| ETS Operations          | <0.1ms       | <0.5ms             |
| Database Queries        | <5ms         | <20ms              |
| LiveView Render         | <10ms        | <50ms              |
| Agent Operations        | <5ms         | <20ms               |
| OSINT Collection        | <500ms       | <2000ms            |
| Event Emission          | <0.5ms       | <2ms               |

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

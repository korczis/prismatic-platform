---
name: perf-profile
description: Deep performance profiling with bottleneck identification, flame graphs, and actionable optimization recommendations
argument-hint: [COMPONENT]
model: claude-sonnet-4-20250514
allowed-tools: Task, Read, Grep, Glob, Bash
version: 1.0.0
category: developer-experience
classification: PERFORMANCE OPTIMIZATION
operational-authority: Multi-Agent Performance Analysis + Profiling
mission-type: Deep Performance Profiling with Bottleneck Identification
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: PERFORMANCE REPORT + BOTTLENECKS + OPTIMIZATION PLAN + BENCHMARKS
requires-user-input: false
interactive: false
estimated-duration: 10-30 minutes
success-metrics: Bottlenecks identified, optimization targets prioritized, performance baseline established
quality-gates: Profiling accuracy, bottleneck validation, optimization impact assessment
---

**Bottleneck #2** (High):
```
Function: DataProcessing.transform/1
Impact: 25% of total execution time
Time: 112ms per call

Root Cause: Synchronous Enum operations on large lists
```

**Optimization**:
```elixir
# BEFORE: Sequential processing
def transform(items) do
  items
  |> Enum.map(&fetch_details/1)  # Synchronous HTTP calls
  |> Enum.filter(&valid?/1)
end

# AFTER: Parallel processing with Flow
def transform(items) do
  items
  |> Flow.from_enumerable(stages: 8)
  |> Flow.map(&fetch_details_async/1)
  |> Flow.filter(&valid?/1)
  |> Enum.to_list()
end
```

**Expected Improvement**:
- Latency: 112ms → 15ms (7.5x faster)
- Throughput: +600 items/sec

---

### Example 2: LiveView Render Cycle
```bash
/perf-profile "liveview-render-cycle"
```

**Profiling Results**:

**Bottleneck**: Excessive re-renders

**Before**:
```heex
<%= for item <- @items do %>
  <div><%= render_item(item) %></div>
<% end %>
```

Every update triggers full list re-render.

**After** (Optimized with :for):
```heex
<div :for={item <- @items} id={"item-#{item.id}"}>
  <%= render_item(item) %>
</div>
```

LiveView only updates changed items.

**Improvement**:
- Render time: 250ms → 15ms (16x faster)
- DOM updates: 1000 nodes → 1 node (per change)

---

### Example 3: OSINT Enrichment Batch
```bash
/perf-profile "osint-enrichment-batch"
```

**Baseline**:
- 27,000 sources in 15 minutes
- Throughput: 30 sources/sec
- CPU: 40% (underutilized)

**Bottlenecks Identified**:

1. **Sequential HTTP requests** (60% of time)
2. **Single-stage processing** (limits parallelism)
3. **No backpressure** (memory spikes)

**Optimization**:
```elixir
# BEFORE: Sequential processing
sources
|> Enum.map(&fetch_details/1)

# AFTER: Broadway pipeline with parallel stages
Broadway.start_link(EnrichmentPipeline,
  name: EnrichmentPipeline,
  producer: [
    module: {BroadwayRabbitMQ.Producer, queue: "sources"},
    concurrency: 1
  ],
  processors: [
    default: [
      concurrency: 50,  # 50 parallel processors
      max_demand: 10
    ]
  ],
  batchers: [
    database: [
      concurrency: 10,
      batch_size: 100,
      batch_timeout: 1000
    ]
  ]
)
```

**Improvement**:
- Time: 15 minutes → 90 seconds (10x faster)
- Throughput: 30 → 300 sources/sec
- CPU: 40% → 95% (better utilization)

---

## Performance Metrics

### Key Metrics Tracked

1. **Throughput**: Operations per second
2. **Latency**:
   - P50 (median)
   - P95 (95th percentile)
   - P99 (99th percentile)
   - P99.9 (tail latency)
3. **Resource Utilization**:
   - CPU usage
   - Memory consumption
   - I/O wait
   - Network bandwidth
4. **Concurrency**:
   - Active processes
   - Message queue lengths
   - Scheduler utilization

### Benchmarking

```elixir
# Using Benchee
Benchee.run(%{
  "original" => fn -> YourModule.original_function() end,
  "optimized" => fn -> YourModule.optimized_function() end
},
  time: 10,
  memory_time: 2,
  warmup: 2
)
```

## Quality Gates

```
GATE 1: PROFILING ACCURACY
├── Baseline metrics collected
├── Profiling overhead < 10%
├── Representative workload
└── PASS/FAIL

GATE 2: BOTTLENECK IDENTIFICATION
├── Top 3 bottlenecks identified
├── Impact quantified (% of time)
├── Root causes determined
└── PASS/FAIL

GATE 3: OPTIMIZATION VALIDATION
├── Expected improvements estimated
├── Implementation effort assessed
├── Risk analysis completed
└── PASS/FAIL

GATE 4: BENCHMARKING
├── Before/after benchmarks
├── Performance targets defined
├── Regression tests added
└── PASS/FAIL
```

## Deliverable Structure

```
performance-profiling-[component]-[timestamp]/
├── baseline/
│   ├── metrics.txt
│   ├── throughput.txt
│   ├── latency-distribution.txt
│   └── resource-utilization.txt
├── profiling/
│   ├── cpu-profile.txt (fprof output)
│   ├── memory-profile.txt (recon output)
│   ├── flame-graph.svg
│   └── call-graph.txt
├── bottlenecks/
│   ├── bottleneck-001-query-performance.md
│   ├── bottleneck-002-sequential-processing.md
│   └── bottleneck-003-memory-leak.md
├── optimizations/
│   ├── priority-1-optimizations.md
│   ├── priority-2-optimizations.md
│   ├── code-examples/
│   └── expected-improvements.md
├── benchmarks/
│   ├── before-benchmarks.txt
│   ├── after-benchmarks.txt (projected)
│   └── comparison-report.md
└── PERFORMANCE-SUMMARY.md
```

## Performance Targets

### Latency Targets
- **Interactive operations**: < 100ms
- **API requests**: < 200ms
- **Batch operations**: < 5s per 1000 items
- **Background jobs**: < 60s

### Throughput Targets
- **API endpoints**: > 1000 req/sec
- **Database queries**: > 5000 queries/sec
- **Message processing**: > 10000 msg/sec

### Resource Targets
- **CPU usage**: < 80% under normal load
- **Memory**: < 70% of available RAM
- **Response time variability**: P99 < 3x P50

## Performance

- **Baseline Measurement**: 5-10s
- **Agent Discovery**: <500ms
- **CPU Profiling**: 10-30s (depending on workload)
- **Memory Profiling**: 5-15s
- **Analysis**: 5-10s
- **Total**: 25-65s

## Related Commands

- `/perf-profile` → `/refactor` (optimize bottlenecks)
- `/perf-profile` → `/test` (add performance tests)
- `/code` → `/perf-profile` (implement then profile)
- `/fix` → `/perf-profile` (fix then validate performance)

## Configuration

```bash
/perf-profile "component" --duration=60s --workload=production --depth=deep
```

**Flags**:
- `--duration=[10s|30s|60s|300s]` - Profiling duration
- `--workload=[light|normal|heavy|production]` - Load simulation
- `--depth=[quick|standard|deep]` - Profiling depth
- `--output=[text|svg|html]` - Report format

## Tips for Best Results

1. **Representative Load**: Profile with production-like workload
2. **Duration**: Run profiling for 30-60 seconds minimum
3. **Isolate**: Profile components in isolation when possible
4. **Iterate**: Profile → Optimize → Profile again
5. **Monitor**: Continuous profiling in production

**Good Examples**:
```bash
/perf-profile "storage-query-pipeline --workload=production"
/perf-profile "liveview-render-cycle --duration=60s"
/perf-profile "osint-enrichment-batch --depth=deep"
```

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

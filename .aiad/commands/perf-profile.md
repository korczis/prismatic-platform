
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/perf-profile`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /perf-profile - Command Specification

**Command**: `/perf-profile` **Agent**: `performance-monitoring-specialist` **Category**:
intelligence **Priority**: normal

## Description

Deep performance profiling with bottleneck identification, flame graphs, and actionable optimization
recommendations

## Command Specification

`command-spec yaml command-spec: id: "perf-profile" name: "/perf-profile" version: "1.0.0" agent: "performance-profiling-agent" invocation: prefix: "/" argument_hint: "[COMPONENT]" model: "claude-opus-4.5" tools: [Task, Read, Grep, Glob, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "intelligence" priority: "normal" source: ".claude/commands/perf-profile.md" migrated_at: "2025-11-13T20:34:40.047649Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **performance-profiling-agent** agent, which provides: - Strategic
execution capabilities - Expert domain knowledge - Coordinated multi-agent workflows -
Quality-assured deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/perf-profile "storage-query-pipeline"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# 📈 /perf-profile - Performance Profiling Command

| Attribute | Value | |-----------|-------| | **Classification** | PERFORMANCE OPTIMIZATION | |
**Operational Authority** | Multi-Agent Performance Analysis | | **Mission Type** | Deep Performance
Profiling | | **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** | BOTTLENECKS +
OPTIMIZATION PLAN + BENCHMARKS |

Deep performance analysis with actionable optimization insights, flame graphs, and bottleneck
identification.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Component** | $1 (system, module, or operation to
profile) | | **Agent Discovery** | AUTOMATIC (performance + domain experts) | | **Profiling Depth**
| COMPREHENSIVE (CPU, memory, I/O, database) | | **Output Format** | Flame graphs, metrics,
recommendations |

## Command Workflow

```
USER INPUT: /perf-profile "storage-query-pipeline"
    ↓
PHASE 1: BASELINE MEASUREMENT
    ├── Current performance metrics
    ├── Throughput measurement
    ├── Latency distribution (P50, P95, P99)
    ├── Resource utilization
    └── Establish baseline
    ↓
PHASE 2: AGENT DISCOVERY
    ├── Discover performance experts
    ├── Select domain specialists
    ├── Include profiling experts
    └── Assemble performance team
    ↓
PHASE 3: COMPREHENSIVE PROFILING
    ├── CPU profiling (fprof, eprof)
    ├── Memory profiling (observer, recon)
    ├── Process analysis
    ├── Database query profiling
    ├── I/O profiling
    └── Network profiling
    ↓
PHASE 4: BOTTLENECK IDENTIFICATION
    ├── Hot path analysis
    ├── Slow function detection
    ├── Memory leaks
    ├── N+1 queries
    ├── Inefficient algorithms
    └── Resource contention
    ↓
PHASE 5: OPTIMIZATION RECOMMENDATIONS
    ├── Prioritize by impact
    ├── Generate optimization strategies
    ├── Code examples
    ├── Expected improvements
    └── Implementation effort
    ↓
PHASE 6: DELIVERABLE GENERATION
    ├── Flame graphs
    ├── Performance report
    ├── Optimization roadmap
    ├── Benchmarking results
    └── Deliverable: Complete profiling package
```

## Agent Discovery Algorithm

**Performance Team Selection**:

1. **Performance Expertise** (50%): - Always include: backend-performance-engineer (lead) -
Profiling specialists - Optimization experts

2. **Domain Matching** (35%): - "storage" → storage-core-architect, database-core-specialist -
"LiveView" → phoenix-liveview-specialist, frontend-dashboard-specialist - "OSINT" →
analytics-intelligence-commander, data processing experts

3. **Technology Matching** (15%): - Elixir/OTP → elixir-core-specialist - Database →
database-core-specialist - Distributed systems → coordination experts

## Profiling Tools & Techniques

### 1. CPU Profiling

**Tools**: `:fprof`, `:eprof`, `:cprof`

```elixir
# Profile a function
:fprof.trace([:start])
YourModule.your_function()
:fprof.trace([:stop])
:fprof.profile()
:fprof.analyse(dest: 'fprof_analysis.txt')
```

**Output Analysis**: - Function call counts - Total time spent - Time per call - Hot paths

### 2. Memory Profiling

**Tools**: `:observer`, `:recon`

```elixir
# Memory usage by process
:recon.proc_count(:memory, 10)

# Memory allocator info
:recon_alloc.memory(:allocated)

# Process info
:recon.info(pid, [:memory, :message_queue_len, :heap_size])
```

**Checks**: - Memory leaks - Large process heaps - Message queue buildup - Binary memory usage

### 3. Database Query Profiling

**Ecto Query Analysis**:

```elixir
# Enable query logging
config :my_app, MyApp.Repo,
  loggers: [{Ecto.LogEntry, :log, [:info]}]

# Analyze slow queries
import Ecto.Query

query = from u in User,
        where: u.active == true,
        preload: [:posts, :comments]

# Check query plan
Repo.explain(:all, query)
```

**Common Issues**: - N+1 queries - Missing indexes - Full table scans - Cartesian products

### 4. Telemetry-Based Profiling

```elixir
:telemetry.attach_many(
  "profiling-handler",
  [
    [:my_app, :operation, :start],
    [:my_app, :operation, :stop]
  ],
  &ProfilerHandler.handle_event/4,
  nil
)

defmodule ProfilerHandler do
  def handle_event(_event, measurements, _metadata, _config) do
    # Collect timing data
    duration = measurements.duration
    # Aggregate and analyze
  end
end
```

## Usage Examples

### Example 1: Storage Query Pipeline

```bash
/perf-profile "storage-query-pipeline"
```

**Baseline Metrics**: - Throughput: 1,200 queries/sec - P50 latency: 45ms - P95 latency: 180ms - P99
latency: 450ms - CPU usage: 75% - Memory: 2.1 GB

**Profiling Results**:

**Bottleneck #1** (Critical):

```
Function: PrismaticStorage.ETS.query/2
Impact: 60% of total execution time
Time: 270ms per call
Calls: 1,200/sec

Root Cause: Full table scan with :ets.match
```

**Flame Graph**:

```
PrismaticStorage.ETS.query/2 ████████████████████████ 60%
├── :ets.match ██████████████████ 40%
├── Enum.map ████ 10%
└── Filter logic ████ 10%
```

**Optimization**:

```elixir
# BEFORE: O(n) full table scan
def query(table, filter) do
  :ets.match(table, {:"$1", :"$2"})
  |> Enum.filter(fn {_k, v} -> matches_filter?(v, filter) end)
end

# AFTER: O(log n) with indexed lookup
def query(table, %{id: id}) when not is_nil(id) do
  case :ets.lookup(table, id) do
    [{^id, value}] -> [value]
    [] -> []
  end
end

# For range queries: Use ordered_set
:ets.new(:my_table, [:ordered_set, :named_table])
```

**Expected Improvement**: - Latency: 45ms → 5ms (9x faster) - Throughput: 1,200 → 10,000 queries/sec
(8x higher) - CPU usage: 75% → 20% (73% reduction)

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

**Expected Improvement**: - Latency: 112ms → 15ms (7.5x faster) - Throughput: +600 items/sec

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

**Improvement**: - Render time: 250ms → 15ms (16x faster) - DOM updates: 1000 nodes → 1 node (per
change)

---

### Example 3: OSINT Enrichment Batch

```bash
/perf-profile "osint-enrichment-batch"
```

**Baseline**: - 27,000 sources in 15 minutes - Throughput: 30 sources/sec - CPU: 40% (underutilized)

**Bottlenecks Identified**:

1. **Sequential HTTP requests** (60% of time) 2. **Single-stage processing** (limits parallelism) 3.
**No backpressure** (memory spikes)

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

**Improvement**: - Time: 15 minutes → 90 seconds (10x faster) - Throughput: 30 → 300 sources/sec -
CPU: 40% → 95% (better utilization)

---

## Performance Metrics

### Key Metrics Tracked

1. **Throughput**: Operations per second 2. **Latency**: - P50 (median) - P95 (95th percentile) -
P99 (99th percentile) - P99.9 (tail latency) 3. **Resource Utilization**: - CPU usage - Memory
consumption - I/O wait - Network bandwidth 4. **Concurrency**: - Active processes - Message queue
lengths - Scheduler utilization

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

### Latency Targets - **Interactive operations**: < 100ms - **API requests**: < 200ms - **Batch
operations**: < 5s per 1000 items - **Background jobs**: < 60s

### Throughput Targets - **API endpoints**: > 1000 req/sec - **Database queries**: > 5000
queries/sec - **Message processing**: > 10000 msg/sec

### Resource Targets - **CPU usage**: < 80% under normal load - **Memory**: < 70% of available RAM -
**Response time variability**: P99 < 3x P50

## Performance

- **Baseline Measurement**: 5-10s - **Agent Discovery**: <500ms - **CPU Profiling**: 10-30s
(depending on workload) - **Memory Profiling**: 5-15s - **Analysis**: 5-10s - **Total**: 25-65s

## Related Commands

- `/perf-profile` → `/refactor` (optimize bottlenecks) - `/perf-profile` → `/test` (add performance
tests) - `/code` → `/perf-profile` (implement then profile) - `/fix` → `/perf-profile` (fix then
validate performance)

## Configuration

```bash
/perf-profile "component" --duration=60s --workload=production --depth=deep
```

**Flags**: - `--duration=[10s|30s|60s|300s]` - Profiling duration -
`--workload=[light|normal|heavy|production]` - Load simulation - `--depth=[quick|standard|deep]` -
Profiling depth - `--output=[text|svg|html]` - Report format

## Tips for Best Results

1. **Representative Load**: Profile with production-like workload 2. **Duration**: Run profiling for
30-60 seconds minimum 3. **Isolate**: Profile components in isolation when possible 4. **Iterate**:
Profile → Optimize → Profile again 5. **Monitor**: Continuous profiling in production

**Good Examples**:

```bash
/perf-profile "storage-query-pipeline --workload=production"
/perf-profile "liveview-render-cycle --duration=60s"
/perf-profile "osint-enrichment-batch --depth=deep"
```

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/perf-profile.md - **Migrated**:
2025-11-13T20:34:40.049979Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

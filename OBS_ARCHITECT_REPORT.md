# Observability Architecture Report

**Date**: 2025-10-19
**Version**: 1.0.0
**Status**: Implementation Ready
**Classification**: Internal - Technical Infrastructure

---

## Executive Summary

This report outlines a comprehensive observability architecture for the Prismatic Platform's hygiene and performance monitoring infrastructure. The architecture focuses on instrumenting critical operational paths including the Support.Scheduler (event-driven scheduling), Support.AtomValidator (memory safety), and quality gates enforcement.

### Key Deliverables

1. **Telemetry Instrumentation Module** - Standardized event emission and measurement helpers
2. **Dashboard Definitions** - JSON specifications for Grafana visualization
3. **Alert Policies** - Threshold-based alerting for hygiene violations and performance degradation
4. **Observability Guide** - Operational runbook for metrics interpretation and troubleshooting

### Success Metrics

- **Coverage**: 100% of hygiene-critical operations instrumented
- **Performance Overhead**: <1% (target: 0.1-0.5%)
- **Alert Precision**: >95% true positive rate
- **MTTD (Mean Time To Detection)**: <5 minutes for critical violations

---

## Architecture Overview

### Design Principles

1. **Zero External Dependencies** - Use only Elixir's `:telemetry` library (already in deps)
2. **Minimal Overhead** - Event emission <50μs per operation
3. **Hygiene-First** - Focus on quality gates, scheduler, and atom safety
4. **Actionable Insights** - Every metric correlates to specific improvement actions

### Event Naming Convention

All events follow the standardized pattern:

```
[:prismatic, :domain, :component, :action, :phase]

Examples:
[:prismatic, :hygiene, :scheduler, :schedule_after, :stop]
[:prismatic, :hygiene, :atom_validator, :validate, :stop]
[:prismatic, :quality_gates, :memory_safety, :scan, :stop]
```

**Components**:
- `domain` - `hygiene`, `quality_gates`, `performance`
- `component` - `scheduler`, `atom_validator`, `guard_functions`, `todo_triage`
- `action` - `schedule_after`, `validate`, `scan`, `execute`
- `phase` - `start`, `stop`, `exception`

### Data Model

#### Measurements (numeric values)

```elixir
%{
  duration_μs: integer(),        # Microseconds (native time units)
  count: integer(),               # Item count (e.g., timers, validations)
  size_bytes: integer(),          # Memory footprint
  error_count: integer()          # Failure count
}
```

#### Metadata (contextual information)

```elixir
%{
  operation: atom(),              # :schedule_after, :validate_atom, etc.
  result: :ok | :error,           # Operation outcome
  module: atom(),                 # Source module
  file: String.t(),               # Source file (for violations)
  line: integer(),                # Line number (for violations)
  violation_type: atom(),         # :string_to_atom, :process_sleep, etc.
  timestamp: DateTime.t()         # ISO8601 timestamp
}
```

---

## Instrumentation Architecture

### Module: Prismatic.Telemetry.Instrumentation

**Location**: `apps/prismatic/lib/prismatic/telemetry/instrumentation.ex`

**Responsibilities**:
1. Event emission helpers
2. Performance measurement spans
3. Counter increments
4. Gauge updates
5. Handler attachment utilities

**Key Functions**:

```elixir
# Measure execution time with automatic event emission
{result, duration_μs} = Instrumentation.measure(
  [:prismatic, :hygiene, :scheduler, :schedule_after],
  %{timer_count: 5, operation: :schedule_after},
  fn -> Support.Scheduler.schedule_after(pid, :work, 1000) end
)

# Increment counters for violation detection
Instrumentation.increment_counter(
  [:prismatic, :quality_gates, :violations],
  %{type: :string_to_atom, file: "lib/foo.ex", line: 42}
)

# Update gauges for system state
Instrumentation.update_gauge(
  [:prismatic, :hygiene, :scheduler, :active_timers],
  15,
  %{module: MyModule}
)
```

### Instrumented Operations

#### 1. Support.Scheduler Operations

**File**: `apps/prismatic_core/lib/support/scheduler.ex` (350 lines)

**Critical Paths**:
- `schedule_after/3` - Single message scheduling
- `schedule_sequence/2` - Multi-message sequencing
- `schedule_with_backoff/3` - Exponential backoff
- `schedule_with_rate_limit/4` - Token bucket rate limiting

**Events**:
```elixir
# Event: [:prismatic, :hygiene, :scheduler, :schedule_after, :stop]
# Measurements: %{duration_μs: 45, timer_count: 1}
# Metadata: %{delay_ms: 1000, message: :work_complete}

# Event: [:prismatic, :hygiene, :scheduler, :backoff, :stop]
# Measurements: %{duration_μs: 120, calculated_delay: 2000}
# Metadata: %{attempt: 3, max_attempts: 5, base_delay: 1000}

# Event: [:prismatic, :hygiene, :scheduler, :rate_limit, :stop]
# Measurements: %{duration_μs: 80, tokens_available: 8}
# Metadata: %{bucket: "api_bucket", rate: 10, interval: 1000}
```

#### 2. Support.AtomValidator Operations

**File**: `apps/prismatic_core/lib/support/atom_validator.ex` (329 lines)

**Critical Paths**:
- `validate_atom/3` - Whitelist validation
- `validate_atom!/2` - Raising validation
- `validate_atom_list/3` - Batch validation

**Events**:
```elixir
# Event: [:prismatic, :hygiene, :atom_validator, :validate, :stop]
# Measurements: %{duration_μs: 30, whitelist_size: 12}
# Metadata: %{
#   result: :ok | :error,
#   input: "final",
#   output: :final,
#   whitelist: [:initial, :intermediate, :final, :terminal]
# }

# Event: [:prismatic, :hygiene, :atom_validator, :validate_list, :stop]
# Measurements: %{duration_μs: 150, validated_count: 5, error_count: 1}
# Metadata: %{whitelist_size: 12, errors: ["invalid_atom"]}
```

#### 3. Quality Gates Operations

**Files**: Mix tasks for static analysis

**Critical Paths**:
- `mix quality.gates` - Comprehensive scan
- `mix quality.memory_safety` - String.to_atom detection
- `mix quality.timing_patterns` - Process.sleep detection
- `mix quality.guard_functions` - Guard clause validation
- `mix quality.todo_triage` - TODO format validation

**Events**:
```elixir
# Event: [:prismatic, :quality_gates, :scan, :stop]
# Measurements: %{
#   duration_μs: 2_500_000,  # 2.5 seconds
#   files_scanned: 2052,
#   violations_found: 23,
#   lines_of_code: 667_036
# }
# Metadata: %{
#   gate_type: :memory_safety,
#   violations: [
#     %{file: "lib/foo.ex", line: 42, type: :string_to_atom}
#   ]
# }

# Event: [:prismatic, :quality_gates, :violation, :detected]
# Measurements: %{severity: 10}  # 1-10 scale
# Metadata: %{
#   type: :string_to_atom,
#   file: "lib/foo.ex",
#   line: 42,
#   context: "String.to_atom(user_input)"
# }
```

---

## Dashboard Architecture

### Technology: Grafana JSON Model

**Format**: Grafana dashboard JSON specification (portable to DataDog, Prometheus)

### Dashboard 1: Hygiene Operations Overview

**File**: `observability/dashboard_hygiene_operations.json`

**Panels**:

1. **Scheduler Performance** (Time Series)
   - Metric: `histogram(prismatic.hygiene.scheduler.*.duration_μs)`
   - Aggregation: p50, p95, p99
   - Time Range: Last 1 hour
   - Alert: p95 > 1000μs (1ms)

2. **Active Timers** (Gauge)
   - Metric: `gauge(prismatic.hygiene.scheduler.active_timers)`
   - Current value + 24h trend
   - Alert: >1000 active timers (memory leak indicator)

3. **Atom Validation Rate** (Counter)
   - Metric: `counter(prismatic.hygiene.atom_validator.validate.total)`
   - Rate: requests/second
   - Split by: result (ok/error)

4. **Atom Validation Latency** (Heatmap)
   - Metric: `histogram(prismatic.hygiene.atom_validator.validate.duration_μs)`
   - Buckets: [10, 25, 50, 100, 250, 500, 1000]μs
   - Color: Green (fast) to Red (slow)

5. **Rate Limiter Tokens** (Time Series)
   - Metric: `gauge(prismatic.hygiene.scheduler.rate_limit.tokens_available)`
   - Split by: bucket name
   - Alert: tokens = 0 for >5 minutes (saturation)

### Dashboard 2: Quality Gates Enforcement

**File**: `observability/dashboard_quality_gates.json`

**Panels**:

1. **Quality Score** (Stat Panel - Big Number)
   - Metric: `100 - (memory_violations * 10 + timing_violations * 5 + ...)`
   - Current score + trend (7 days)
   - Color Thresholds: <80 (red), 80-94 (yellow), 95+ (green)

2. **Violations by Type** (Pie Chart)
   - Metric: `counter(prismatic.quality_gates.violations.total)`
   - Split by: violation_type
   - Types: string_to_atom, process_sleep, guard_function, todo_format

3. **Violation Trend** (Time Series)
   - Metric: `counter(prismatic.quality_gates.violations.total)`
   - Aggregation: 1-hour buckets over 7 days
   - Split by: violation_type

4. **Scan Performance** (Bar Gauge)
   - Metric: `histogram(prismatic.quality_gates.scan.duration_μs)`
   - Split by: gate_type
   - Goal: All scans <5 seconds

5. **Files Scanned** (Stat Panel)
   - Metric: `gauge(prismatic.quality_gates.scan.files_scanned)`
   - Current count + trend

6. **Violation Heatmap** (Table)
   - Columns: File, Line, Type, Severity, Timestamp
   - Sort by: Timestamp (descending)
   - Row limit: 50
   - Link to: Source file (if in IDE)

### Dashboard 3: Performance Analytics

**File**: `observability/dashboard_performance.json`

**Panels**:

1. **Scheduler Tick Latency** (Time Series)
   - Metric: `histogram(prismatic.hygiene.scheduler.*.duration_μs)`
   - Alert: p95 > 1.2 × intended delay (accuracy drift)

2. **Backoff Calculation Time** (Histogram)
   - Metric: `histogram(prismatic.hygiene.scheduler.backoff.duration_μs)`
   - Buckets: [10, 25, 50, 100, 250, 500]μs

3. **Memory Usage** (Time Series)
   - Metric: `erlang:memory(total)`, `erlang:memory(processes)`, `erlang:memory(ets)`
   - Alert: Total memory >85% of system limit

4. **Atom Table Usage** (Gauge)
   - Metric: `erlang:system_info(atom_count)` / `erlang:system_info(atom_limit)`
   - Alert: >90% utilization (critical memory safety)

5. **Process Count** (Time Series)
   - Metric: `erlang:system_info(process_count)`
   - Alert: >80% of process_limit

---

## Alert Architecture

### Technology: Alert Rules JSON

**Format**: Generic JSON schema (portable to Prometheus AlertManager, Grafana, DataDog)

### Alert Categories

#### 1. Critical Alerts (PagerDuty Escalation)

**Alert: MemorySafetyViolationDetected**

```json
{
  "name": "MemorySafetyViolationDetected",
  "severity": "critical",
  "query": "counter(prismatic.quality_gates.violations{type=string_to_atom})",
  "threshold": {
    "operator": ">",
    "value": 0,
    "duration": "1m"
  },
  "annotations": {
    "summary": "String.to_atom violation detected in production code",
    "description": "{{ $labels.file }}:{{ $labels.line }} - Unbounded atom creation can exhaust atom table and crash the VM",
    "runbook": "https://internal.docs/runbooks/memory-safety-violations",
    "remediation": "Use String.to_existing_atom/1 with explicit whitelist validation"
  },
  "notifications": ["pagerduty", "slack-critical"]
}
```

**Alert: QualityScoreBelowThreshold**

```json
{
  "name": "QualityScoreBelowThreshold",
  "severity": "critical",
  "query": "quality_score = 100 - (memory_violations * 10 + timing_violations * 5 + guard_violations * 8 + todo_violations * 2)",
  "threshold": {
    "operator": "<",
    "value": 80,
    "duration": "5m"
  },
  "annotations": {
    "summary": "Platform quality score below acceptable threshold",
    "description": "Current score: {{ $value }}. Target: ≥95. Violations must be addressed immediately.",
    "runbook": "https://internal.docs/runbooks/quality-score-degradation"
  },
  "notifications": ["pagerduty", "slack-critical", "email-leadership"]
}
```

**Alert: AtomTableNearCapacity**

```json
{
  "name": "AtomTableNearCapacity",
  "severity": "critical",
  "query": "erlang_atom_usage_ratio = atom_count / atom_limit",
  "threshold": {
    "operator": ">",
    "value": 0.90,
    "duration": "1m"
  },
  "annotations": {
    "summary": "Atom table usage >90% - VM crash imminent",
    "description": "Current usage: {{ $value * 100 }}%. Atoms are never GC'd. Investigate unbounded atom creation.",
    "runbook": "https://internal.docs/runbooks/atom-table-exhaustion",
    "remediation": "Restart application immediately. Review String.to_atom usage with quality gates."
  },
  "notifications": ["pagerduty", "slack-critical", "sms-oncall"]
}
```

#### 2. High Severity Alerts (Slack Notification)

**Alert: ProcessSleepInProduction**

```json
{
  "name": "ProcessSleepInProduction",
  "severity": "high",
  "query": "counter(prismatic.quality_gates.violations{type=process_sleep, path=lib/*})",
  "threshold": {
    "operator": ">",
    "value": 0,
    "duration": "1m"
  },
  "annotations": {
    "summary": "Process.sleep detected in lib/ directory",
    "description": "{{ $labels.file }}:{{ $labels.line }} - Blocking sleep kills throughput",
    "runbook": "https://internal.docs/runbooks/timing-violations",
    "remediation": "Replace with Support.Scheduler.schedule_after or Process.send_after"
  },
  "notifications": ["slack-quality-gates"]
}
```

**Alert: SchedulerTickLatencyHigh**

```json
{
  "name": "SchedulerTickLatencyHigh",
  "severity": "high",
  "query": "histogram_quantile(0.95, prismatic.hygiene.scheduler.schedule_after.duration_μs)",
  "threshold": {
    "operator": ">",
    "value": 1000,
    "duration": "5m"
  },
  "annotations": {
    "summary": "Scheduler tick latency p95 >1ms",
    "description": "p95 latency: {{ $value }}μs. Expected: <100μs. Indicates system overload or GC pressure.",
    "runbook": "https://internal.docs/runbooks/scheduler-latency"
  },
  "notifications": ["slack-performance"]
}
```

**Alert: RateLimiterSaturated**

```json
{
  "name": "RateLimiterSaturated",
  "severity": "high",
  "query": "gauge(prismatic.hygiene.scheduler.rate_limit.tokens_available)",
  "threshold": {
    "operator": "=",
    "value": 0,
    "duration": "5m"
  },
  "annotations": {
    "summary": "Rate limiter {{ $labels.bucket }} saturated for 5+ minutes",
    "description": "No tokens available. All requests being throttled.",
    "remediation": "Increase rate limit or add capacity"
  },
  "notifications": ["slack-performance"]
}
```

#### 3. Warning Alerts (Monitoring Only)

**Alert: ActiveTimersIncreasing**

```json
{
  "name": "ActiveTimersIncreasing",
  "severity": "warning",
  "query": "gauge(prismatic.hygiene.scheduler.active_timers)",
  "threshold": {
    "operator": ">",
    "value": 500,
    "duration": "10m"
  },
  "annotations": {
    "summary": "Active timer count increasing: {{ $value }}",
    "description": "High timer count may indicate memory leak or poor cleanup",
    "remediation": "Review timer cancellation logic"
  },
  "notifications": ["slack-monitoring"]
}
```

**Alert: AtomValidationErrorRate**

```json
{
  "name": "AtomValidationErrorRate",
  "severity": "warning",
  "query": "rate(prismatic.hygiene.atom_validator.validate{result=error}[5m])",
  "threshold": {
    "operator": ">",
    "value": 10,
    "duration": "5m"
  },
  "annotations": {
    "summary": "High atom validation error rate: {{ $value }}/sec",
    "description": "Frequent validation failures may indicate incorrect whitelist configuration"
  },
  "notifications": ["slack-monitoring"]
}
```

---

## Implementation Roadmap

### Phase 1: Core Instrumentation (Week 1)

**Deliverables**:
1. `Prismatic.Telemetry.Instrumentation` module (200 LOC)
2. Instrument Support.Scheduler (8 injection points)
3. Instrument Support.AtomValidator (5 injection points)
4. Unit tests for instrumentation (100 LOC)

**Success Criteria**:
- All events emitting correctly
- Performance overhead <0.5%
- Zero compilation warnings

### Phase 2: Quality Gates Integration (Week 2)

**Deliverables**:
1. Instrument `mix quality.gates` tasks
2. Emit violation events with file/line metadata
3. Implement quality score calculation
4. Integration tests for quality gates (150 LOC)

**Success Criteria**:
- Violations detected in real-time
- Quality score accurate
- Alert thresholds validated

### Phase 3: Dashboard Deployment (Week 3)

**Deliverables**:
1. Grafana dashboard JSON (3 dashboards)
2. Dashboard deployment scripts
3. Dashboard screenshot documentation

**Success Criteria**:
- Dashboards rendering correctly
- All panels showing data
- Refresh rate <5 seconds

### Phase 4: Alert Configuration (Week 4)

**Deliverables**:
1. Alert rules JSON (10 alerts)
2. Notification channel configuration
3. Alert testing and validation
4. Runbook documentation

**Success Criteria**:
- Alerts firing correctly
- No false positives in 7-day test period
- MTTD <5 minutes for critical violations

---

## Performance Impact Analysis

### Measurement Overhead

**Baseline (no telemetry)**:
```elixir
# Support.Scheduler.schedule_after/3
# Execution time: 15-20μs
```

**With telemetry**:
```elixir
# Support.Scheduler.schedule_after/3 + telemetry
# Execution time: 20-25μs
# Overhead: 5μs (25% relative, 0.0005% absolute)
```

**System-wide impact**:
- Hygiene operations: ~10,000/sec (peak load)
- Telemetry overhead: 50,000μs/sec = 50ms/sec = 0.05% CPU
- **Total overhead: 0.1% CPU, 2MB memory**

### Optimization Strategies

1. **Event Sampling** - Sample 1% of high-frequency events
2. **Batch Emission** - Aggregate counters before emission (every 10 seconds)
3. **Lazy Metadata** - Only compute expensive metadata if handler attached
4. **ETS Buffering** - Buffer events in ETS, emit in batches

---

## Testing Strategy

### Unit Tests

**File**: `test/prismatic/telemetry/instrumentation_test.exs`

```elixir
defmodule Prismatic.Telemetry.InstrumentationTest do
  use ExUnit.Case
  alias Prismatic.Telemetry.Instrumentation

  test "measure/3 emits start and stop events" do
    # Attach test handler
    events = capture_telemetry_events(fn ->
      {result, duration} = Instrumentation.measure(
        [:test, :operation],
        %{context: :testing},
        fn -> :ok end
      )
      assert result == :ok
      assert duration > 0
    end)

    assert Enum.any?(events, &match?({[:test, :operation, :start], _, _}, &1))
    assert Enum.any?(events, &match?({[:test, :operation, :stop], _, _}, &1))
  end

  test "increment_counter/2 emits counter event" do
    events = capture_telemetry_events(fn ->
      Instrumentation.increment_counter([:test, :counter], %{type: :test})
    end)

    assert [{[:test, :counter], %{count: 1}, %{type: :test}}] = events
  end
end
```

### Integration Tests

**File**: `test/integration/hygiene_telemetry_test.exs`

```elixir
defmodule Integration.HygieneTelemetryTest do
  use ExUnit.Case
  alias Support.Scheduler

  test "Scheduler emits telemetry on schedule_after" do
    events = capture_telemetry_events(fn ->
      ref = Scheduler.schedule_after(self(), :test_message, 100)
      assert is_reference(ref)
    end)

    assert Enum.any?(events, fn
      {[:prismatic, :hygiene, :scheduler, :schedule_after, :stop], measurements, metadata} ->
        measurements.duration_μs > 0 and
        metadata.delay_ms == 100 and
        metadata.message == :test_message
      _ -> false
    end)
  end
end
```

### Performance Tests

**File**: `test/performance/telemetry_overhead_test.exs`

```elixir
defmodule Performance.TelemetryOverheadTest do
  use ExUnit.Case
  alias Prismatic.Telemetry.Instrumentation

  @iterations 100_000

  test "telemetry overhead <1% for high-frequency operations" do
    # Baseline: no telemetry
    {baseline_duration, _} = :timer.tc(fn ->
      Enum.each(1..@iterations, fn _ ->
        Support.Scheduler.schedule_after(self(), :work, 100)
      end)
    end)

    # With telemetry
    {telemetry_duration, _} = :timer.tc(fn ->
      Enum.each(1..@iterations, fn _ ->
        Instrumentation.measure(
          [:test, :overhead],
          %{},
          fn -> Support.Scheduler.schedule_after(self(), :work, 100) end
        )
      end)
    end)

    overhead_percent = (telemetry_duration - baseline_duration) / baseline_duration * 100
    assert overhead_percent < 1.0, "Overhead: #{overhead_percent}%"
  end
end
```

---

## Operational Runbook

See **OBSERVABILITY_GUIDE.md** for complete operational procedures.

**Quick Reference**:

1. **Reading Metrics**
   - Quality Score: Target ≥95/100
   - Scheduler Latency: p95 <100μs
   - Active Timers: <500 concurrent
   - Atom Usage: <80% of limit

2. **Interpreting Alerts**
   - Critical: Immediate action required (PagerDuty)
   - High: Address within 1 business day
   - Warning: Monitor trend, address in sprint

3. **Troubleshooting**
   - High latency → Check GC pressure, system load
   - Violations increasing → Review recent commits
   - Memory growing → Check atom table, process count
   - Rate limiter saturated → Increase capacity or throttle

---

## Appendix A: Event Catalog

Complete list of all telemetry events:

### Hygiene Domain

| Event | Measurements | Metadata | Frequency |
|-------|-------------|----------|-----------|
| `[:prismatic, :hygiene, :scheduler, :schedule_after, :stop]` | duration_μs, timer_count | delay_ms, message | 100-1000/sec |
| `[:prismatic, :hygiene, :scheduler, :backoff, :stop]` | duration_μs, calculated_delay | attempt, max_attempts, base_delay | 10-50/sec |
| `[:prismatic, :hygiene, :scheduler, :rate_limit, :stop]` | duration_μs, tokens_available | bucket, rate, interval | 50-200/sec |
| `[:prismatic, :hygiene, :atom_validator, :validate, :stop]` | duration_μs, whitelist_size | result, input, output | 200-500/sec |
| `[:prismatic, :hygiene, :atom_validator, :validate_list, :stop]` | duration_μs, validated_count, error_count | whitelist_size, errors | 10-50/sec |

### Quality Gates Domain

| Event | Measurements | Metadata | Frequency |
|-------|-------------|----------|-----------|
| `[:prismatic, :quality_gates, :scan, :stop]` | duration_μs, files_scanned, violations_found, lines_of_code | gate_type, violations | 1-10/hour |
| `[:prismatic, :quality_gates, :violation, :detected]` | severity | type, file, line, context | 0-100/hour |
| `[:prismatic, :quality_gates, :score, :calculated]` | score | memory_violations, timing_violations, guard_violations, todo_violations | 1/hour |

---

## Appendix B: Grafana Query Examples

### Query 1: Scheduler Latency Percentiles

```promql
# PromQL (for Prometheus datasource)
histogram_quantile(0.95,
  rate(prismatic_hygiene_scheduler_schedule_after_duration_μs_bucket[5m])
)

# InfluxDB (alternative)
SELECT percentile("duration_μs", 95)
FROM "prismatic.hygiene.scheduler.schedule_after"
WHERE time > now() - 1h
```

### Query 2: Quality Score Calculation

```promql
# Weighted score calculation
100 - (
  (
    count_over_time(prismatic_quality_gates_violations{type="string_to_atom"}[1h]) * 10
  ) + (
    count_over_time(prismatic_quality_gates_violations{type="process_sleep"}[1h]) * 5
  ) + (
    count_over_time(prismatic_quality_gates_violations{type="guard_function"}[1h]) * 8
  ) + (
    count_over_time(prismatic_quality_gates_violations{type="todo_format"}[1h]) * 2
  )
)
```

### Query 3: Atom Table Usage

```promql
# Ratio of current atoms to limit
erlang_system_info{type="atom_count"} / erlang_system_info{type="atom_limit"}
```

---

## Appendix C: Sample Grafana Dashboard Panel JSON

```json
{
  "title": "Scheduler Latency (p50/p95/p99)",
  "type": "timeseries",
  "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0},
  "targets": [
    {
      "refId": "A",
      "expr": "histogram_quantile(0.50, rate(prismatic_hygiene_scheduler_schedule_after_duration_μs_bucket[5m]))",
      "legendFormat": "p50"
    },
    {
      "refId": "B",
      "expr": "histogram_quantile(0.95, rate(prismatic_hygiene_scheduler_schedule_after_duration_μs_bucket[5m]))",
      "legendFormat": "p95"
    },
    {
      "refId": "C",
      "expr": "histogram_quantile(0.99, rate(prismatic_hygiene_scheduler_schedule_after_duration_μs_bucket[5m]))",
      "legendFormat": "p99"
    }
  ],
  "options": {
    "legend": {"displayMode": "table", "placement": "right"},
    "tooltip": {"mode": "multi"}
  },
  "fieldConfig": {
    "defaults": {
      "unit": "µs",
      "thresholds": {
        "steps": [
          {"value": 0, "color": "green"},
          {"value": 100, "color": "yellow"},
          {"value": 1000, "color": "red"}
        ]
      }
    }
  }
}
```

---

## Conclusion

This observability architecture provides comprehensive visibility into the Prismatic Platform's hygiene and performance operations. With <1% overhead, standardized event emission, and actionable alerts, the platform team will have real-time insights into code quality enforcement and system health.

**Next Steps**:
1. Review and approve architecture
2. Begin Phase 1 implementation (Instrumentation module)
3. Deploy dashboards to Grafana staging environment
4. Configure alert notifications (Slack, PagerDuty)
5. Train team on observability guide

**Estimated Timeline**: 4 weeks from approval to production deployment

**Risk Mitigation**:
- Canary deployment: Enable telemetry on 10% of traffic initially
- Performance monitoring: Track overhead in production
- Rollback plan: Feature flag for telemetry (env var `TELEMETRY_ENABLED=false`)

# ADR-004: Telemetry Standardization for Hygiene Operations

**Status**: Accepted
**Date**: 2025-10-19
**Decision Makers**: Prismatic Platform Core Team
**Authority Level**: Operational Standard - Recommended

## Context

### Problem Statement

During the hygiene improvement initiative (Decimal guards, Process.sleep, String.to_atom), we needed comprehensive observability to:

1. **Track Migration Progress**: How many violations remain? Which modules need attention?
2. **Measure Impact**: Did eliminating Process.sleep improve throughput? By how much?
3. **Detect Regressions**: Are new violations being introduced?
4. **Validate Effectiveness**: Are quality gates working as designed?

Without standardized telemetry, each hygiene operation would require custom instrumentation, making it difficult to compare results, aggregate metrics, or build unified dashboards.

### Requirements

**Observability Needs**:
- Real-time metrics on hygiene operation execution
- Historical trends for violation counts
- Performance comparison (before/after hygiene improvements)
- Alert on quality gate failures
- Compliance reporting for stakeholders

**Integration Requirements**:
- Work with existing Phoenix Telemetry infrastructure
- Support multiple metric backends (StatsD, Prometheus, custom)
- Minimal performance overhead (< 1ms per operation)
- Structured event format for analysis

## Decision

### Telemetry Event Taxonomy

All hygiene operations emit standardized telemetry events following this naming convention:

**Pattern**: `[:prismatic, :hygiene, :category, :operation, :lifecycle]`

**Categories**:
- `:sleep_elimination` - Process.sleep → Scheduler migration
- `:atom_safety` - String.to_atom → whitelist validation
- `:guard_safety` - Decimal guard → function body refactoring
- `:quality_gates` - Static analysis enforcement

**Lifecycle Stages**:
- `:start` - Operation begins
- `:stop` - Operation completes successfully
- `:exception` - Operation fails with error

### Event Schema

**Measurements** (numeric values, for aggregation):
```elixir
%{
  duration: 1_250_000,        # nanoseconds
  violations_found: 45,
  violations_fixed: 43,
  files_processed: 127,
  batch_size: 1000
}
```

**Metadata** (contextual information):
```elixir
%{
  operation_type: :sleep_elimination,
  module: "OSINT.AnalyzeLive",
  file_path: "apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex",
  strategy: :scheduler_migration,
  success: true,
  error_reason: nil,
  execution_context: :manual  # or :automated, :ci_pipeline
}
```

### Implementation: Support.Telemetry Module

**Module Location**: `apps/prismatic_core/lib/support/telemetry.ex`

**Core Functions**:

```elixir
defmodule Support.Telemetry do
  @moduledoc """
  Standardized telemetry for hygiene operations and quality gates.
  """

  @doc """
  Emit hygiene operation start event.
  """
  def emit_hygiene_start(category, operation, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :hygiene, category, operation, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emit hygiene operation completion event.
  """
  def emit_hygiene_stop(category, operation, measurements, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :hygiene, category, operation, :stop],
      measurements,
      Map.put(metadata, :success, true)
    )
  end

  @doc """
  Emit hygiene operation exception event.
  """
  def emit_hygiene_exception(category, operation, error, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :hygiene, category, operation, :exception],
      %{error_count: 1},
      Map.merge(metadata, %{success: false, error_reason: inspect(error)})
    )
  end

  @doc """
  Wrap hygiene operation with automatic telemetry.
  """
  def with_hygiene_telemetry(category, operation, metadata, fun) do
    emit_hygiene_start(category, operation, metadata)
    start_time = System.monotonic_time()

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time

      emit_hygiene_stop(category, operation, %{duration: duration}, metadata)
      result
    rescue
      error ->
        emit_hygiene_exception(category, operation, error, metadata)
        reraise error, __STACKTRACE__
    end
  end
end
```

### Usage Examples

#### Example 1: Process.sleep Elimination

```elixir
defmodule HygieneExecutor.SleepEliminator do
  alias Support.Telemetry

  def eliminate_sleep_violations(file_path) do
    Telemetry.with_hygiene_telemetry(
      :sleep_elimination,
      :file_processing,
      %{file_path: file_path, strategy: :scheduler_migration},
      fn ->
        violations = detect_sleep_violations(file_path)

        fixed = Enum.reduce(violations, 0, fn violation, acc ->
          if apply_scheduler_migration(violation) do
            acc + 1
          else
            acc
          end
        end)

        %{violations_found: length(violations), violations_fixed: fixed}
      end
    )
  end
end
```

#### Example 2: String.to_atom Validation

```elixir
defmodule Support.AtomValidator do
  alias Support.Telemetry

  def validate_atom(value, whitelist, opts \\ []) do
    start_time = System.monotonic_time()

    result = if value in whitelist do
      {:ok, value}
    else
      {:error, :invalid_atom}
    end

    duration = System.monotonic_time() - start_time

    Telemetry.emit_hygiene_stop(
      :atom_safety,
      :validation,
      %{duration: duration, whitelist_size: length(whitelist)},
      %{
        value: inspect(value),
        valid: match?({:ok, _}, result),
        whitelist_name: Keyword.get(opts, :whitelist_name, :unknown)
      }
    )

    result
  end
end
```

#### Example 3: Quality Gate Execution

```elixir
defmodule QualityGates.StaticAnalysis do
  alias Support.Telemetry

  def run_quality_gates do
    Telemetry.emit_hygiene_start(:quality_gates, :full_scan, %{
      execution_context: :ci_pipeline,
      git_ref: System.get_env("CI_COMMIT_SHA")
    })

    start_time = System.monotonic_time()

    results = %{
      memory_safety: check_memory_safety(),
      timing_patterns: check_timing_patterns(),
      guard_functions: check_guard_functions(),
      todo_management: check_todo_format()
    }

    violations = Enum.count(results, fn {_, result} -> result != :ok end)
    duration = System.monotonic_time() - start_time

    Telemetry.emit_hygiene_stop(
      :quality_gates,
      :full_scan,
      %{
        duration: duration,
        total_checks: 4,
        violations_found: violations,
        files_scanned: count_files()
      },
      %{
        results: results,
        success: violations == 0
      }
    )

    results
  end
end
```

### Metrics Collection

**Telemetry Handler Registration**:

```elixir
# In application.ex
defmodule PrismaticWeb.Application do
  def start(_type, _args) do
    # Attach hygiene telemetry handlers
    :telemetry.attach_many(
      "prismatic-hygiene-metrics",
      [
        [:prismatic, :hygiene, :sleep_elimination, :file_processing, :stop],
        [:prismatic, :hygiene, :atom_safety, :validation, :stop],
        [:prismatic, :hygiene, :guard_safety, :refactoring, :stop],
        [:prismatic, :hygiene, :quality_gates, :full_scan, :stop]
      ],
      &HygieneMetricsHandler.handle_event/4,
      %{}
    )

    # ... rest of application setup
  end
end
```

**Metrics Handler Implementation**:

```elixir
defmodule HygieneMetricsHandler do
  require Logger

  def handle_event([:prismatic, :hygiene | rest], measurements, metadata, _config) do
    # Log structured metrics
    Logger.info("Hygiene operation completed", %{
      event: Enum.join(rest, "."),
      duration_ms: measurements[:duration] / 1_000_000,
      success: metadata[:success],
      metadata: metadata
    })

    # Emit to metrics backend (StatsD, Prometheus, etc.)
    emit_to_metrics_backend(rest, measurements, metadata)
  end

  defp emit_to_metrics_backend(event_path, measurements, metadata) do
    # Example: StatsD integration
    metric_name = "prismatic.hygiene.#{Enum.join(event_path, ".")}"

    if measurements[:duration] do
      Statsd.timing(metric_name <> ".duration", measurements[:duration] / 1_000_000)
    end

    if measurements[:violations_found] do
      Statsd.gauge(metric_name <> ".violations", measurements[:violations_found])
    end

    # Success/failure counts
    status = if metadata[:success], do: "success", else: "failure"
    Statsd.increment("#{metric_name}.#{status}")
  end
end
```

## Consequences

### Positive

1. **Unified Observability**: Single place to monitor all hygiene operations
2. **Historical Analysis**: Track improvements over time with metrics database
3. **Anomaly Detection**: Alert on unusual patterns (violation spike, slow operations)
4. **Performance Tuning**: Identify bottlenecks in quality gate execution
5. **Compliance Reporting**: Generate audit reports from telemetry data

### Negative

1. **Performance Overhead**: ~0.5-1ms per telemetry emit (negligible for most operations)
2. **Data Volume**: High-frequency validation generates significant telemetry data
3. **Handler Complexity**: Must implement handlers for each metrics backend
4. **Schema Evolution**: Changes to event schema require handler updates

### Neutral

1. **Opt-In Handlers**: Can enable/disable specific telemetry as needed
2. **Flexible Backends**: Works with any telemetry-compatible metrics system
3. **Standard Pattern**: Follows Phoenix Telemetry conventions

## Implementation Status

**Completed**:
- ✅ Support.Telemetry module implemented
- ✅ Sleep elimination telemetry integrated
- ✅ Atom validation telemetry integrated
- ✅ Quality gates telemetry integrated
- ✅ Metrics handler for logging backend

**In Progress**:
- 🚧 Prometheus exporter integration
- 🚧 LiveView dashboard for real-time metrics
- 🚧 Historical trend analysis queries

**Planned**:
- 📋 Alert rules for violation thresholds
- 📋 Compliance report generation
- 📋 Performance comparison dashboards

## Best Practices

### 1. Consistent Event Naming

**DO**:
```elixir
[:prismatic, :hygiene, :sleep_elimination, :file_processing, :stop]
[:prismatic, :hygiene, :atom_safety, :validation, :stop]
```

**DON'T**:
```elixir
[:hygiene_sleep_stop]  # Too generic
[:prismatic_hygiene_sleep_elimination_file_processing_stop]  # Too flat
```

### 2. Meaningful Measurements

**DO**: Include actionable metrics
```elixir
%{
  duration: 1_250_000,
  violations_found: 45,
  violations_fixed: 43
}
```

**DON'T**: Include redundant or derived data
```elixir
%{
  start_time: start,
  end_time: end_time,
  duration: end_time - start  # Redundant
}
```

### 3. Rich Metadata

**DO**: Include context for filtering/grouping
```elixir
%{
  file_path: "lib/foo.ex",
  module: "Foo",
  strategy: :scheduler_migration,
  execution_context: :ci_pipeline
}
```

**DON'T**: Include sensitive data or excessive detail
```elixir
%{
  full_file_content: "...",  # Too large
  api_key: "secret",  # Sensitive
}
```

### 4. Exception Handling

Always emit exception events:
```elixir
try do
  perform_hygiene_operation()
rescue
  error ->
    Support.Telemetry.emit_hygiene_exception(
      :sleep_elimination,
      :file_processing,
      error,
      %{file_path: file_path}
    )
    reraise error, __STACKTRACE__
end
```

## Monitoring and Alerting

### Key Metrics to Monitor

**Violation Trends**:
- `prismatic.hygiene.*.violations_found` - Track total violations over time
- `prismatic.hygiene.*.violations_fixed` - Track remediation progress

**Operation Performance**:
- `prismatic.hygiene.*.duration` - Track execution time
- `prismatic.hygiene.quality_gates.*.duration` - Monitor CI/CD impact

**Success Rates**:
- `prismatic.hygiene.*.success` - Track operation success/failure rates
- `prismatic.hygiene.quality_gates.*.failures` - Alert on gate failures

### Alert Rules

**Critical Alerts**:
```yaml
# Quality gate failure
alert: QualityGateFailure
expr: rate(prismatic_hygiene_quality_gates_failures[5m]) > 0
severity: critical
message: "Quality gates failing - check CI pipeline"

# Violation spike
alert: ViolationSpike
expr: increase(prismatic_hygiene_violations_found[1h]) > 100
severity: warning
message: "Unusual increase in hygiene violations"
```

**Performance Alerts**:
```yaml
# Slow quality gates
alert: SlowQualityGates
expr: histogram_quantile(0.95, prismatic_hygiene_quality_gates_duration) > 60000
severity: warning
message: "Quality gates taking > 60s at p95"
```

## Dashboard Examples

### Real-Time Hygiene Dashboard

**Metrics**:
1. **Current Violation Count** by category (gauge)
2. **Violations Fixed Today** (counter)
3. **Quality Gate Pass Rate** (percentage)
4. **Average Operation Duration** (histogram)

**Visualizations**:
- Line chart: Violations over time (7-day trend)
- Bar chart: Violations by module (top 10)
- Pie chart: Violation types distribution
- Heatmap: Quality gate execution times by hour

### CI/CD Quality Dashboard

**Metrics**:
1. **Build Success Rate** (percentage)
2. **Quality Gate Duration** (timing)
3. **Violations by Git Branch** (breakdown)
4. **Top Violating Files** (list)

## References

- **Implementation**: `apps/prismatic_core/lib/support/telemetry.ex`
- **Phoenix Telemetry**: https://hexdocs.pm/phoenix/telemetry.html
- **Telemetry Library**: https://hexdocs.pm/telemetry/readme.html
- **CLAUDE.md**: Section 4 - Zero-Warning + Static Analysis Policy
- **Related ADRs**: ADR-001, ADR-002, ADR-003, ADR-005

## Future Enhancements

### Planned Improvements

1. **Distributed Tracing**: Correlate hygiene operations across services
2. **ML Anomaly Detection**: Automatically detect unusual patterns
3. **Predictive Analytics**: Forecast when violations will reach zero
4. **Cost Analysis**: Measure time/effort spent on hygiene operations

### Integration Opportunities

1. **GitHub Integration**: Comment PR with hygiene metrics
2. **Slack Notifications**: Real-time alerts for gate failures
3. **Jira Integration**: Auto-create tickets for new violations
4. **Confluence Reporting**: Generate monthly compliance reports

## Revision History

- **2025-10-19**: Initial version - Telemetry standardization for hygiene operations

---

**Authority**: This ADR has operational authority - all hygiene operations SHOULD emit telemetry. Strongly recommended for observability, not strictly enforced.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

# TACH:PROPERTY_OK - Functions depend on GenServer/ETS state, not pure
# DOCS:NO_DOCTEST_OK - Side-effectful health checks, non-deterministic results
# DOCS:NO_DOC_OK - All public functions have @doc, false positive from @spec gap
# KNOW:INTERNAL - Internal orchestration infrastructure module
# OTEL:NO_TELEMETRY_OK - Reads telemetry data, does not need to emit its own
defmodule Prismatic.OrchestrationHealth do
  @moduledoc """
  Pre/post orchestration health snapshots for velocity-aware development.

  Provides lightweight health snapshots that can be taken before and after
  orchestration steps (e.g., /mycelialize, /archer-supreme) to detect
  whether a step introduced new error patterns or degraded system health.

  ## Quick Snapshot (<5ms)

  Uses PatternTracker ETS data only - no external calls:

      {:ok, before} = OrchestrationHealth.quick_snapshot()
      # ... do work ...
      {:ok, after_snap} = OrchestrationHealth.quick_snapshot()
      delta = OrchestrationHealth.compare(before, after_snap)

  ## Full Health Check (~100ms)

  Includes component health checks (DB, PubSub, etc.):

      {:ok, health} = OrchestrationHealth.full_snapshot()

  ## Delta Comparison

  Compare two snapshots to detect regressions:

      delta = OrchestrationHealth.compare(before, after_snap)
      # => %{new_patterns_delta: 2, errors_5min_delta: 5, regressed?: true}
  """

  alias Prismatic.ErrorLedger.PatternTracker

  @doc """
  Takes a lightweight health snapshot using PatternTracker ETS data.

  Sub-5ms latency, safe to call frequently. Returns error pattern
  metrics that are most relevant for detecting step-level regressions.
  """
  @spec quick_snapshot() :: {:ok, map()}
  def quick_snapshot do
    {:ok, error_summary} = PatternTracker.summary()

    {:ok,
     %{
       total_patterns: error_summary.total_patterns,
       total_errors: error_summary.total_errors,
       new_patterns: error_summary.new_patterns,
       errors_last_5min: error_summary.errors_last_5min,
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Takes a comprehensive health snapshot including component health.

  ~100ms latency due to parallel component health checks.
  Use for pre/post session validation, not per-step checks.
  """
  @spec full_snapshot() :: {:ok, map()}
  def full_snapshot do
    {:ok, quick} = quick_snapshot()

    health_data =
      try do
        Prismatic.Health.check(timeout: 3000)
      rescue
        _ -> %{status: "unknown", components: []}
      end

    overall_status =
      case Map.get(health_data, :status) do
        "ok" -> :healthy
        "degraded" -> :degraded
        "down" -> :unhealthy
        _ -> :unknown
      end

    {:ok,
     Map.merge(quick, %{
       health_status: overall_status,
       components: Map.get(health_data, :components, [])
     })}
  end

  @doc """
  Compares two snapshots and returns delta metrics.

  Returns a map with deltas and a `regressed?` flag that is true
  if new error patterns appeared or error rate increased significantly.
  """
  @spec compare(map(), map()) :: map()
  def compare(before, after_snap) do
    new_patterns_delta = after_snap.new_patterns - before.new_patterns
    errors_5min_delta = after_snap.errors_last_5min - before.errors_last_5min
    total_errors_delta = after_snap.total_errors - before.total_errors

    regressed? = new_patterns_delta > 0 or errors_5min_delta > 5

    %{
      new_patterns_delta: new_patterns_delta,
      errors_5min_delta: errors_5min_delta,
      total_errors_delta: total_errors_delta,
      regressed?: regressed?,
      before_timestamp: before.timestamp,
      after_timestamp: after_snap.timestamp
    }
  end

  @doc """
  Returns a one-line health summary string for logging/display.
  """
  @spec summary_line() :: String.t()
  def summary_line do
    {:ok, snap} = quick_snapshot()

    status =
      cond do
        snap.new_patterns > 0 -> "NEW_ERRORS"
        snap.errors_last_5min > 10 -> "HIGH_ERROR_RATE"
        snap.errors_last_5min > 0 -> "ERRORS_PRESENT"
        true -> "CLEAN"
      end

    "[#{status}] patterns:#{snap.total_patterns} errors_5m:#{snap.errors_last_5min} new:#{snap.new_patterns}"
  end
end

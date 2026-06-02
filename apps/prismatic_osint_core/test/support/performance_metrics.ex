defmodule PrismaticOsintCore.Testing.PerformanceMetrics do
  @moduledoc """
  Performance metrics data structure for OSINT tool execution tracking.

  This module defines the core data structure used to capture and analyze
  performance metrics for individual OSINT tool executions.

  ## Fields

  - `tool_slug` - Unique identifier for the OSINT tool
  - `start_time` - Execution start time (microseconds since epoch)
  - `end_time` - Execution end time (microseconds since epoch)
  - `latency_us` - Total execution latency in microseconds
  - `latency_ms` - Total execution latency in milliseconds
  - `status` - Execution status (:success, :error, :timeout)
  - `error` - Error message if execution failed
  - `timestamp` - ISO 8601 timestamp for the measurement
  - `metadata` - Additional context information

  ## Usage

      metrics = %PerformanceMetrics{
        tool_slug: "czech-ares",
        start_time: start_time,
        end_time: end_time,
        latency_us: latency,
        latency_ms: div(latency, 1000),
        status: :success,
        timestamp: DateTime.utc_now()
      }

  """

  @enforce_keys [
    :tool_slug,
    :start_time,
    :end_time,
    :latency_us,
    :latency_ms,
    :status,
    :timestamp
  ]

  defstruct [
    :tool_slug,
    :start_time,
    :end_time,
    :latency_us,
    :latency_ms,
    :status,
    :error,
    :timestamp,
    metadata: %{}
  ]

  @type status :: :success | :error | :timeout

  @type t :: %__MODULE__{
          tool_slug: String.t(),
          start_time: integer(),
          end_time: integer(),
          latency_us: integer(),
          latency_ms: integer(),
          status: status(),
          error: String.t() | nil,
          timestamp: DateTime.t(),
          metadata: map()
        }

  @doc """
  Creates a new PerformanceMetrics struct with calculated latency.

  ## Examples

      iex> start_time = System.monotonic_time(:microsecond)
      iex> :timer.sleep(100)
      iex> end_time = System.monotonic_time(:microsecond)
      iex> metrics = PerformanceMetrics.new("test-tool", start_time, end_time, :success)
      iex> metrics.tool_slug
      "test-tool"
      iex> metrics.status
      :success
      iex> metrics.latency_ms >= 100
      true

  """
  @spec new(String.t(), integer(), integer(), status(), String.t() | nil, map()) :: t()
  def new(tool_slug, start_time, end_time, status, error \\ nil, metadata \\ %{}) do
    latency_us = end_time - start_time
    latency_ms = div(latency_us, 1000)

    %__MODULE__{
      tool_slug: tool_slug,
      start_time: start_time,
      end_time: end_time,
      latency_us: latency_us,
      latency_ms: latency_ms,
      status: status,
      error: error,
      timestamp: DateTime.utc_now(),
      metadata: metadata
    }
  end

  @doc """
  Validates if the performance metrics meet SLA requirements.

  ## Examples

      iex> metrics = PerformanceMetrics.new("test-tool", 0, 100_000, :success)
      iex> PerformanceMetrics.meets_sla?(metrics)
      true

      iex> metrics = PerformanceMetrics.new("test-tool", 0, 1_000_000, :success)
      iex> PerformanceMetrics.meets_sla?(metrics)
      false

  """
  @spec meets_sla?(t(), keyword()) :: boolean()
  def meets_sla?(metrics, sla_opts \\ []) do
    max_latency = Keyword.get(sla_opts, :max_latency_ms, 500)
    required_status = Keyword.get(sla_opts, :required_status, :success)

    metrics.latency_ms <= max_latency and metrics.status == required_status
  end

  @doc """
  Converts performance metrics to a map suitable for JSON serialization.

  ## Examples

      iex> metrics = PerformanceMetrics.new("test-tool", 0, 100_000, :success)
      iex> map = PerformanceMetrics.to_map(metrics)
      iex> map.tool_slug
      "test-tool"
      iex> map.latency_ms
      100

  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = metrics) do
    %{
      tool_slug: metrics.tool_slug,
      start_time: metrics.start_time,
      end_time: metrics.end_time,
      latency_us: metrics.latency_us,
      latency_ms: metrics.latency_ms,
      status: metrics.status,
      error: metrics.error,
      timestamp: metrics.timestamp,
      metadata: metrics.metadata
    }
  end

  @doc """
  Calculates aggregated statistics from a list of performance metrics.

  ## Examples

      iex> metrics_list = [
      ...>   PerformanceMetrics.new("tool-a", 0, 100_000, :success),
      ...>   PerformanceMetrics.new("tool-b", 0, 200_000, :success),
      ...>   PerformanceMetrics.new("tool-c", 0, 150_000, :error)
      ...> ]
      iex> stats = PerformanceMetrics.calculate_stats(metrics_list)
      iex> stats.total_executions
      3
      iex> stats.success_rate
      0.6666666666666666

  """
  @spec calculate_stats([t()]) :: map()
  def calculate_stats([]),
    do: %{
      total_executions: 0,
      successful_executions: 0,
      failed_executions: 0,
      success_rate: 0.0,
      latency_stats: calculate_latency_stats([])
    }

  def calculate_stats(metrics_list) when is_list(metrics_list) do
    total = length(metrics_list)
    successful = Enum.count(metrics_list, &(&1.status == :success))
    latencies = Enum.map(metrics_list, & &1.latency_ms)

    %{
      total_executions: total,
      successful_executions: successful,
      failed_executions: total - successful,
      success_rate: successful / total,
      latency_stats: calculate_latency_stats(latencies)
    }
  end

  # Private helper functions

  defp calculate_latency_stats([]), do: %{min: 0, max: 0, avg: 0, p50: 0, p95: 0, p99: 0}

  defp calculate_latency_stats(latencies) do
    sorted = Enum.sort(latencies)
    count = length(sorted)

    %{
      min: List.first(sorted),
      max: List.last(sorted),
      avg: Float.round(Enum.sum(latencies) / count, 2),
      p50: percentile(sorted, 0.50),
      p95: percentile(sorted, 0.95),
      p99: percentile(sorted, 0.99)
    }
  end

  @doc """
  Returns the value at the given percentile (0.0–1.0) of a pre-sorted list.

  Shared by `PerformanceMonitor` to avoid a duplicate definition (CDUP).

  ## Examples

      iex> PerformanceMetrics.percentile([10, 20, 30, 40], 0.5)
      20

  """
  @spec percentile([number()], float()) :: number() | nil
  def percentile([], _percentile), do: nil

  def percentile(sorted_list, percentile) do
    count = length(sorted_list)
    # Nearest-rank method: rank = ceil(p * n), clamped to [1, n]. Consistent
    # and monotonic across percentiles and list sizes (no half-to-even drift).
    rank = (percentile * count) |> ceil() |> max(1) |> min(count)
    Enum.at(sorted_list, rank - 1)
  end
end

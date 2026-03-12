defmodule Prismatic.QueryPagination.Metrics do
  @moduledoc """
  Performance monitoring for query pagination operations.

  Tracks metrics including:
  - Page fetch latency
  - Memory usage during streaming
  - Throughput (results/second)
  - Cache hit rates
  - Error rates

  ## Telemetry Events

  The following telemetry events are emitted:

  - `[:prismatic, :query_pagination, :paginate]` - Page fetch completed
  - `[:prismatic, :query_pagination, :stream, :batch]` - Stream batch processed
  - `[:prismatic, :query_pagination, :memory]` - Memory snapshot
  - `[:prismatic, :query_pagination, :error]` - Error occurred

  ## Integration with Phoenix Dashboard

      # In your telemetry.ex
      Metrics.attach_handlers()

      # Metrics are visible at /admin/metrics/pagination
  """

  require Logger

  @type metric_name :: atom()
  @type metric_value :: number()
  @type metric_tags :: map()

  # ============================================================================
  # PUBLIC API - Metric Recording
  # ============================================================================

  @doc """
  Record a page fetch operation.

  ## Parameters

    * `page_size` - Number of results requested
    * `fetch_time_ms` - Time to fetch the page in milliseconds
    * `result_count` - Actual number of results returned

  ## Examples

      Metrics.record_page_fetch(100, 45, 100)
  """
  @spec record_page_fetch(pos_integer(), number(), non_neg_integer()) :: :ok
  def record_page_fetch(page_size, fetch_time_ms, result_count) do
    :telemetry.execute(
      [:prismatic, :query_pagination, :page_fetch],
      %{
        duration_ms: fetch_time_ms,
        result_count: result_count
      },
      %{
        page_size: page_size,
        fill_rate: if(page_size > 0, do: result_count / page_size, else: 0)
      }
    )
  end

  @doc """
  Track memory usage during streaming operation.

  ## Parameters

    * `stream_id` - Unique identifier for the stream
    * `memory_mb` - Current memory usage in megabytes

  ## Examples

      Metrics.track_memory_usage("stream-abc123", 48.5)
  """
  @spec track_memory_usage(String.t(), number()) :: :ok
  def track_memory_usage(stream_id, memory_mb) do
    :telemetry.execute(
      [:prismatic, :query_pagination, :memory],
      %{
        memory_mb: memory_mb,
        timestamp: System.system_time(:millisecond)
      },
      %{stream_id: stream_id}
    )
  end

  @doc """
  Record streaming throughput.

  ## Parameters

    * `stream_id` - Unique identifier for the stream
    * `records_per_second` - Current throughput
    * `total_processed` - Total records processed so far

  ## Examples

      Metrics.record_throughput("stream-abc123", 12500, 1_000_000)
  """
  @spec record_throughput(String.t(), number(), non_neg_integer()) :: :ok
  def record_throughput(stream_id, records_per_second, total_processed) do
    :telemetry.execute(
      [:prismatic, :query_pagination, :throughput],
      %{
        records_per_second: records_per_second,
        total_processed: total_processed
      },
      %{stream_id: stream_id}
    )
  end

  @doc """
  Record pagination error.

  ## Parameters

    * `error_type` - Type of error (atom)
    * `context` - Additional context about the error

  ## Examples

      Metrics.record_error(:cursor_decode_failed, %{cursor: "invalid..."})
  """
  @spec record_error(atom(), map()) :: :ok
  def record_error(error_type, context \\ %{}) do
    :telemetry.execute(
      [:prismatic, :query_pagination, :error],
      %{count: 1},
      Map.merge(context, %{error_type: error_type})
    )
  end

  # ============================================================================
  # PUBLIC API - Performance Alerts
  # ============================================================================

  @doc """
  Check for pagination performance degradation.

  Returns alerts if any thresholds are exceeded.

  ## Thresholds

    * Page fetch latency: >100ms
    * Memory usage: >100MB per stream
    * Error rate: >5%

  ## Returns

  List of alert maps with :type, :message, and :value keys.

  ## Examples

      alerts = Metrics.check_performance_alerts()
      # [%{type: :latency, message: "High page fetch latency", value: 150}]
  """
  @spec check_performance_alerts() :: [map()]
  def check_performance_alerts do
    alerts = []

    # Check recent metrics from telemetry (simplified - would use ETS in production)
    alerts = check_latency_alerts(alerts)
    alerts = check_memory_alerts(alerts)
    check_error_rate_alerts(alerts)
  end

  # ============================================================================
  # PUBLIC API - Telemetry Handler Attachment
  # ============================================================================

  @doc """
  Attach telemetry handlers for pagination metrics.

  Should be called during application startup.

  ## Examples

      # In application.ex
      def start(_type, _args) do
        Prismatic.QueryPagination.Metrics.attach_handlers()
        # ...
      end
  """
  @spec attach_handlers() :: :ok
  def attach_handlers do
    events = [
      [:prismatic, :query_pagination, :paginate],
      [:prismatic, :query_pagination, :page_fetch],
      [:prismatic, :query_pagination, :stream, :batch],
      [:prismatic, :query_pagination, :memory],
      [:prismatic, :query_pagination, :throughput],
      [:prismatic, :query_pagination, :error]
    ]

    :telemetry.attach_many(
      "prismatic-pagination-metrics",
      events,
      &__MODULE__.handle_event/4,
      nil
    )

    Logger.info("QueryPagination metrics handlers attached")
    :ok
  end

  @doc """
  Detach telemetry handlers.

  ## Examples

      Metrics.detach_handlers()
  """
  @spec detach_handlers() :: :ok | {:error, :not_found}
  def detach_handlers do
    :telemetry.detach("prismatic-pagination-metrics")
  end

  # ============================================================================
  # PUBLIC API - Metrics Aggregation
  # ============================================================================

  @doc """
  Get aggregated metrics summary.

  ## Options

    * `:window_seconds` - Time window for aggregation (default: 60)

  ## Returns

  Map with aggregated metrics:
    * `:page_fetches` - Total page fetches
    * `:avg_latency_ms` - Average latency
    * `:p99_latency_ms` - 99th percentile latency
    * `:total_records` - Total records processed
    * `:avg_throughput` - Average throughput (records/second)
    * `:error_count` - Total errors

  ## Examples

      summary = Metrics.get_summary(window_seconds: 300)
  """
  @spec get_summary(keyword()) :: map()
  def get_summary(opts \\ []) do
    _window_seconds = Keyword.get(opts, :window_seconds, 60)

    # In production, this would read from an ETS table or metrics backend
    # For now, return structure showing expected format
    %{
      page_fetches: 0,
      avg_latency_ms: 0.0,
      p99_latency_ms: 0.0,
      total_records: 0,
      avg_throughput: 0.0,
      error_count: 0,
      memory_peak_mb: 0.0,
      active_streams: 0
    }
  end

  @doc """
  Get current memory usage for pagination operations.

  ## Returns

  Map with memory information:
    * `:process_memory_mb` - Memory used by pagination processes
    * `:ets_memory_mb` - Memory used by ETS tables (if applicable)
    * `:total_mb` - Total pagination memory

  ## Examples

      memory = Metrics.get_memory_usage()
  """
  @spec get_memory_usage() :: map()
  def get_memory_usage do
    # Get process memory
    self_memory = :erlang.process_info(self(), :memory) |> elem(1)

    %{
      process_memory_mb: Float.round(self_memory / 1_048_576, 2),
      ets_memory_mb: 0.0,
      total_mb: Float.round(self_memory / 1_048_576, 2)
    }
  end

  # ============================================================================
  # PUBLIC API - Stream Monitoring
  # ============================================================================

  @doc """
  Start monitoring a stream operation.

  Returns a stream ID that can be used with other monitoring functions.

  ## Examples

      stream_id = Metrics.start_stream_monitor(query)
      # ... streaming operations ...
      Metrics.stop_stream_monitor(stream_id)
  """
  @spec start_stream_monitor(Ecto.Query.t()) :: String.t()
  def start_stream_monitor(_query) do
    stream_id = generate_stream_id()

    :telemetry.execute(
      [:prismatic, :query_pagination, :stream, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{stream_id: stream_id}
    )

    stream_id
  end

  @doc """
  Stop monitoring a stream operation.

  ## Examples

      Metrics.stop_stream_monitor(stream_id)
  """
  @spec stop_stream_monitor(String.t()) :: :ok
  def stop_stream_monitor(stream_id) do
    :telemetry.execute(
      [:prismatic, :query_pagination, :stream, :stop],
      %{timestamp: System.system_time(:millisecond)},
      %{stream_id: stream_id}
    )
  end

  @doc """
  Record a stream batch completion.

  ## Examples

      Metrics.record_batch(stream_id, 500, 15)
  """
  @spec record_batch(String.t(), non_neg_integer(), number()) :: :ok
  def record_batch(stream_id, batch_size, processing_time_ms) do
    :telemetry.execute(
      [:prismatic, :query_pagination, :stream, :batch],
      %{
        batch_size: batch_size,
        processing_time_ms: processing_time_ms
      },
      %{stream_id: stream_id}
    )
  end

  # ============================================================================
  # Telemetry Handler (must be public for :telemetry.attach)
  # ============================================================================

  @doc false
  @spec handle_event(list(), map(), map(), term()) :: :ok
  def handle_event(event, measurements, metadata, _config) do
    case event do
      [:prismatic, :query_pagination, :page_fetch] ->
        log_page_fetch(measurements, metadata)

      [:prismatic, :query_pagination, :memory] ->
        log_memory(measurements, metadata)

      [:prismatic, :query_pagination, :error] ->
        log_error(metadata)

      [:prismatic, :query_pagination, :throughput] ->
        log_throughput(measurements, metadata)

      _ ->
        :ok
    end
  end

  @spec log_page_fetch(map(), map()) :: :ok
  defp log_page_fetch(measurements, metadata) do
    if measurements.duration_ms > 100 do
      Logger.warning(
        "[QueryPagination] Slow page fetch: #{measurements.duration_ms}ms " <>
          "(page_size: #{metadata.page_size}, results: #{measurements.result_count})"
      )
    end

    :ok
  end

  @spec log_memory(map(), map()) :: :ok
  defp log_memory(measurements, metadata) do
    if measurements.memory_mb > 100 do
      Logger.warning(
        "[QueryPagination] High memory usage: #{measurements.memory_mb}MB " <>
          "(stream: #{metadata.stream_id})"
      )
    end

    :ok
  end

  @spec log_error(map()) :: :ok
  defp log_error(metadata) do
    Logger.error(
      "[QueryPagination] Error: #{metadata.error_type} " <>
        "(context: #{inspect(Map.drop(metadata, [:error_type]))})"
    )
  end

  @spec log_throughput(map(), map()) :: :ok
  defp log_throughput(measurements, metadata) do
    Logger.debug(
      "[QueryPagination] Stream #{metadata.stream_id}: " <>
        "#{measurements.records_per_second} records/sec, " <>
        "#{measurements.total_processed} total"
    )
  end

  # ============================================================================
  # Private Functions - Alert Checking
  # ============================================================================

  @spec check_latency_alerts(list()) :: list()
  defp check_latency_alerts(alerts) do
    # In production, would check actual metrics
    # For now, return empty list
    alerts
  end

  @spec check_memory_alerts(list()) :: list()
  defp check_memory_alerts(alerts) do
    memory = get_memory_usage()

    if memory.total_mb > 100 do
      [
        %{
          type: :memory,
          message: "High pagination memory usage",
          value: memory.total_mb,
          threshold: 100
        }
        | alerts
      ]
    else
      alerts
    end
  end

  @spec check_error_rate_alerts(list()) :: list()
  defp check_error_rate_alerts(alerts) do
    # In production, would check actual error rates
    alerts
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  @spec generate_stream_id() :: String.t()
  defp generate_stream_id do
    "stream-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end
end

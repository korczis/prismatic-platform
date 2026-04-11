defmodule PrismaticApi.Monitoring.PerformanceTracker do
  @moduledoc """
  Real-time performance tracking for Prismatic API.

  Provides detailed performance analytics:
  - Request latency percentiles (p50, p95, p99)
  - Throughput tracking (requests per second)
  - Error rate monitoring
  - Endpoint-level performance breakdown
  - Trend analysis and alerting

  ## Performance Buckets

  Maintains rolling time windows for accurate percentile calculation:
  - 1-minute buckets for real-time monitoring
  - 5-minute buckets for trend analysis
  - Hourly aggregates for historical data

  ## Configuration

  ```elixir
  config :prismatic_api, PrismaticApi.Monitoring.PerformanceTracker,
    window_size_seconds: 60,
    bucket_count: 60,
    percentiles: [0.5, 0.9, 0.95, 0.99],
    slow_request_threshold_ms: 1000
  ```

  ## Telemetry Events

  - `[:prismatic_api, :performance, :slow_request]` - Request exceeded threshold
  - `[:prismatic_api, :performance, :throughput_alert]` - Unusual throughput detected
  - `[:prismatic_api, :performance, :error_rate_alert]` - Error rate exceeded threshold
  """

  use GenServer

  require Logger

  @type percentile :: float()
  @type performance_summary :: %{
          requests_total: non_neg_integer(),
          requests_per_second: float(),
          latency_p50_ms: float(),
          latency_p95_ms: float(),
          latency_p99_ms: float(),
          error_rate: float(),
          slow_requests: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the PerformanceTracker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a request completion.
  """
  @spec record_request(map()) :: :ok
  def record_request(attrs) do
    GenServer.cast(__MODULE__, {:record_request, attrs})
  end

  @doc """
  Returns a performance summary for the given time window.
  """
  @spec summary(window_seconds :: non_neg_integer()) :: performance_summary()
  def summary(window_seconds \\ 60) do
    GenServer.call(__MODULE__, {:summary, window_seconds}, 15_000)
  end

  @doc """
  Returns performance breakdown by endpoint.
  """
  @spec by_endpoint(window_seconds :: non_neg_integer()) :: map()
  def by_endpoint(window_seconds \\ 60) do
    GenServer.call(__MODULE__, {:by_endpoint, window_seconds}, 15_000)
  end

  @doc """
  Returns the top N slowest endpoints.
  """
  @spec slowest_endpoints(n :: non_neg_integer()) :: [map()]
  def slowest_endpoints(n \\ 10) do
    GenServer.call(__MODULE__, {:slowest_endpoints, n}, 15_000)
  end

  @doc """
  Returns current throughput (requests per second).
  """
  @spec throughput() :: float()
  def throughput do
    case summary(60) do
      %{requests_per_second: rps} -> rps
      _ -> 0.0
    end
  end

  @doc """
  Returns latency percentiles.
  """
  @spec latency_percentiles() :: map()
  def latency_percentiles do
    case summary(60) do
      %{latency_p50_ms: p50, latency_p95_ms: p95, latency_p99_ms: p99} ->
        %{p50: p50, p95: p95, p99: p99}

      _ ->
        %{p50: 0.0, p95: 0.0, p99: 0.0}
    end
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = %{
      window_size_seconds: Keyword.get(opts, :window_size_seconds, 60),
      bucket_count: Keyword.get(opts, :bucket_count, 60),
      percentiles: Keyword.get(opts, :percentiles, [0.5, 0.9, 0.95, 0.99]),
      slow_request_threshold_ms: Keyword.get(opts, :slow_request_threshold_ms, 1000),
      error_rate_threshold: Keyword.get(opts, :error_rate_threshold, 0.05),
      throughput_drop_threshold: Keyword.get(opts, :throughput_drop_threshold, 0.5)
    }

    state = %{
      config: config,
      buckets: init_buckets(config.bucket_count),
      current_bucket_index: 0,
      endpoint_stats: %{},
      slow_requests: [],
      baseline_throughput: nil,
      last_alert_time: nil
    }

    # Attach telemetry handler
    attach_telemetry_handler()

    # Schedule bucket rotation
    schedule_bucket_rotation(div(config.window_size_seconds * 1000, config.bucket_count))

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_request, attrs}, state) do
    endpoint = {Map.get(attrs, :app_name, "unknown"), Map.get(attrs, :action_name, "unknown")}
    latency_ms = Map.get(attrs, :latency_ms, 0)
    status = Map.get(attrs, :status, :ok)

    is_error =
      status in [:error, :internal_error, :function_error] or
        (is_integer(status) and status >= 400)

    # Update current bucket
    bucket_index = state.current_bucket_index
    buckets = update_bucket(state.buckets, bucket_index, latency_ms, is_error)

    # Update endpoint stats
    endpoint_stats = update_endpoint_stats(state.endpoint_stats, endpoint, latency_ms, is_error)

    # Track slow requests
    slow_requests =
      if latency_ms > state.config.slow_request_threshold_ms do
        emit_slow_request(endpoint, latency_ms)
        [{endpoint, latency_ms, DateTime.utc_now()} | Enum.take(state.slow_requests, 99)]
      else
        state.slow_requests
      end

    {:noreply,
     %{state | buckets: buckets, endpoint_stats: endpoint_stats, slow_requests: slow_requests}}
  end

  @impl true
  def handle_call({:summary, window_seconds}, _from, state) do
    summary = calculate_summary(state, window_seconds)
    {:reply, summary, state}
  end

  @impl true
  def handle_call({:by_endpoint, window_seconds}, _from, state) do
    # Calculate per-endpoint summaries
    endpoint_summaries =
      state.endpoint_stats
      |> Enum.map(fn {endpoint, stats} ->
        {endpoint, calculate_endpoint_summary(stats, window_seconds)}
      end)
      |> Map.new()

    {:reply, endpoint_summaries, state}
  end

  @impl true
  def handle_call({:slowest_endpoints, n}, _from, state) do
    # Get endpoints sorted by p99 latency
    slowest =
      state.endpoint_stats
      |> Enum.map(fn {{app, action}, stats} ->
        latencies = Map.get(stats, :latencies, [])
        p99 = percentile(latencies, 0.99)

        %{
          app: app,
          action: action,
          p99_ms: Float.round(p99, 2),
          request_count: length(latencies),
          avg_ms: Float.round(safe_avg(latencies), 2)
        }
      end)
      |> Enum.sort_by(& &1.p99_ms, :desc)
      |> Enum.take(n)

    {:reply, slowest, state}
  end

  @impl true
  def handle_info(:rotate_bucket, state) do
    # Move to next bucket and clear it
    next_index = rem(state.current_bucket_index + 1, state.config.bucket_count)
    buckets = put_elem(state.buckets, next_index, new_bucket())

    # Check for throughput alerts
    state = maybe_alert_throughput(state)

    # Schedule next rotation
    schedule_bucket_rotation(
      div(state.config.window_size_seconds * 1000, state.config.bucket_count)
    )

    {:noreply, %{state | buckets: buckets, current_bucket_index: next_index}}
  end

  # Private functions

  defp attach_telemetry_handler do
    events = [
      [:prismatic_api, :dispatch, :ok],
      [:prismatic_api, :dispatch, :not_found],
      [:prismatic_api, :dispatch, :error],
      [:prismatic_api, :dispatch, :function_error],
      [:prismatic_api, :dispatch, :internal_error]
    ]

    :telemetry.attach_many(
      "performance-tracker-handler",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  @doc false
  def handle_telemetry_event(
        [:prismatic_api, :dispatch, status],
        measurements,
        metadata,
        _config
      ) do
    attrs = %{
      app_name: Map.get(metadata, :app_name, "unknown"),
      action_name: Map.get(metadata, :action_name, "unknown"),
      latency_ms: Map.get(measurements, :duration, 0) / 1000,
      status: status
    }

    record_request(attrs)
  end

  defp init_buckets(count) do
    1..count
    |> Enum.map(fn _ -> new_bucket() end)
    |> List.to_tuple()
  end

  defp new_bucket do
    %{
      latencies: [],
      request_count: 0,
      error_count: 0,
      created_at: System.monotonic_time(:millisecond)
    }
  end

  defp update_bucket(buckets, index, latency_ms, is_error) do
    bucket = elem(buckets, index)

    updated = %{
      bucket
      | latencies: [latency_ms | Enum.take(bucket.latencies, 999)],
        request_count: bucket.request_count + 1,
        error_count: bucket.error_count + if(is_error, do: 1, else: 0)
    }

    put_elem(buckets, index, updated)
  end

  defp update_endpoint_stats(stats, endpoint, latency_ms, is_error) do
    current = Map.get(stats, endpoint, %{latencies: [], request_count: 0, error_count: 0})

    updated = %{
      latencies: [latency_ms | Enum.take(current.latencies, 999)],
      request_count: current.request_count + 1,
      error_count: current.error_count + if(is_error, do: 1, else: 0)
    }

    Map.put(stats, endpoint, updated)
  end

  defp calculate_summary(state, window_seconds) do
    # Determine how many buckets to include
    buckets_to_include = min(window_seconds, state.config.bucket_count)
    bucket_count = tuple_size(state.buckets)

    # Collect data from relevant buckets
    {all_latencies, total_requests, total_errors} =
      Enum.reduce(0..(buckets_to_include - 1), {[], 0, 0}, fn offset, {lats, reqs, errs} ->
        index = rem(state.current_bucket_index - offset + bucket_count, bucket_count)
        bucket = elem(state.buckets, index)

        {
          bucket.latencies ++ lats,
          reqs + bucket.request_count,
          errs + bucket.error_count
        }
      end)

    rps = total_requests / max(window_seconds, 1)
    error_rate = if total_requests > 0, do: total_errors / total_requests, else: 0.0

    slow_count =
      Enum.count(all_latencies, &(&1 > state.config.slow_request_threshold_ms))

    %{
      requests_total: total_requests,
      requests_per_second: Float.round(rps, 2),
      latency_p50_ms: Float.round(percentile(all_latencies, 0.5), 2),
      latency_p95_ms: Float.round(percentile(all_latencies, 0.95), 2),
      latency_p99_ms: Float.round(percentile(all_latencies, 0.99), 2),
      latency_avg_ms: Float.round(safe_avg(all_latencies), 2),
      latency_max_ms: Float.round(Enum.max(all_latencies, fn -> 0 end) * 1.0, 2),
      error_rate: Float.round(error_rate, 4),
      error_count: total_errors,
      slow_requests: slow_count,
      window_seconds: window_seconds
    }
  end

  defp calculate_endpoint_summary(stats, _window_seconds) do
    latencies = Map.get(stats, :latencies, [])
    requests = Map.get(stats, :request_count, 0)
    errors = Map.get(stats, :error_count, 0)

    error_rate = if requests > 0, do: errors / requests, else: 0.0

    %{
      request_count: requests,
      latency_p50_ms: Float.round(percentile(latencies, 0.5), 2),
      latency_p95_ms: Float.round(percentile(latencies, 0.95), 2),
      latency_p99_ms: Float.round(percentile(latencies, 0.99), 2),
      latency_avg_ms: Float.round(safe_avg(latencies), 2),
      error_rate: Float.round(error_rate, 4),
      error_count: errors
    }
  end

  defp percentile([], _p), do: 0.0

  defp percentile(values, p) do
    sorted = Enum.sort(values)
    k = (length(sorted) - 1) * p
    f = floor(k)
    c = ceil(k)

    if f == c do
      Enum.at(sorted, trunc(k), 0) * 1.0
    else
      lower = Enum.at(sorted, f, 0)
      upper = Enum.at(sorted, c, 0)
      lower + (upper - lower) * (k - f)
    end
  end

  defp safe_avg([]), do: 0.0
  defp safe_avg(values), do: Enum.sum(values) / length(values)

  defp maybe_alert_throughput(state) do
    current_rps = calculate_summary(state, 60).requests_per_second

    cond do
      # No baseline yet - set it if we have traffic
      state.baseline_throughput == nil and current_rps > 0 ->
        %{state | baseline_throughput: current_rps}

      # No baseline yet and no traffic - do nothing
      state.baseline_throughput == nil ->
        state

      # Baseline exists and throughput dropped significantly
      current_rps < state.baseline_throughput * state.config.throughput_drop_threshold ->
        if should_alert?(state.last_alert_time) do
          emit_throughput_alert(current_rps, state.baseline_throughput)
          %{state | last_alert_time: System.monotonic_time(:second)}
        else
          state
        end

      # Baseline exists - update with exponential moving average
      true ->
        new_baseline = state.baseline_throughput * 0.9 + current_rps * 0.1
        %{state | baseline_throughput: new_baseline}
    end
  end

  defp should_alert?(nil), do: true

  defp should_alert?(last_alert_time) do
    # Don't alert more than once per minute
    System.monotonic_time(:second) - last_alert_time > 60
  end

  defp schedule_bucket_rotation(interval_ms) do
    Process.send_after(self(), :rotate_bucket, interval_ms)
  end

  # Telemetry

  defp emit_slow_request(endpoint, latency_ms) do
    {app, action} = endpoint

    :telemetry.execute(
      [:prismatic_api, :performance, :slow_request],
      %{latency_ms: latency_ms},
      %{app: app, action: action}
    )
  end

  defp emit_throughput_alert(current_rps, baseline_rps) do
    :telemetry.execute(
      [:prismatic_api, :performance, :throughput_alert],
      %{current_rps: current_rps, baseline_rps: baseline_rps},
      %{}
    )

    Logger.warning(
      "Throughput alert: current #{Float.round(current_rps, 2)} RPS, baseline #{Float.round(baseline_rps, 2)} RPS"
    )
  end
end

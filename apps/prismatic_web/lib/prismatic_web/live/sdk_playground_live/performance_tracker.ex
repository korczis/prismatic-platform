defmodule PrismaticWeb.SdkPlaygroundLive.PerformanceTracker do
  @moduledoc """
  Performance analytics and metrics tracking for the SDK Playground.

  Collects and analyzes API performance metrics including response times,
  throughput, error rates, and trends over time.
  """

  use GenServer

  require Logger

  @type endpoint_metrics :: %{
          endpoint_path: String.t(),
          method: String.t(),
          total_requests: non_neg_integer(),
          successful_requests: non_neg_integer(),
          failed_requests: non_neg_integer(),
          average_response_time: float(),
          min_response_time: non_neg_integer() | nil,
          max_response_time: non_neg_integer() | nil,
          p50_response_time: non_neg_integer() | nil,
          p95_response_time: non_neg_integer() | nil,
          p99_response_time: non_neg_integer() | nil,
          last_request_at: DateTime.t() | nil,
          response_time_samples: list(non_neg_integer())
        }

  @type global_metrics :: %{
          total_requests: non_neg_integer(),
          successful_requests: non_neg_integer(),
          failed_requests: non_neg_integer(),
          average_response_time: float(),
          min_response_time: non_neg_integer() | nil,
          max_response_time: non_neg_integer() | nil,
          p95_response_time: non_neg_integer() | nil,
          p99_response_time: non_neg_integer() | nil,
          requests_per_second: float(),
          error_rate: float(),
          uptime: float(),
          last_updated: DateTime.t(),
          started_at: DateTime.t()
        }

  @type request_record :: %{
          id: String.t(),
          endpoint_path: String.t(),
          method: String.t(),
          status: :success | :error,
          response_time: non_neg_integer(),
          timestamp: DateTime.t(),
          error_type: String.t() | nil
        }

  # Maximum number of samples to keep for percentile calculations
  @max_samples 1000

  # Client API

  @doc """
  Starts the performance tracker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a completed API request with performance data.
  """
  @spec record_request(global_metrics(), map(), atom(), term()) :: global_metrics()
  def record_request(current_metrics, endpoint, status, response_data) do
    GenServer.call(__MODULE__, {:record_request, current_metrics, endpoint, status, response_data}, 5_000)
  end

  @doc """
  Gets current performance metrics for all tracked endpoints.
  """
  @spec get_current_metrics() :: global_metrics()
  def get_current_metrics do
    GenServer.call(__MODULE__, :get_current_metrics, 5_000)
  end

  @doc """
  Gets detailed metrics for a specific endpoint.
  """
  @spec get_endpoint_metrics(String.t(), String.t()) :: {:ok, endpoint_metrics()} | {:error, String.t()}
  def get_endpoint_metrics(method, path) do
    GenServer.call(__MODULE__, {:get_endpoint_metrics, method, path}, 5_000)
  end

  @doc """
  Gets a list of all tracked endpoints with their metrics.
  """
  @spec list_endpoint_metrics() :: list(endpoint_metrics())
  def list_endpoint_metrics do
    GenServer.call(__MODULE__, :list_endpoint_metrics, 5_000)
  end

  @doc """
  Gets recent request history with optional filtering.
  """
  @spec get_request_history(keyword()) :: list(request_record())
  def get_request_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_request_history, opts}, 5_000)
  end

  @doc """
  Exports performance metrics as JSON for external analysis.
  """
  @spec export_metrics(global_metrics()) :: String.t()
  def export_metrics(metrics) do
    export_data = %{
      global_metrics: metrics,
      endpoint_metrics: list_endpoint_metrics(),
      request_history: get_request_history(limit: 100),
      export_timestamp: DateTime.to_iso8601(DateTime.utc_now())
    }

    Jason.encode!(export_data, pretty: true)
  end

  @doc """
  Resets all performance metrics to initial state.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    GenServer.cast(__MODULE__, :reset_metrics)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    # Initialize ETS tables for performance data (if they don't exist)
    case :ets.whereis(:performance_metrics) do
      :undefined -> :ets.new(:performance_metrics, [:named_table, :public, :set])
      _table_id -> :ok
    end

    case :ets.whereis(:endpoint_metrics) do
      :undefined -> :ets.new(:endpoint_metrics, [:named_table, :public, :set])
      _table_id -> :ok
    end

    case :ets.whereis(:request_history) do
      :undefined -> :ets.new(:request_history, [:named_table, :public, :ordered_set])
      _table_id -> :ok
    end

    started_at = DateTime.utc_now()

    state = %{
      started_at: started_at,
      global_metrics: build_initial_global_metrics(started_at),
      endpoint_metrics: %{},
      request_history: [],
      cleanup_timer: nil
    }

    # Start cleanup timer for old request history
    # 5 minutes
    timer = Process.send_after(self(), :cleanup_old_records, 300_000)
    {:ok, %{state | cleanup_timer: timer}}
  end

  @impl true
  def handle_call({:record_request, _current_metrics, endpoint, status, response_data}, _from, state) do
    # Simulate response time 50-550ms
    request_time = :rand.uniform(500) + 50
    timestamp = DateTime.utc_now()

    # Create request record
    request_record = %{
      id: generate_request_id(),
      endpoint_path: Map.get(endpoint, :path, "unknown"),
      method: Map.get(endpoint, :method, "GET"),
      status: status,
      response_time: request_time,
      timestamp: timestamp,
      error_type: extract_error_type(response_data, status)
    }

    # Update endpoint-specific metrics
    endpoint_key = "#{request_record.method} #{request_record.endpoint_path}"

    updated_endpoint_metrics =
      update_endpoint_metrics(
        state.endpoint_metrics,
        endpoint_key,
        request_record
      )

    # Update global metrics
    updated_global_metrics =
      update_global_metrics(
        state.global_metrics,
        request_record,
        state.started_at
      )

    # Add to request history (keep last 500 requests)
    updated_history = Enum.take([request_record | state.request_history], 500)

    # Store in ETS
    :ets.insert(:performance_metrics, {:global, updated_global_metrics})
    :ets.insert(:endpoint_metrics, {endpoint_key, Map.get(updated_endpoint_metrics, endpoint_key)})
    :ets.insert(:request_history, {System.unique_integer([:positive]), request_record})

    new_state = %{
      state
      | global_metrics: updated_global_metrics,
        endpoint_metrics: updated_endpoint_metrics,
        request_history: updated_history
    }

    # Broadcast metrics update
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "api:performance",
      {:performance_update, updated_global_metrics}
    )

    {:reply, updated_global_metrics, new_state}
  end

  @impl true
  def handle_call(:get_current_metrics, _from, state) do
    {:reply, state.global_metrics, state}
  end

  @impl true
  def handle_call({:get_endpoint_metrics, method, path}, _from, state) do
    endpoint_key = "#{method} #{path}"

    case Map.get(state.endpoint_metrics, endpoint_key) do
      nil -> {:reply, {:error, "Endpoint not found"}, state}
      metrics -> {:reply, {:ok, metrics}, state}
    end
  end

  @impl true
  def handle_call(:list_endpoint_metrics, _from, state) do
    metrics_list = Map.values(state.endpoint_metrics)
    {:reply, metrics_list, state}
  end

  @impl true
  def handle_call({:get_request_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 50)
    status_filter = Keyword.get(opts, :status)
    endpoint_filter = Keyword.get(opts, :endpoint)

    filtered_history =
      state.request_history
      |> apply_history_filters(status_filter, endpoint_filter)
      |> Enum.take(limit)

    {:reply, filtered_history, state}
  end

  @impl true
  def handle_cast(:reset_metrics, state) do
    # Reset all metrics to initial state
    started_at = DateTime.utc_now()

    new_state = %{
      state
      | global_metrics: build_initial_global_metrics(started_at),
        endpoint_metrics: %{},
        request_history: [],
        started_at: started_at
    }

    # Clear ETS tables
    :ets.delete_all_objects(:performance_metrics)
    :ets.delete_all_objects(:endpoint_metrics)
    :ets.delete_all_objects(:request_history)

    Logger.info("Performance metrics reset")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_old_records, state) do
    # Clean up request history older than 1 hour
    cutoff_time = DateTime.add(DateTime.utc_now(), -3600, :second)

    updated_history = Enum.filter(state.request_history, &DateTime.after?(&1.timestamp, cutoff_time))

    # Clean up ETS request history
    :ets.foldl(
      fn {key, record}, acc ->
        if DateTime.before?(record.timestamp, cutoff_time) do
          :ets.delete(:request_history, key)
        end

        acc
      end,
      nil,
      :request_history
    )

    # Schedule next cleanup
    timer = Process.send_after(self(), :cleanup_old_records, 300_000)

    new_state = %{state | request_history: updated_history, cleanup_timer: timer}

    {:noreply, new_state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("Performance tracker shutting down", reason: reason)

    if state.cleanup_timer do
      Process.cancel_timer(state.cleanup_timer)
    end

    :ok
  end

  # Private Functions

  @spec build_initial_global_metrics(DateTime.t()) :: global_metrics()
  defp build_initial_global_metrics(started_at) do
    %{
      total_requests: 0,
      successful_requests: 0,
      failed_requests: 0,
      average_response_time: 0.0,
      min_response_time: nil,
      max_response_time: nil,
      p95_response_time: nil,
      p99_response_time: nil,
      requests_per_second: 0.0,
      error_rate: 0.0,
      uptime: 100.0,
      last_updated: DateTime.utc_now(),
      started_at: started_at
    }
  end

  @spec generate_request_id() :: String.t()
  defp generate_request_id do
    "req_" <> (8 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false))
  end

  @spec extract_error_type(term(), atom()) :: String.t() | nil
  defp extract_error_type(_, :success), do: nil

  defp extract_error_type(%{status_code: code}, :error) when is_integer(code) do
    case code do
      400 -> "bad_request"
      401 -> "unauthorized"
      403 -> "forbidden"
      404 -> "not_found"
      422 -> "unprocessable_entity"
      500 -> "internal_server_error"
      502 -> "bad_gateway"
      503 -> "service_unavailable"
      504 -> "gateway_timeout"
      _ -> "http_error_#{code}"
    end
  end

  defp extract_error_type(%{connection_error: _}, :error), do: "connection_error"
  defp extract_error_type(_, :error), do: "unknown_error"

  @spec update_endpoint_metrics(map(), String.t(), request_record()) :: map()
  defp update_endpoint_metrics(current_metrics, endpoint_key, request) do
    current =
      Map.get(current_metrics, endpoint_key, %{
        endpoint_path: request.endpoint_path,
        method: request.method,
        total_requests: 0,
        successful_requests: 0,
        failed_requests: 0,
        average_response_time: 0.0,
        min_response_time: nil,
        max_response_time: nil,
        p50_response_time: nil,
        p95_response_time: nil,
        p99_response_time: nil,
        last_request_at: nil,
        response_time_samples: []
      })

    # Update counts
    total_requests = current.total_requests + 1

    successful_requests =
      if request.status == :success do
        current.successful_requests + 1
      else
        current.successful_requests
      end

    failed_requests =
      if request.status == :error do
        current.failed_requests + 1
      else
        current.failed_requests
      end

    # Update response time samples
    new_samples = Enum.take([request.response_time | current.response_time_samples], @max_samples)

    # Calculate statistics
    avg_response_time = Enum.sum(new_samples) / length(new_samples)
    min_response_time = safe_min(current.min_response_time, request.response_time)
    max_response_time = safe_max(current.max_response_time, request.response_time)

    # Calculate percentiles
    sorted_samples = Enum.sort(new_samples)
    p50 = percentile(sorted_samples, 50)
    p95 = percentile(sorted_samples, 95)
    p99 = percentile(sorted_samples, 99)

    updated_metrics = %{
      current
      | total_requests: total_requests,
        successful_requests: successful_requests,
        failed_requests: failed_requests,
        average_response_time: Float.round(avg_response_time, 2),
        min_response_time: min_response_time,
        max_response_time: max_response_time,
        p50_response_time: p50,
        p95_response_time: p95,
        p99_response_time: p99,
        last_request_at: request.timestamp,
        response_time_samples: new_samples
    }

    Map.put(current_metrics, endpoint_key, updated_metrics)
  end

  @spec update_global_metrics(global_metrics(), request_record(), DateTime.t()) :: global_metrics()
  defp update_global_metrics(current, request, started_at) do
    total_requests = current.total_requests + 1

    successful_requests =
      if request.status == :success do
        current.successful_requests + 1
      else
        current.successful_requests
      end

    failed_requests =
      if request.status == :error do
        current.failed_requests + 1
      else
        current.failed_requests
      end

    # Calculate average response time (simplified)
    new_avg =
      if current.total_requests == 0 do
        request.response_time * 1.0
      else
        (current.average_response_time * current.total_requests + request.response_time) / total_requests
      end

    # Update min/max
    min_response_time = safe_min(current.min_response_time, request.response_time)
    max_response_time = safe_max(current.max_response_time, request.response_time)

    # Calculate requests per second
    duration_seconds = max(DateTime.diff(DateTime.utc_now(), started_at), 1)
    requests_per_second = total_requests / duration_seconds

    # Calculate error rate
    error_rate =
      if total_requests > 0 do
        failed_requests / total_requests * 100
      else
        0.0
      end

    %{
      current
      | total_requests: total_requests,
        successful_requests: successful_requests,
        failed_requests: failed_requests,
        average_response_time: Float.round(new_avg, 2),
        min_response_time: min_response_time,
        max_response_time: max_response_time,
        requests_per_second: Float.round(requests_per_second, 2),
        error_rate: Float.round(error_rate, 2),
        last_updated: DateTime.utc_now()
    }
  end

  @spec safe_min(term(), term()) :: term()
  defp safe_min(nil, value), do: value
  defp safe_min(value, nil), do: value
  defp safe_min(a, b) when a <= b, do: a
  defp safe_min(_, b), do: b

  @spec safe_max(term(), term()) :: term()
  defp safe_max(nil, value), do: value
  defp safe_max(value, nil), do: value
  defp safe_max(a, b) when a >= b, do: a
  defp safe_max(_, b), do: b

  @spec percentile(list(number()), number()) :: number() | nil
  defp percentile([], _), do: nil

  defp percentile(sorted_list, percentile) do
    n = length(sorted_list)
    index = Float.floor(n * percentile / 100)

    cond do
      index >= n -> List.last(sorted_list)
      index <= 0 -> List.first(sorted_list)
      true -> Enum.at(sorted_list, trunc(index))
    end
  end

  @spec apply_history_filters(list(request_record()), atom() | nil, String.t() | nil) :: list(request_record())
  defp apply_history_filters(history, status_filter, endpoint_filter) do
    history
    |> filter_by_status(status_filter)
    |> filter_by_endpoint(endpoint_filter)
  end

  @spec filter_by_status(list(request_record()), atom() | nil) :: list(request_record())
  defp filter_by_status(history, nil), do: history
  defp filter_by_status(history, status), do: Enum.filter(history, &(&1.status == status))

  @spec filter_by_endpoint(list(request_record()), String.t() | nil) :: list(request_record())
  defp filter_by_endpoint(history, nil), do: history

  defp filter_by_endpoint(history, endpoint) do
    Enum.filter(history, &String.contains?(&1.endpoint_path, endpoint))
  end
end

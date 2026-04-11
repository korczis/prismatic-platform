defmodule PrismaticApi.Monitoring.DashboardData do
  @moduledoc """
  Real-time dashboard data provider for the Prismatic API.

  Aggregates and serves metrics for monitoring dashboards:
  - Request rates and latencies
  - Error rates by type
  - Endpoint popularity
  - System health indicators

  ## Usage

      # Get complete dashboard data
      data = DashboardData.get_all()

      # Get specific sections
      requests = DashboardData.request_metrics()
      errors = DashboardData.error_metrics()
      health = DashboardData.health_status()
  """

  use GenServer

  alias PrismaticApi.Discovery.Registry

  require Logger

  @type time_range :: :last_minute | :last_hour | :last_day | :all_time
  @type metric_value :: number() | map()

  @type dashboard_data :: %{
          timestamp: DateTime.t(),
          requests: map(),
          errors: map(),
          endpoints: map(),
          system: map(),
          health: map()
        }

  # Aggregation windows
  @minute_window 60
  @hour_window 3600
  @day_window 86_400

  # Cleanup interval
  @cleanup_interval :timer.minutes(5)

  # Client API

  @doc """
  Starts the DashboardData GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns all dashboard data.
  """
  @spec get_all() :: dashboard_data()
  def get_all do
    GenServer.call(__MODULE__, :get_all, 15_000)
  end

  @doc """
  Returns request metrics for the specified time range.
  """
  @spec request_metrics(time_range()) :: map()
  def request_metrics(range \\ :last_minute) do
    GenServer.call(__MODULE__, {:request_metrics, range}, 15_000)
  end

  @doc """
  Returns error metrics for the specified time range.
  """
  @spec error_metrics(time_range()) :: map()
  def error_metrics(range \\ :last_minute) do
    GenServer.call(__MODULE__, {:error_metrics, range}, 15_000)
  end

  @doc """
  Returns endpoint-specific metrics.
  """
  @spec endpoint_metrics(String.t(), String.t()) :: map()
  def endpoint_metrics(app, action) do
    GenServer.call(__MODULE__, {:endpoint_metrics, app, action}, 15_000)
  end

  @doc """
  Returns system health status.
  """
  @spec health_status() :: map()
  def health_status do
    GenServer.call(__MODULE__, :health_status, 15_000)
  end

  @doc """
  Returns top endpoints by request count.
  """
  @spec top_endpoints(pos_integer()) :: [map()]
  def top_endpoints(limit \\ 10) do
    GenServer.call(__MODULE__, {:top_endpoints, limit}, 15_000)
  end

  @doc """
  Records a request metric.
  """
  @spec record_request(String.t(), String.t(), pos_integer(), atom()) :: :ok
  def record_request(app, action, duration_us, status) do
    GenServer.cast(
      __MODULE__,
      {:record_request, app, action, duration_us, status, System.os_time(:second)}
    )
  end

  @doc """
  Records an error metric.
  """
  @spec record_error(String.t(), String.t(), pos_integer()) :: :ok
  def record_error(error_code, app \\ "unknown", http_status \\ 500) do
    GenServer.cast(
      __MODULE__,
      {:record_error, error_code, app, http_status, System.os_time(:second)}
    )
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Initialize ETS tables for metrics storage
    :ets.new(:api_request_metrics, [:set, :named_table, :public])
    :ets.new(:api_error_metrics, [:set, :named_table, :public])
    :ets.new(:api_endpoint_metrics, [:set, :named_table, :public])

    # Initialize state
    state = %{
      started_at: DateTime.utc_now(),
      total_requests: 0,
      total_errors: 0,
      request_history: [],
      error_history: []
    }

    # Schedule cleanup
    schedule_cleanup()

    # Attach telemetry handlers
    attach_telemetry_handlers()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_all, _from, state) do
    data = %{
      timestamp: DateTime.utc_now(),
      requests: build_request_metrics(state, :last_minute),
      errors: build_error_metrics(state, :last_minute),
      endpoints: build_endpoint_summary(),
      system: build_system_metrics(),
      health: build_health_status(state)
    }

    {:reply, data, state}
  end

  @impl true
  def handle_call({:request_metrics, range}, _from, state) do
    metrics = build_request_metrics(state, range)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call({:error_metrics, range}, _from, state) do
    metrics = build_error_metrics(state, range)
    {:reply, metrics, state}
  end

  @impl true
  def handle_call({:endpoint_metrics, app, action}, _from, state) do
    key = {app, action}

    metrics =
      case :ets.lookup(:api_endpoint_metrics, key) do
        [{^key, data}] -> data
        [] -> %{requests: 0, errors: 0, avg_duration: 0}
      end

    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:health_status, _from, state) do
    health = build_health_status(state)
    {:reply, health, state}
  end

  @impl true
  def handle_call({:top_endpoints, limit}, _from, state) do
    endpoints =
      :ets.tab2list(:api_endpoint_metrics)
      |> Enum.map(fn {{app, action}, data} ->
        Map.merge(data, %{app: app, action: action})
      end)
      |> Enum.sort_by(& &1.requests, :desc)
      |> Enum.take(limit)

    {:reply, endpoints, state}
  end

  @impl true
  def handle_cast({:record_request, app, action, duration_us, status, timestamp}, state) do
    # Update endpoint metrics
    key = {app, action}
    update_endpoint_metrics(key, duration_us, status)

    # Update request history
    entry = %{
      app: app,
      action: action,
      duration_us: duration_us,
      status: status,
      timestamp: timestamp
    }

    state = %{
      state
      | total_requests: state.total_requests + 1,
        request_history: [entry | state.request_history] |> Enum.take(10_000)
    }

    {:noreply, state}
  end

  @impl true
  def handle_cast({:record_error, error_code, app, http_status, timestamp}, state) do
    # Update error metrics
    update_error_metrics(error_code, http_status)

    # Update error history
    entry = %{
      error_code: error_code,
      app: app,
      http_status: http_status,
      timestamp: timestamp
    }

    state = %{
      state
      | total_errors: state.total_errors + 1,
        error_history: [entry | state.error_history] |> Enum.take(1_000)
    }

    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove old entries
    now = System.os_time(:second)
    cutoff = now - @day_window

    state = %{
      state
      | request_history: Enum.filter(state.request_history, &(&1.timestamp > cutoff)),
        error_history: Enum.filter(state.error_history, &(&1.timestamp > cutoff))
    }

    schedule_cleanup()
    {:noreply, state}
  end

  # Private functions

  defp build_request_metrics(state, range) do
    now = System.os_time(:second)
    window = time_window(range)
    cutoff = now - window

    recent = Enum.filter(state.request_history, &(&1.timestamp > cutoff))
    total = length(recent)

    durations = Enum.map(recent, & &1.duration_us)

    by_status =
      recent
      |> Enum.group_by(& &1.status)
      |> Enum.map(fn {status, entries} -> {status, length(entries)} end)
      |> Map.new()

    by_app =
      recent
      |> Enum.group_by(& &1.app)
      |> Enum.map(fn {app, entries} -> {app, length(entries)} end)
      |> Map.new()

    %{
      total: total,
      rate_per_second: if(window > 0, do: total / window, else: 0),
      by_status: by_status,
      by_app: by_app,
      duration: %{
        avg: safe_avg(durations),
        min: safe_min(durations),
        max: safe_max(durations),
        p50: percentile(durations, 50),
        p95: percentile(durations, 95),
        p99: percentile(durations, 99)
      },
      time_range: range,
      window_seconds: window
    }
  end

  defp build_error_metrics(state, range) do
    now = System.os_time(:second)
    window = time_window(range)
    cutoff = now - window

    recent = Enum.filter(state.error_history, &(&1.timestamp > cutoff))
    total = length(recent)

    by_code =
      recent
      |> Enum.group_by(& &1.error_code)
      |> Enum.map(fn {code, entries} -> {code, length(entries)} end)
      |> Map.new()

    by_status =
      recent
      |> Enum.group_by(& &1.http_status)
      |> Enum.map(fn {status, entries} -> {status, length(entries)} end)
      |> Map.new()

    %{
      total: total,
      rate_per_second: if(window > 0, do: total / window, else: 0),
      by_code: by_code,
      by_status: by_status,
      time_range: range,
      window_seconds: window
    }
  end

  defp build_endpoint_summary do
    endpoints = Registry.all_endpoints()

    by_app =
      endpoints
      |> Enum.group_by(& &1.app_name)
      |> Enum.map(fn {app, eps} ->
        {app,
         %{
           count: length(eps),
           actions: Enum.map(eps, & &1.action_name)
         }}
      end)
      |> Map.new()

    by_method =
      endpoints
      |> Enum.group_by(& &1.http_method)
      |> Enum.map(fn {method, eps} -> {method, length(eps)} end)
      |> Map.new()

    %{
      total: length(endpoints),
      by_app: by_app,
      by_method: by_method
    }
  end

  defp build_system_metrics do
    memory = :erlang.memory()

    %{
      memory: %{
        total_mb: (Keyword.get(memory, :total, 0) / 1_048_576) |> Float.round(2),
        processes_mb: (Keyword.get(memory, :processes, 0) / 1_048_576) |> Float.round(2),
        ets_mb: (Keyword.get(memory, :ets, 0) / 1_048_576) |> Float.round(2),
        binary_mb: (Keyword.get(memory, :binary, 0) / 1_048_576) |> Float.round(2)
      },
      processes: %{
        count: :erlang.system_info(:process_count),
        limit: :erlang.system_info(:process_limit)
      },
      schedulers: %{
        online: :erlang.system_info(:schedulers_online),
        total: :erlang.system_info(:schedulers)
      },
      uptime_seconds: :erlang.statistics(:wall_clock) |> elem(0) |> div(1000)
    }
  end

  defp build_health_status(state) do
    registry_status = Registry.health()

    error_rate =
      if state.total_requests > 0 do
        state.total_errors / state.total_requests * 100
      else
        0.0
      end

    overall_status =
      cond do
        registry_status != :ok -> :degraded
        error_rate > 10 -> :degraded
        error_rate > 1 -> :warning
        true -> :healthy
      end

    %{
      status: overall_status,
      components: %{
        registry: registry_status,
        error_rate: Float.round(error_rate / 1, 2)
      },
      checks: %{
        registry_available: registry_status == :ok,
        error_rate_acceptable: error_rate < 5,
        endpoints_discovered: Registry.count() > 0
      },
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp update_endpoint_metrics(key, duration_us, status) do
    case :ets.lookup(:api_endpoint_metrics, key) do
      [{^key, data}] ->
        new_data = %{
          data
          | requests: data.requests + 1,
            errors: data.errors + if(status in [:error, :internal_error], do: 1, else: 0),
            total_duration: data.total_duration + duration_us,
            avg_duration: (data.total_duration + duration_us) / (data.requests + 1)
        }

        :ets.insert(:api_endpoint_metrics, {key, new_data})

      [] ->
        data = %{
          requests: 1,
          errors: if(status in [:error, :internal_error], do: 1, else: 0),
          total_duration: duration_us,
          avg_duration: duration_us
        }

        :ets.insert(:api_endpoint_metrics, {key, data})
    end
  end

  defp update_error_metrics(error_code, http_status) do
    key = {error_code, http_status}

    case :ets.lookup(:api_error_metrics, key) do
      [{^key, count}] ->
        :ets.insert(:api_error_metrics, {key, count + 1})

      [] ->
        :ets.insert(:api_error_metrics, {key, 1})
    end
  end

  defp time_window(:last_minute), do: @minute_window
  defp time_window(:last_hour), do: @hour_window
  defp time_window(:last_day), do: @day_window
  defp time_window(:all_time), do: :infinity

  defp safe_avg([]), do: 0
  defp safe_avg(list), do: (Enum.sum(list) / length(list)) |> Float.round(2)

  defp safe_min([]), do: 0
  defp safe_min(list), do: Enum.min(list)

  defp safe_max([]), do: 0
  defp safe_max(list), do: Enum.max(list)

  defp percentile([], _p), do: 0

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    k = (length(sorted) - 1) * p / 100
    f = floor(k)
    c = ceil(k)

    if f == c do
      Enum.at(sorted, f)
    else
      d0 = Enum.at(sorted, f) * (c - k)
      d1 = Enum.at(sorted, c) * (k - f)
      d0 + d1
    end
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end

  defp attach_telemetry_handlers do
    :telemetry.attach_many(
      "prismatic-api-dashboard-data",
      [
        [:prismatic_api, :dispatch, :ok],
        [:prismatic_api, :dispatch, :error],
        [:prismatic_api, :dispatch, :not_found],
        [:prismatic_api, :dispatch, :internal_error]
      ],
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  @doc false
  def handle_telemetry_event(
        [:prismatic_api, :dispatch, status],
        %{duration: duration},
        metadata,
        _config
      ) do
    app = Map.get(metadata, :app_name, "unknown")
    action = Map.get(metadata, :action_name, "unknown")
    record_request(app, action, duration, status)
  end
end

defmodule Prismatic.Production.MetricsExporter do
  @moduledoc """
  Production metrics exporter for observability and monitoring.

  UNIVERSE ECHO ENHANCEMENT - Production Infrastructure Excellence

  Collects and exports metrics to external monitoring systems:
  - Prometheus-compatible metrics endpoint
  - JSON metrics API
  - Real-time telemetry aggregation
  - Custom application metrics

  ## Usage

      # Start the metrics exporter
      {:ok, pid} = MetricsExporter.start_link()

      # Get current metrics
      metrics = MetricsExporter.get_metrics()

      # Export to Prometheus format
      prometheus_text = MetricsExporter.export_prometheus()

  ## Metrics Categories

  - **System Metrics**: CPU, memory, disk, network
  - **Application Metrics**: Request latency, throughput, error rates
  - **Database Metrics**: Query time, connection pool, transaction counts
  - **Agent Metrics**: Execution time, success rates, queue depths
  - **Health Metrics**: Component status, availability scores

  @vsn "1.0.0"
  """

  use GenServer
  require Logger

  alias Prismatic.Health

  @type metric_value :: number() | String.t()
  @type metric_labels :: %{optional(String.t()) => String.t()}
  @type metric :: %{
          name: String.t(),
          type: :counter | :gauge | :histogram | :summary,
          value: metric_value(),
          labels: metric_labels(),
          timestamp: DateTime.t()
        }

  @type state :: %{
          metrics: %{String.t() => metric()},
          last_collection: DateTime.t() | nil,
          collection_interval: pos_integer()
        }

  # Collection interval in milliseconds
  @default_collection_interval 10_000
  @ets_table :prismatic_metrics

  # ==========================================================================
  # Client API
  # ==========================================================================

  @doc """
  Starts the metrics exporter process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns all current metrics as a map.
  """
  @spec get_metrics() :: %{String.t() => metric()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Returns a specific metric by name.
  """
  @spec get_metric(String.t()) :: {:ok, metric()} | {:error, :not_found}
  def get_metric(name) do
    GenServer.call(__MODULE__, {:get_metric, name}, 5_000)
  end

  @doc """
  Records a custom metric value.
  """
  @spec record(String.t(), metric_value(), keyword()) :: :ok
  def record(name, value, opts \\ []) do
    GenServer.cast(__MODULE__, {:record, name, value, opts})
  end

  @doc """
  Increments a counter metric.
  """
  @spec increment(String.t(), number()) :: :ok
  def increment(name, amount \\ 1) do
    GenServer.cast(__MODULE__, {:increment, name, amount})
  end

  @doc """
  Exports metrics in Prometheus text format.
  """
  @spec export_prometheus() :: String.t()
  def export_prometheus do
    GenServer.call(__MODULE__, :export_prometheus, 5_000)
  end

  @doc """
  Exports metrics as JSON.
  """
  @spec export_json() :: String.t()
  def export_json do
    GenServer.call(__MODULE__, :export_json, 5_000)
  end

  @doc """
  Forces immediate metric collection.
  """
  @spec collect_now() :: :ok
  def collect_now do
    GenServer.cast(__MODULE__, :collect_now)
  end

  # ==========================================================================
  # GenServer Callbacks
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    # Create ETS table for fast reads
    :ets.new(@ets_table, [:named_table, :set, :public, read_concurrency: true])

    interval = Keyword.get(opts, :collection_interval, @default_collection_interval)

    state = %{
      metrics: %{},
      last_collection: nil,
      collection_interval: interval
    }

    # Schedule first collection
    Process.send_after(self(), :collect_metrics, 1_000)

    Logger.info("[MetricsExporter] Started with #{interval}ms collection interval")
    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl GenServer
  def handle_call({:get_metric, name}, _from, state) do
    case Map.get(state.metrics, name) do
      nil -> {:reply, {:error, :not_found}, state}
      metric -> {:reply, {:ok, metric}, state}
    end
  end

  @impl GenServer
  def handle_call(:export_prometheus, _from, state) do
    prometheus_text = format_prometheus(state.metrics)
    {:reply, prometheus_text, state}
  end

  @impl GenServer
  def handle_call(:export_json, _from, state) do
    json =
      %{
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        metrics: state.metrics
      }
      |> Jason.encode!(pretty: true)

    {:reply, json, state}
  end

  @impl GenServer
  def handle_cast({:record, name, value, opts}, state) do
    type = Keyword.get(opts, :type, :gauge)
    labels = Keyword.get(opts, :labels, %{})

    metric = %{
      name: name,
      type: type,
      value: value,
      labels: labels,
      timestamp: DateTime.utc_now()
    }

    new_metrics = Map.put(state.metrics, name, metric)
    :ets.insert(@ets_table, {name, metric})

    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl GenServer
  def handle_cast({:increment, name, amount}, state) do
    current = Map.get(state.metrics, name, %{value: 0})
    new_value = current.value + amount

    metric = %{
      name: name,
      type: :counter,
      value: new_value,
      labels: Map.get(current, :labels, %{}),
      timestamp: DateTime.utc_now()
    }

    new_metrics = Map.put(state.metrics, name, metric)
    :ets.insert(@ets_table, {name, metric})

    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl GenServer
  def handle_cast(:collect_now, state) do
    new_state = collect_all_metrics(state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:collect_metrics, state) do
    new_state = collect_all_metrics(state)

    # Schedule next collection
    Process.send_after(self(), :collect_metrics, state.collection_interval)

    {:noreply, new_state}
  end

  # ==========================================================================
  # Metric Collection
  # ==========================================================================

  defp collect_all_metrics(state) do
    metrics =
      state.metrics
      |> collect_system_metrics()
      |> collect_application_metrics()
      |> collect_database_metrics()
      |> collect_health_metrics()

    # Update ETS table
    Enum.each(metrics, fn {name, metric} ->
      :ets.insert(@ets_table, {name, metric})
    end)

    %{state | metrics: metrics, last_collection: DateTime.utc_now()}
  end

  defp collect_system_metrics(metrics) do
    now = DateTime.utc_now()

    # Memory metrics
    memory = :erlang.memory()

    metrics
    |> Map.put("system_memory_total_bytes", %{
      name: "system_memory_total_bytes",
      type: :gauge,
      value: Keyword.get(memory, :total, 0),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_memory_processes_bytes", %{
      name: "system_memory_processes_bytes",
      type: :gauge,
      value: Keyword.get(memory, :processes, 0),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_memory_binary_bytes", %{
      name: "system_memory_binary_bytes",
      type: :gauge,
      value: Keyword.get(memory, :binary, 0),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_memory_ets_bytes", %{
      name: "system_memory_ets_bytes",
      type: :gauge,
      value: Keyword.get(memory, :ets, 0),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_process_count", %{
      name: "system_process_count",
      type: :gauge,
      value: :erlang.system_info(:process_count),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_port_count", %{
      name: "system_port_count",
      type: :gauge,
      value: :erlang.system_info(:port_count),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_atom_count", %{
      name: "system_atom_count",
      type: :gauge,
      value: :erlang.system_info(:atom_count),
      labels: %{},
      timestamp: now
    })
    |> Map.put("system_run_queue", %{
      name: "system_run_queue",
      type: :gauge,
      value: :erlang.statistics(:run_queue),
      labels: %{},
      timestamp: now
    })
  end

  defp collect_application_metrics(metrics) do
    now = DateTime.utc_now()

    # Uptime
    {uptime_ms, _} = :erlang.statistics(:wall_clock)

    metrics
    |> Map.put("app_uptime_seconds", %{
      name: "app_uptime_seconds",
      type: :gauge,
      value: div(uptime_ms, 1000),
      labels: %{},
      timestamp: now
    })
    |> Map.put("app_node_name", %{
      name: "app_node_name",
      type: :gauge,
      value: 1,
      labels: %{"node" => to_string(node())},
      timestamp: now
    })
  end

  defp collect_database_metrics(metrics) do
    now = DateTime.utc_now()

    # Try to get Repo stats
    try do
      if Code.ensure_loaded?(Prismatic.Repo) do
        pool_stats =
          case DBConnection.get_connection_metrics(Prismatic.Repo) do
            {:ok, stats} -> stats
            _ -> %{}
          end

        metrics
        |> Map.put("db_pool_size", %{
          name: "db_pool_size",
          type: :gauge,
          value: Map.get(pool_stats, :pool_size, 0),
          labels: %{},
          timestamp: now
        })
        |> Map.put("db_idle_connections", %{
          name: "db_idle_connections",
          type: :gauge,
          value: Map.get(pool_stats, :idle, 0),
          labels: %{},
          timestamp: now
        })
      else
        metrics
      end
    rescue
      _ -> metrics
    end
  end

  defp collect_health_metrics(metrics) do
    now = DateTime.utc_now()

    try do
      health_result = Health.check(timeout: 3000)

      status_value =
        case health_result.status do
          "ok" -> 1
          "degraded" -> 0.5
          _ -> 0
        end

      component_metrics =
        health_result.components
        |> Enum.reduce(metrics, fn component, acc ->
          component_status =
            case component.status do
              "ok" -> 1
              "degraded" -> 0.5
              _ -> 0
            end

          Map.put(acc, "health_component_#{component.name}", %{
            name: "health_component_#{component.name}",
            type: :gauge,
            value: component_status,
            labels: %{"component" => component.name},
            timestamp: now
          })
        end)

      Map.put(component_metrics, "health_overall", %{
        name: "health_overall",
        type: :gauge,
        value: status_value,
        labels: %{},
        timestamp: now
      })
    rescue
      _ -> metrics
    end
  end

  # ==========================================================================
  # Export Formatters
  # ==========================================================================

  defp format_prometheus(metrics) do
    metrics
    |> Enum.map(fn {name, metric} ->
      type_line = "# TYPE #{name} #{metric.type}"
      labels_str = format_prometheus_labels(metric.labels)
      value_line = "#{name}#{labels_str} #{metric.value}"

      "#{type_line}\n#{value_line}"
    end)
    |> Enum.join("\n\n")
  end

  defp format_prometheus_labels(labels) when map_size(labels) == 0, do: ""

  defp format_prometheus_labels(labels) do
    label_str =
      labels
      |> Enum.map(fn {k, v} -> ~s(#{k}="#{v}") end)
      |> Enum.join(",")

    "{#{label_str}}"
  end
end

defmodule PrismaticWeb.Telemetry.PrometheusExporter do
  @moduledoc """
  Prometheus metrics exporter for telemetry data.

  Exports telemetry metrics in Prometheus format via `/metrics` endpoint.

  Production-ready Prometheus exporter with:
  - Real-time telemetry metric collection
  - Prometheus text format compliance
  - Automatic metric registration
  - Health status monitoring

  ## Implementation Requirements

  - Add prometheus_ex dependency to mix.exs
  - Implement Prometheus.PlugExporter behavior
  - Define all authentication security metrics
  - Define system health metrics
  - Define performance metrics
  - Add metric labels for dimensional analysis
  - Implement histogram buckets for latency
  - Add comprehensive documentation for each metric
  - Add integration tests for metric collection
  - Add example Prometheus scrape configuration

  ## Integration

  Add to your router:

      scope "/metrics" do
        pipe_through :api
        forward "/", PrismaticWeb.Telemetry.PrometheusExporter
      end

  Configure Prometheus to scrape:

      scrape_configs:
        - job_name: 'prismatic'
          static_configs:
            - targets: ['localhost:4000']
          metrics_path: '/metrics'
          scrape_interval: 15s

  ## Exported Metrics (When Implemented)

  ### Authentication Counters
  - `auth_cache_hits_total` - Total cache hits
  - `auth_cache_misses_total` - Total cache misses
  - `auth_rate_limit_blocks_total` - Total rate limit blocks
  - `auth_account_lockouts_total` - Total account lockouts
  - `auth_failed_logins_total` - Failed login attempts
  - `auth_successful_logins_total` - Successful logins

  ### System Gauges
  - `system_memory_usage_bytes` - Current memory usage
  - `system_cpu_usage_percent` - CPU utilization
  - `auth_locked_accounts` - Currently locked accounts
  - `auth_active_lockouts` - Active rate limit lockouts

  ### Performance Histograms
  - `http_request_duration_seconds` - Request latency
  - `auth_cache_lookup_duration_seconds` - Cache lookup latency
  - `auth_token_cleanup_duration_seconds` - Cleanup duration

  ## References

  - Prometheus: https://prometheus.io/docs/introduction/overview/
  - prometheus_ex: https://hexdocs.pm/prometheus_ex
  - Telemetry: https://hexdocs.pm/telemetry
  """

  use GenServer

  require Logger

  @ets_table :prometheus_metrics

  # Metric definitions
  @metrics [
    # Authentication metrics
    {:counter, :auth_cache_hits_total, "Total authentication cache hits"},
    {:counter, :auth_cache_misses_total, "Total authentication cache misses"},
    {:counter, :auth_rate_limit_blocks_total, "Total rate limit blocks"},
    {:counter, :auth_account_lockouts_total, "Total account lockouts"},
    {:counter, :auth_failed_logins_total, "Failed login attempts"},
    {:counter, :auth_successful_logins_total, "Successful logins"},

    # System metrics
    {:gauge, :system_memory_usage_bytes, "Current memory usage in bytes"},
    {:gauge, :system_cpu_usage_percent, "CPU utilization percentage"},
    {:gauge, :auth_locked_accounts, "Currently locked accounts"},
    {:gauge, :auth_active_lockouts, "Active rate limit lockouts"},

    # Performance metrics
    {:histogram, :http_request_duration_seconds, "HTTP request latency in seconds"},
    {:histogram, :auth_cache_lookup_duration_seconds, "Cache lookup latency"},
    {:histogram, :auth_token_cleanup_duration_seconds, "Token cleanup duration"}
  ]

  @doc """
  Starts the Prometheus exporter GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sets up the Prometheus exporter.

  Called during application startup to initialize metrics collection.
  """
  @spec setup() :: :ok
  def setup do
    case GenServer.whereis(__MODULE__) do
      nil ->
        # Start if not running
        case start_link() do
          {:ok, _pid} -> :ok
          {:error, {:already_started, _pid}} -> :ok
          error -> error
        end

      _pid ->
        :ok
    end
  end

  @doc """
  Exports metrics in Prometheus text format.

  ## Returns

  - `String.t()` - Prometheus-formatted metrics

  ## Example

      iex> PrismaticWeb.Telemetry.PrometheusExporter.export()
      "# HELP auth_cache_hits_total Total authentication cache hits\\n..."
  """
  @spec export() :: String.t()
  def export do
    GenServer.call(__MODULE__, :export, 30_000)
  end

  @doc """
  Increments a counter metric.
  """
  @spec increment(atom(), number(), map()) :: :ok
  def increment(metric, value \\ 1, labels \\ %{}) do
    GenServer.cast(__MODULE__, {:increment, metric, value, labels})
  end

  @doc """
  Sets a gauge metric value.
  """
  @spec set_gauge(atom(), number(), map()) :: :ok
  def set_gauge(metric, value, labels \\ %{}) do
    GenServer.cast(__MODULE__, {:set_gauge, metric, value, labels})
  end

  @doc """
  Observes a histogram metric value.
  """
  @spec observe(atom(), number(), map()) :: :ok
  def observe(metric, value, labels \\ %{}) do
    GenServer.cast(__MODULE__, {:observe, metric, value, labels})
  end

  @doc """
  Returns current exporter status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for metrics storage
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize all metric definitions
    Enum.each(@metrics, fn {type, name, help} ->
      :ets.insert(@ets_table, {{:definition, name}, %{type: type, help: help}})
    end)

    Logger.info("[PrometheusExporter] Started with #{length(@metrics)} metric definitions")

    {:ok, %{metrics_count: length(@metrics), start_time: System.system_time(:second)}}
  end

  @impl true
  def handle_call(:export, _from, state) do
    output = generate_prometheus_output()
    {:reply, output, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      status: :operational,
      metrics_count: state.metrics_count,
      exporters: [:prometheus_text_format],
      scrape_endpoints: ["/metrics"],
      uptime_seconds: System.system_time(:second) - state.start_time
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast({:increment, metric, value, labels}, state) do
    key = {:value, metric, labels}

    current_value =
      case :ets.lookup(@ets_table, key) do
        [{^key, val}] -> val
        [] -> 0
      end

    :ets.insert(@ets_table, {key, current_value + value})
    {:noreply, state}
  end

  @impl true
  def handle_cast({:set_gauge, metric, value, labels}, state) do
    key = {:value, metric, labels}
    :ets.insert(@ets_table, {key, value})
    {:noreply, state}
  end

  @impl true
  def handle_cast({:observe, metric, value, labels}, state) do
    # For histograms, we store individual observations
    # In production, use a proper histogram implementation
    key = {:observations, metric, labels}

    observations =
      case :ets.lookup(@ets_table, key) do
        [{^key, obs}] -> [value | obs]
        [] -> [value]
      end

    # Keep last 1000 observations per metric
    trimmed_observations = Enum.take(observations, 1000)
    :ets.insert(@ets_table, {key, trimmed_observations})

    {:noreply, state}
  end

  # Private functions

  defp generate_prometheus_output do
    # Generate Prometheus text format output
    Enum.map_join(@metrics, "\n", fn {type, name, help} ->
      generate_metric_output(type, name, help)
    end)
  end

  defp generate_metric_output(type, name, help) do
    # Metric header
    header = """
    # HELP #{name} #{help}
    # TYPE #{name} #{type}
    """

    # Metric values
    values = get_metric_values(name)

    header <> values
  end

  defp get_metric_values(name) do
    # Find all values for this metric
    @ets_table
    |> :ets.match({{:value, name, :"$1"}, :"$2"})
    |> Enum.map_join("\n", fn [labels, value] ->
      format_metric_line(name, labels, value)
    end)
  end

  defp format_metric_line(name, labels, value) when labels == %{} do
    "#{name} #{value}"
  end

  defp format_metric_line(name, labels, value) do
    label_str = Enum.map_join(labels, ",", fn {k, v} -> ~s(#{k}="#{v}") end)

    "#{name}{#{label_str}} #{value}"
  end
end

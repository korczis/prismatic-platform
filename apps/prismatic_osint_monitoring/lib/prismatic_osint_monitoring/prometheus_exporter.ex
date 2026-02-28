defmodule PrismaticOsintMonitoring.PrometheusExporter do
  @moduledoc """
  Prometheus HTTP exporter for OSINT metrics.

  Exposes metrics at `/metrics` endpoint on configurable port (default 9568).
  Compatible with Prometheus scraping and Grafana visualization.

  ## Metrics Format

  Exports metrics in Prometheus text format:
  ```
  # HELP prismatic_osint_investigation_start_count Total number of investigations started
  # TYPE prismatic_osint_investigation_start_count counter
  prismatic_osint_investigation_start_count{source="czech_ares",type="company"} 142

  # HELP prismatic_osint_investigation_duration Investigation duration in milliseconds
  # TYPE prismatic_osint_investigation_duration summary
  prismatic_osint_investigation_duration{source="czech_ares",quantile="0.5"} 245.0
  prismatic_osint_investigation_duration{source="czech_ares",quantile="0.95"} 1200.0
  ```

  ## Configuration

  ```elixir
  config :prismatic_osint_monitoring,
    prometheus_port: 9568,
    prometheus_path: "/metrics"
  ```
  """

  use GenServer

  require Logger

  # Cowboy is used as a dependency, not aliased directly
  # alias Plug.Cowboy

  @default_port 9568
  @default_path "/metrics"

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec port() :: non_neg_integer()
  def port do
    Application.get_env(:prismatic_osint_monitoring, :prometheus_port, @default_port)
  end

  @spec metrics_url() :: String.t()
  def metrics_url do
    "http://localhost:#{port()}#{@default_path}"
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    port = Keyword.get(opts, :port, port())

    Logger.debug("Starting Prometheus exporter on port #{port}")

    # Start Prometheus reporter
    {:ok, _} =
      TelemetryMetricsPrometheus.Core.start_link(
        metrics: PrismaticOsintMonitoring.Telemetry.MetricsRegistry.metrics(),
        port: port,
        name: __MODULE__.Reporter
      )

    Logger.debug("Prometheus metrics available at http://localhost:#{port}/metrics")

    {:ok, %{port: port}}
  end

  @impl true
  def handle_info({:EXIT, _pid, reason}, state) do
    Logger.error("Prometheus exporter crashed: #{inspect(reason)}")
    {:stop, reason, state}
  end

  def handle_info(msg, state) do
    Logger.debug("Unexpected message in PrometheusExporter: #{inspect(msg)}")
    {:noreply, state}
  end
end

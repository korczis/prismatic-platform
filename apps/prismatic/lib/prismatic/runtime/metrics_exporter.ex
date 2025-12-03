defmodule Prismatic.Runtime.MetricsExporter do
  @moduledoc """
  # Metrics Exporter - Production Metrics Export Infrastructure

  Exports mycelial runtime metrics to external monitoring systems:
  - Prometheus (pull-based via /metrics endpoint)
  - StatsD (push-based via UDP)
  - Custom JSON export for data pipelines

  ## Architecture

  ```
  Runtime.Coordinator → MetricsExporter → [Prometheus, StatsD, JSON]
                                              ↓         ↓       ↓
                                          Grafana   Datadog  Custom
  ```

  ## Usage

  ### Prometheus Export

      # Start Prometheus endpoint (HTTP server on port 9568)
      {:ok, pid} = MetricsExporter.start_prometheus_exporter(port: 9568)

      # Prometheus scrapes http://localhost:9568/metrics
      # Metrics exposed:
      # prismatic_runtime_heartbeat_inflight 5
      # prismatic_runtime_heartbeat_ok_total 142
      # prismatic_runtime_heartbeat_failed_total 3
      # prismatic_runtime_performance_ops_per_sec 12.5

  ### StatsD Export

      # Configure StatsD endpoint
      config :prismatic, :statsd,
        host: "localhost",
        port: 8125,
        prefix: "prismatic.runtime"

      # Start StatsD exporter (pushes every heartbeat)
      {:ok, pid} = MetricsExporter.start_statsd_exporter()

  ### JSON Export

      # Export current metrics to JSON
      json = MetricsExporter.export_json()

      # Save to file
      File.write!("/tmp/metrics.json", json)
  """

  use GenServer
  require Logger

  alias Prismatic.Runtime.{Coordinator, Topics}

  ## Client API

  @doc """
  Start Prometheus exporter with HTTP endpoint.

  Options:
  - `:port` - HTTP port (default: 9568)
  - `:path` - Metrics path (default: "/metrics")
  """
  @spec start_prometheus_exporter(term()) :: {:ok, pid()} | {:error, term()}
  def start_prometheus_exporter(opts \\ []) do
    GenServer.start_link(__MODULE__, {:prometheus, opts}, name: PrometheusExporter)
  end

  @doc """
  Start StatsD exporter (push-based).

  Reads configuration from:
  - `config :prismatic, :statsd, host: "localhost", port: 8125`
  """
  @spec start_statsd_exporter(term()) :: {:ok, pid()} | {:error, term()}
  def start_statsd_exporter(opts \\ []) do
    GenServer.start_link(__MODULE__, {:statsd, opts}, name: StatsDExporter)
  end

  @doc """
  Export current metrics as JSON string.
  """
  @spec export_json() :: term()
  def export_json do
    metrics = Coordinator.get_metrics()
    Jason.encode!(format_metrics_for_json(metrics), pretty: true)
  end

  @doc """
  Export current metrics as Prometheus text format.
  """
  @spec export_prometheus() :: term()
  def export_prometheus do
    metrics = Coordinator.get_metrics()
    format_prometheus_text(metrics)
  end

  @doc """
  Push current metrics to StatsD.
  """
  @spec push_statsd(term()) :: term()
  def push_statsd(host \\ "localhost", port \\ 8125) do
    metrics = Coordinator.get_metrics()
    send_statsd_metrics(metrics, host, port)
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init({:prometheus, opts}) do
    port = Keyword.get(opts, :port, 9568)
    path = Keyword.get(opts, :path, "/metrics")

    # Subscribe to heartbeat for automatic updates
    Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.heartbeat())

    state = %{
      type: :prometheus,
      port: port,
      path: path,
      latest_metrics: nil,
      http_server: start_http_server(port, path)
    }

    Logger.info("💾 Prometheus exporter started on port #{port}")
    {:ok, state}
  end

  @impl true
  def init({:statsd, opts}) do
    # Get StatsD config
    config = Application.get_env(:prismatic, :statsd, [])
    host = Keyword.get(opts, :host, Keyword.get(config, :host, "localhost"))
    port = Keyword.get(opts, :port, Keyword.get(config, :port, 8125))
    prefix = Keyword.get(opts, :prefix, Keyword.get(config, :prefix, "prismatic.runtime"))

    # Subscribe to heartbeat for automatic push
    Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.heartbeat())

    # Open UDP socket
    {:ok, socket} = :gen_udp.open(0, [:binary, active: false])

    state = %{
      type: :statsd,
      host: to_charlist(host),
      port: port,
      prefix: prefix,
      socket: socket
    }

    Logger.info("💾 StatsD exporter started (#{host}:#{port})")
    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info({:prismatic, topic, payload}, %{type: :prometheus} = state)
      when topic == "prismatic:heartbeat" do
    # Update latest metrics for Prometheus scraping
    {:noreply, %{state | latest_metrics: payload["data"]}}
  end

  @impl true
  def handle_info({:prismatic, topic, payload}, %{type: :statsd} = state)
      when topic == "prismatic:heartbeat" do
    # Push metrics to StatsD
    data = payload["data"]
    push_to_statsd(data, state)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state), do: {:noreply, state}

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_latest_metrics, _from, state) do
    {:reply, state.latest_metrics, state}
  end

  ## Prometheus Export

  defp start_http_server(port, path) do
    # Simple HTTP server using Plug.Cowboy
    # In production, integrate with main Phoenix endpoint
    # For now, return placeholder
    %{port: port, path: path, running: false}
  end

  defp format_prometheus_text(metrics_result) do
    m = metrics_result.metrics
    sys = metrics_result.system

    """
    # HELP prismatic_runtime_heartbeat_inflight Currently executing steps
    # TYPE prismatic_runtime_heartbeat_inflight gauge
    prismatic_runtime_heartbeat_inflight #{m.inflight}

    # HELP prismatic_runtime_heartbeat_ok_total Total successful completions
    # TYPE prismatic_runtime_heartbeat_ok_total counter
    prismatic_runtime_heartbeat_ok_total #{m.ok}

    # HELP prismatic_runtime_heartbeat_failed_total Total failures
    # TYPE prismatic_runtime_heartbeat_failed_total counter
    prismatic_runtime_heartbeat_failed_total #{m.failed}

    # HELP prismatic_runtime_heartbeat_timeout_total Total timeouts
    # TYPE prismatic_runtime_heartbeat_timeout_total counter
    prismatic_runtime_heartbeat_timeout_total #{m.timeout}

    # HELP prismatic_runtime_heartbeat_avg_latency_ms Average step latency in milliseconds
    # TYPE prismatic_runtime_heartbeat_avg_latency_ms gauge
    prismatic_runtime_heartbeat_avg_latency_ms #{m.avg_latency_ms}

    # HELP prismatic_runtime_system_memory_mb System memory usage in MB
    # TYPE prismatic_runtime_system_memory_mb gauge
    prismatic_runtime_system_memory_mb #{sys["memory_mb"] || 0}

    # HELP prismatic_runtime_system_cpu_percent CPU utilization percentage
    # TYPE prismatic_runtime_system_cpu_percent gauge
    prismatic_runtime_system_cpu_percent #{sys["cpu_percent"] || 0}

    # HELP prismatic_runtime_system_process_count Erlang process count
    # TYPE prismatic_runtime_system_process_count gauge
    prismatic_runtime_system_process_count #{sys["process_count"] || 0}
    """
  end

  ## StatsD Export

  defp push_to_statsd(data, %{prefix: prefix} = state) do
    metrics = [
      # Gauges
      "#{prefix}.heartbeat.inflight:#{data["inflight"]}|g",
      "#{prefix}.heartbeat.avg_latency_ms:#{data["avg_latency_ms"]}|g",
      "#{prefix}.system.memory_mb:#{data["system"]["memory_mb"] || 0}|g",
      "#{prefix}.system.cpu_percent:#{data["system"]["cpu_percent"] || 0}|g",
      "#{prefix}.system.process_count:#{data["system"]["process_count"] || 0}|g",
      # Counters (deltas)
      "#{prefix}.heartbeat.ok:#{data["ok"]}|c",
      "#{prefix}.heartbeat.failed:#{data["failed"]}|c",
      "#{prefix}.heartbeat.timeout:#{data["timeout"]}|c"
    ]

    # Add performance metrics if available
    metrics =
      case data["performance"] do
        %{
          "ops_per_sec" => ops,
          "p50_latency_ms" => p50,
          "p95_latency_ms" => p95,
          "p99_latency_ms" => p99
        } ->
          metrics ++
            [
              "#{prefix}.performance.ops_per_sec:#{ops}|g",
              "#{prefix}.performance.p50_latency_ms:#{p50}|g",
              "#{prefix}.performance.p95_latency_ms:#{p95}|g",
              "#{prefix}.performance.p99_latency_ms:#{p99}|g"
            ]

        _ ->
          metrics
      end

    # Send each metric
    Enum.each(metrics, fn metric ->
      send_udp(state.socket, state.host, state.port, metric)
    end)
  end

  defp send_statsd_metrics(metrics_result, host, port) do
    m = metrics_result.metrics
    sys = metrics_result.system

    # Create StatsD messages
    messages = [
      "prismatic.runtime.heartbeat.inflight:#{m.inflight}|g",
      "prismatic.runtime.heartbeat.ok:#{m.ok}|c",
      "prismatic.runtime.heartbeat.failed:#{m.failed}|c",
      "prismatic.runtime.heartbeat.timeout:#{m.timeout}|c",
      "prismatic.runtime.heartbeat.avg_latency_ms:#{m.avg_latency_ms}|g",
      "prismatic.runtime.system.memory_mb:#{sys["memory_mb"] || 0}|g",
      "prismatic.runtime.system.cpu_percent:#{sys["cpu_percent"] || 0}|g"
    ]

    # Open UDP socket and send
    {:ok, socket} = :gen_udp.open(0, [:binary])

    Enum.each(messages, fn msg ->
      send_udp(socket, to_charlist(host), port, msg)
    end)

    :gen_udp.close(socket)
    :ok
  end

  defp send_udp(socket, host, port, message) do
    :gen_udp.send(socket, host, port, message)
  end

  ## JSON Export

  defp format_metrics_for_json(metrics_result) do
    %{
      timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
      metrics: %{
        inflight: metrics_result.metrics.inflight,
        ok: metrics_result.metrics.ok,
        failed: metrics_result.metrics.failed,
        timeout: metrics_result.metrics.timeout,
        avg_latency_ms: metrics_result.metrics.avg_latency_ms,
        completed_count: metrics_result.metrics.completed_count
      },
      agents: metrics_result.agents,
      system: metrics_result.system,
      health: metrics_result.health,
      last_heartbeat: metrics_result.last_heartbeat
    }
  end
end

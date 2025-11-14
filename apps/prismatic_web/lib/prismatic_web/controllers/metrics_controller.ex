defmodule PrismaticWeb.MetricsController do
  @moduledoc """
  Metrics controller for Prometheus scraping endpoint.

  Provides the `/metrics` endpoint in Prometheus text exposition format
  for monitoring and alerting systems.

  ## Endpoint

  - `GET /metrics` - Returns all telemetry metrics in Prometheus format

  ## Example Response

      # HELP prismatic_storage_vm_memory_total Total memory usage in bytes
      # TYPE prismatic_storage_vm_memory_total gauge
      prismatic_storage_vm_memory_total 45678901 1696420123456
      # HELP prismatic_storage_vm_process_count Number of active processes
      # TYPE prismatic_storage_vm_process_count gauge
      prismatic_storage_vm_process_count 157 1696420123456
      ...

  ## Prometheus Configuration

  Add this to your `prometheus.yml`:

      scrape_configs:
        - job_name: 'prismatic_storage'
          static_configs:
            - targets: ['localhost:4000']
          metrics_path: '/metrics'
          scrape_interval: 15s
  """

  use PrismaticWeb, :controller

  alias PrismaticStorage.Telemetry.PrometheusExporter

  @doc """
  Exports telemetry metrics in Prometheus text format.

  This endpoint is designed to be scraped by Prometheus servers at regular intervals.

  ## Query Parameters

  - `include_help` - Include HELP and TYPE comments (default: true)

  ## Headers

  - Content-Type: text/plain; version=0.0.4; charset=utf-8
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    include_help = Map.get(params, "include_help", "true") == "true"

    metrics = PrometheusExporter.export(include_help: include_help)

    conn
    |> put_resp_content_type(PrometheusExporter.content_type())
    |> send_resp(200, metrics)
  end
end

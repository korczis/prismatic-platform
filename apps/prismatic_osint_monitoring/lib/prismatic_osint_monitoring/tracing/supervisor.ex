defmodule PrismaticOsintMonitoring.Tracing.Supervisor do
  @moduledoc """
  OpenTelemetry distributed tracing supervisor.

  Manages distributed tracing infrastructure for OSINT investigation workflows,
  enabling end-to-end visibility across multiple services and data sources.

  ## Features

  - Automatic span creation for investigations, providers, and sources
  - Context propagation across process boundaries
  - Trace sampling and export to OTLP endpoints
  - Integration with Jaeger, Zipkin, or Cloud Trace backends
  """

  use Supervisor

  require Logger

  @impl true
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Tracing Supervisor")

    children = [
      # OpenTelemetry configuration
      {PrismaticOsintMonitoring.Tracing.Setup, []},

      # Automatic span instrumentation
      PrismaticOsintMonitoring.Tracing.Instrumentation
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end

defmodule PrismaticOsintMonitoring.Tracing.Instrumentation do
  @moduledoc """
  Automatic tracing instrumentation for OSINT operations.

  Attaches telemetry handlers that create OpenTelemetry spans
  for investigations, provider calls, and source queries.
  """

  use GenServer

  require Logger
  require OpenTelemetry.Tracer

  @events [
    [:prismatic, :osint, :investigation, :start],
    [:prismatic, :osint, :investigation, :stop],
    [:prismatic, :osint, :provider, :start],
    [:prismatic, :osint, :provider, :stop],
    [:prismatic, :osint, :source, :search, :start],
    [:prismatic, :osint, :source, :search, :stop]
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.debug("Attaching tracing instrumentation handlers")

    # Attach OpenTelemetry handlers to telemetry events if available
    otel_mod = :opentelemetry_telemetry

    if Code.ensure_loaded?(otel_mod) do
      apply(otel_mod, :setup, [
        @events,
        %{
          # Configure span attributes
          extra_attributes: %{
            "service.name" => "prismatic-osint",
            "service.version" => "1.0.0"
          }
        }
      ])

      Logger.debug("Tracing instrumentation active for #{length(@events)} events")
    else
      Logger.debug("OpenTelemetry telemetry not available - tracing instrumentation disabled")
    end

    {:ok, %{}}
  end
end

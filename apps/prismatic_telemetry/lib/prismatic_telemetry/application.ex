defmodule PrismaticTelemetry.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Telemetry supervisor for metrics collection
      {PrismaticTelemetry.MetricsSupervisor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticTelemetry.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

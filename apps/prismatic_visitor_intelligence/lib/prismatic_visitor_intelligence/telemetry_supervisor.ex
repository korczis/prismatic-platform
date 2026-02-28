defmodule PrismaticVisitorIntelligence.TelemetrySupervisor do
  @moduledoc """
  Supervisor for telemetry handlers and metrics collection.
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Add telemetry handlers here as needed
      # {PrismaticVisitorIntelligence.Telemetry.Handler, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end

defmodule PrismaticTelemetry.MetricsSupervisor do
  @moduledoc """
  Supervisor for telemetry metrics collection processes.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Add metrics collection processes here as needed
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end

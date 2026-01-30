defmodule PrismaticPerimeter.Sandbox.Supervisor do
  @moduledoc """
  Supervisor for sandbox isolation components.

  Manages the lifecycle of:
  - NetworkIsolation GenServer
  - ResourceMonitor GenServer

  Uses :one_for_one strategy - if one component crashes,
  only that component is restarted.
  """

  use Supervisor

  @doc "Starts the sandbox supervisor"
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [
      {PrismaticPerimeter.Sandbox.NetworkIsolation, opts},
      {PrismaticPerimeter.Sandbox.ResourceMonitor, opts}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end

defmodule PrismaticIrPvmWeb.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticIrPvmWebWeb.Telemetry,
      {Phoenix.PubSub, name: PrismaticIrPvmWeb.PubSub},
      PrismaticIrPvmWebWeb.Presence,
      PrismaticIrPvmWebWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: PrismaticIrPvmWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    PrismaticIrPvmWebWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end

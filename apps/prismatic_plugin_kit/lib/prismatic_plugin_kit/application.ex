defmodule PrismaticPluginKit.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Registry, keys: :unique, name: PrismaticPluginKit.Registry},
      {DynamicSupervisor, strategy: :one_for_one, name: PrismaticPluginKit.PluginSupervisor},
      PrismaticPluginKit.Infrastructure.PluginManager
    ]

    opts = [strategy: :one_for_one, name: PrismaticPluginKit.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

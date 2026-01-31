defmodule PrismaticApi.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticApi.Telemetry,
      PrismaticApi.Discovery.Registry,
      PrismaticApi.Types.TypeCache,
      PrismaticApi.Endpoint
    ]

    opts = [strategy: :rest_for_one, name: PrismaticApi.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    PrismaticApi.Endpoint.config_change(changed, removed)
    :ok
  end
end

defmodule PrismaticStorage.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Built-in Registry for storing adapters (renamed to avoid conflict with our GenServer)
      {Registry, keys: :unique, name: PrismaticStorage.AdapterRegistry},
      # Our custom registry GenServer
      PrismaticStorage.Registry
    ]

    # Attach telemetry handlers
    PrismaticStorage.Telemetry.attach_default_handlers()

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticStorage.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

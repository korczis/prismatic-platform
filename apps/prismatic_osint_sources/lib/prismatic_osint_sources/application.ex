defmodule PrismaticOsintSources.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Create ETS tables for adapters
    :ets.new(:justice_sessions, [:set, :public, :named_table])
    :ets.new(:justice_cache, [:set, :public, :named_table])
    :ets.new(:isir_cache, [:set, :public, :named_table])
    :ets.new(:or_cache, [:set, :public, :named_table])

    children = [
      # Starts a worker by calling: PrismaticOsintSources.Worker.start_link(arg)
      # {PrismaticOsintSources.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticOsintSources.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

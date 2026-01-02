defmodule PrismaticOsintCzechLegal.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    children = [
      # Starts a worker by calling: PrismaticOsintCzechLegal.Worker.start_link(arg)
      # {PrismaticOsintCzechLegal.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticOsintCzechLegal.Supervisor]
    Supervisor.start_link(children, opts)
  end
end

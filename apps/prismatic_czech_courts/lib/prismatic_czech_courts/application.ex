defmodule PrismaticCzechCourts.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Initialize rate limiter ETS table
    PrismaticCzechCourts.Clients.ReqClient.init_rate_limiter()

    children = [
      # HTTP connection pool
      {Finch, name: PrismaticCzechCourts.Finch}

      # TODO: Add Oban supervisor for crawlers
      # {Oban, oban_config()}

      # TODO: Add telemetry supervisor
      # PrismaticCzechCourts.Telemetry
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticCzechCourts.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # defp oban_config do
  #   Application.fetch_env!(:prismatic_czech_courts, Oban)
  # end
end

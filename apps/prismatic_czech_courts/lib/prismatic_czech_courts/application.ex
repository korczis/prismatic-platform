defmodule PrismaticCzechCourts.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(term(), term()) :: term()
  def start(_type, _args) do
    # Initialize rate limiter ETS table
    PrismaticCzechCourts.Clients.ReqClient.init_rate_limiter()

    children = [
      # HTTP connection pool
      {Finch, name: PrismaticCzechCourts.Finch},

      # Telemetry metrics collection and monitoring
      PrismaticCzechCourts.Telemetry,

      # Oban background job supervisor for crawlers (PLAT-1222 resolved)
      {Oban, Application.fetch_env!(:prismatic_czech_courts, Oban)}
    ]

    # Attach telemetry handlers for monitoring
    attach_telemetry_handlers()

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticCzechCourts.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp attach_telemetry_handlers do
    # Attach telemetry handler for HTTP requests
    :telemetry.attach_many(
      "prismatic-czech-courts-telemetry",
      [
        [:finch, :request, :stop],
        [:finch, :request, :exception],
        [:prismatic_czech_courts, :client, :request],
        [:prismatic_czech_courts, :rate_limiter, :throttle]
      ],
      &PrismaticCzechCourts.Telemetry.handle_event/4,
      nil
    )
  end
end

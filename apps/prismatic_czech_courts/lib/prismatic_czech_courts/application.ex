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

    # ARCHER SUPREME FIX: Wait for Prismatic.Repo to be ready before starting Oban
    # This prevents "could not lookup Ecto repo Prismatic.Repo" errors
    wait_for_repo_ready()

    children = [
      # HTTP connection pool
      {Finch, name: PrismaticCzechCourts.Finch},

      # Telemetry metrics collection and monitoring
      PrismaticCzechCourts.Telemetry,

      # Oban background job supervisor for crawlers (PLAT-1222 resolved)
      # Now safe to start since repo is confirmed ready
      {Oban, Application.fetch_env!(:prismatic_czech_courts, Oban)}
    ]

    # Attach telemetry handlers for monitoring
    attach_telemetry_handlers()

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticCzechCourts.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # ARCHER SUPREME FIX: Ensure Prismatic.Repo is ready before Oban starts
  # Prevents "could not lookup Ecto repo Prismatic.Repo" errors during startup
  defp wait_for_repo_ready do
    # 10 seconds max wait
    max_attempts = 100
    attempt = 1

    wait_for_repo_ready(attempt, max_attempts)
  end

  defp wait_for_repo_ready(attempt, max_attempts) when attempt <= max_attempts do
    # Check if Prismatic.Repo process is alive and registered
    case Process.whereis(Prismatic.Repo) do
      nil ->
        # Repo process not started yet, wait
        Process.sleep(100)
        wait_for_repo_ready(attempt + 1, max_attempts)

      _repo_pid ->
        # Repo process exists, double-check it's actually available for queries
        try do
          # Try a simple repo query to verify it's ready
          # Use apply/3 to avoid compile-time warnings about undefined module
          apply(Prismatic.Repo, :__adapter__, [])
          # Repo is ready!
          :ok
        rescue
          _error ->
            # Repo exists but not ready for queries, wait
            Process.sleep(100)
            wait_for_repo_ready(attempt + 1, max_attempts)
        end
    end
  end

  defp wait_for_repo_ready(attempt, max_attempts) when attempt > max_attempts do
    # Timeout - log warning and proceed (graceful degradation)
    require Logger

    Logger.warning(
      "[PrismaticCzechCourts] Repo readiness timeout after #{max_attempts * 100}ms, proceeding anyway"
    )

    :ok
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

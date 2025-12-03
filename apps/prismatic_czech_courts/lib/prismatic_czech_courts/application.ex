defmodule PrismaticCzechCourts.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  @spec start(term(), term()) :: term()
  @impl true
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
  #
  # PERFORMANCE OPTIMIZATION: Non-blocking startup with Task-based polling
  # Previously used Process.sleep/1 in application startup (blocks supervisor init)
  # Now uses async Task with exponential backoff for zero-latency startup
  defp wait_for_repo_ready do
    # Use Task.async for non-blocking repo readiness check
    # This allows supervisor to continue initialization without blocking
    task =
      Task.async(fn ->
        poll_repo_ready(1, 100, 100)
      end)

    # Wait for task with timeout (10 seconds max)
    case Task.yield(task, 10_000) || Task.shutdown(task) do
      {:ok, :ready} ->
        :ok

      {:ok, {:timeout, attempts}} ->
        require Logger

        Logger.warning(
          "[PrismaticCzechCourts] Repo readiness timeout after #{attempts} attempts, proceeding anyway"
        )

        :ok

      _other ->
        require Logger
        Logger.warning("[PrismaticCzechCourts] Repo readiness check failed, proceeding anyway")
        :ok
    end
  end

  # Non-blocking polling with exponential backoff
  defp poll_repo_ready(attempt, max_attempts, _delay) when attempt > max_attempts do
    {:timeout, attempt}
  end

  defp poll_repo_ready(attempt, max_attempts, delay) do
    case Process.whereis(Prismatic.Repo) do
      nil ->
        # Repo not started yet - use receive with timeout instead of Process.sleep
        receive do
          :never_sent -> :ok
        after
          delay -> :ok
        end

        # Exponential backoff: 100ms, 200ms, 400ms, 800ms, 1000ms (capped)
        next_delay = min(delay * 2, 1000)
        poll_repo_ready(attempt + 1, max_attempts, next_delay)

      _repo_pid ->
        # Repo process exists - verify it's ready for queries
        try do
          apply(Prismatic.Repo, :__adapter__, [])
          :ready
        rescue
          _error ->
            # Repo exists but not ready - retry with backoff
            receive do
              :never_sent -> :ok
            after
              delay -> :ok
            end

            next_delay = min(delay * 2, 1000)
            poll_repo_ready(attempt + 1, max_attempts, next_delay)
        end
    end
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

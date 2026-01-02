defmodule PrismaticClaude.Tickets.HealthCheckWorker do
  @moduledoc """
  Oban worker for periodic ticket health checks.

  Runs every 6 hours to:
  - Verify ticket states
  - Check for stale tickets
  - Update progress metrics
  - Broadcast health status via Mycelium

  Integrates with Mycelium for system-wide health monitoring.
  """

  use Oban.Worker,
    queue: :tickets,
    priority: 2,
    max_attempts: 3

  require Logger

  alias PrismaticClaude.Tickets.TicketTracker

  @impl Oban.Worker
  @spec perform(Oban.Job.t()) :: term()
  @doc """
  Executes perform.

    iex> PrismaticClaude.Tickets.HealthCheckWorker.perform(%Oban.Job{})
    result

    iex> PrismaticClaude.Tickets.HealthCheckWorker.perform(%Oban.Job{})
    result

    iex> PrismaticClaude.Tickets.HealthCheckWorker.perform(%Oban.Job{})
    result
  """
  def perform(%Oban.Job{args: %{"ticket_tracker_health" => "check"}}) do
    Logger.info("[HealthCheckWorker] Starting ticket health check")

    # Send health check message to TicketTracker
    send(TicketTracker, :health_check)

    :ok
  end

  def perform(_job) do
    {:error, :invalid_args}
  end
end

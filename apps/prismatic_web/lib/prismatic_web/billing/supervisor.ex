defmodule PrismaticWeb.Billing.Supervisor do
  @moduledoc """
  Supervisor for billing subsystem components.

  Manages lifecycle of billing-related processes including:
  - EventIdempotence cache initialization
  - Subscription sync workers
  - Usage metering workers
  - Billing telemetry

  Implements automatic restart strategies for fault tolerance.
  """

  use Supervisor

  require Logger

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    Logger.info("Starting Billing Supervisor")

    children = [
      # EventIdempotence cache initializer
      {Task, fn -> initialize_idempotence_cache() end},

      # Subscription sync worker (checks for trial expirations, payment failures)
      {PrismaticWeb.Billing.SubscriptionSyncWorker, []},

      # Usage metering worker (aggregates usage for billing)
      {PrismaticWeb.Billing.UsageMeteringWorker, []},

      # Billing telemetry reporter
      {PrismaticWeb.Billing.TelemetryReporter, []}
    ]

    # Strategy: :one_for_one - if a child terminates, only restart that child
    # This prevents cascading failures in the billing subsystem
    Supervisor.init(children, strategy: :one_for_one, max_restarts: 10, max_seconds: 60)
  end

  # Private Functions

  defp initialize_idempotence_cache do
    Logger.info("Initializing EventIdempotence cache")

    # Initialize ETS cache (will be populated from database automatically via init/0)
    # Note: init/0 returns :ok, never {:error, _}
    :ok = PrismaticWeb.Billing.EventIdempotence.init()
    Logger.info("EventIdempotence cache initialized successfully")
    :ok
  end
end

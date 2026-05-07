defmodule PrismaticOsintEuInstitutions.Application do
  @moduledoc """
  OTP Application for EU Institutions OSINT intelligence domain.

  Initializes cache tables for all 13 EU institutional sources and
  sets up the supervision tree for domain layer services.

  ## Initialization

  - Creates ETS cache tables for each source adapter
  - Initializes circuit breaker table
  - Sets up telemetry handlers
  - Starts domain layer workers

  ## Supervision Strategy

  `:one_for_one` - Each child process is independent and will be restarted
  individually if it crashes without affecting other processes.
  """

  use Application

  alias PrismaticOsintEuInstitutions.Adapters.EU.{
    Commission,
    ECJ,
    EurLex,
    Eurostat,
    Parliament,
    TED
  }

  require Logger

  @impl true
  @spec start(atom(), list()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    Logger.info("Starting PrismaticOsintEuInstitutions Application")

    # Initialize ETS tables for all adapters
    init_adapter_caches()

    # Initialize circuit breaker table
    init_circuit_breaker_table()

    children = [
      # Future: Add domain layer workers here
      # {PrismaticOsintEuInstitutions.Workers.PolicyMonitor, []},
      # {PrismaticOsintEuInstitutions.Workers.ComplianceTracker, []},
    ]

    opts = [strategy: :one_for_one, name: PrismaticOsintEuInstitutions.Supervisor]

    result = Supervisor.start_link(children, opts)

    Logger.info("PrismaticOsintEuInstitutions Application started successfully")

    result
  end

  ## ============================================================================
  ## Private Functions - Cache Initialization
  ## ============================================================================

  defp init_adapter_caches do
    Logger.info("Initializing ETS cache tables for EU institutional adapters")

    # Initialize cache for each adapter
    Commission.init_cache()
    EurLex.init_cache()
    Parliament.init_cache()
    TED.init_cache()
    Eurostat.init_cache()
    ECJ.init_cache()

    # Note: Remaining 7 adapters (CourtOfAuditors, Ombudsman, EDPS,
    # TransparencyRegister, Agencies, ECB, EEAS) don't use caching currently
    # but can be added here when needed

    Logger.info("All EU institutional adapter caches initialized")

    :ok
  end

  defp init_circuit_breaker_table do
    case :ets.info(:circuit_breakers) do
      :undefined ->
        :ets.new(:circuit_breakers, [
          :named_table,
          :set,
          :public,
          read_concurrency: true,
          write_concurrency: true
        ])

        Logger.info("Circuit breaker table initialized")

      _ ->
        Logger.debug("Circuit breaker table already exists")
    end

    :ok
  end
end

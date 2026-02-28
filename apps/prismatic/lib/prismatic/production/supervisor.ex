defmodule Prismatic.Production.Supervisor do
  @moduledoc """
  Production pipeline supervisor.

  Supervises all production-ready infrastructure components:
  - APM (Application Performance Monitoring)
  - Health Checks with Circuit Breakers
  - Structured Logging (configuration only, not supervised)

  ## Supervision Strategy

  Uses `:one_for_one` strategy - each child process is independent.
  If one crashes, only that process restarts.

  ## Children

  1. **APM** - Metrics collection and alerting
  2. **HealthChecks** - Component health monitoring and circuit breakers

  ## Usage

      # Started automatically with application
      # Or manually:
      {:ok, pid} = Prismatic.Production.Supervisor.start_link([])

  @vsn "1.0.0"
  """

  use Supervisor
  require Logger

  @doc """
  Starts the production pipeline supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # APM - Application Performance Monitoring
      {Prismatic.Production.APM, []},

      # Health Checks - Component monitoring with circuit breakers
      {Prismatic.Production.HealthChecks, []}
    ]

    Logger.info("Starting production pipeline supervisor with #{length(children)} children")

    Supervisor.init(children, strategy: :one_for_one)
  end
end

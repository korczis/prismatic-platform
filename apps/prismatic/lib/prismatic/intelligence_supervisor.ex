defmodule Prismatic.IntelligenceSupervisor do
  @moduledoc """
  Supervision tree for the real-time intelligence subsystem.

  Manages all components related to intelligence generation and broadcasting:
  - Circuit breaker registry for fault tolerance
  - Real-time intelligence generator
  - Intelligence worker processes (future)

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one child crashes, only that child is restarted.
  This provides isolation between components while maintaining overall system stability.

  ## Restart Strategy

  - Max restarts: 5
  - Max seconds: 60
  - This prevents restart loops while allowing recovery from transient failures

  ## Children

  1. **Circuit Breaker Registry** - Registry for circuit breaker processes
  2. **Circuit Breakers** - Fault tolerance for external service calls:
     - blackboard_service
     - health_monitor_service
     - application_registry_service
     - telemetry_aggregator_service
  3. **RealtimeIntelligenceGenerator** - Main intelligence broadcasting GenServer
  """

  use Supervisor
  require Logger

  @doc """
  Starts the intelligence supervision tree.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("[IntelligenceSupervisor] Starting intelligence subsystem")

    children = [
      # Circuit Breaker Registry - allows multiple named circuit breakers
      {Registry, keys: :unique, name: Prismatic.CircuitBreakerRegistry},

      # Circuit Breakers for external services
      circuit_breaker_spec(:blackboard_service,
        failure_threshold: 5,
        recovery_timeout: 30_000,
        success_threshold: 3
      ),
      circuit_breaker_spec(:health_monitor_service,
        failure_threshold: 3,
        recovery_timeout: 15_000,
        success_threshold: 2
      ),
      circuit_breaker_spec(:application_registry_service,
        failure_threshold: 3,
        recovery_timeout: 15_000,
        success_threshold: 2
      ),
      circuit_breaker_spec(:telemetry_aggregator_service,
        failure_threshold: 3,
        recovery_timeout: 10_000,
        success_threshold: 2
      ),
      circuit_breaker_spec(:mcp_exec_service,
        failure_threshold: 5,
        recovery_timeout: 20_000,
        success_threshold: 3
      ),

      # Main intelligence generator
      {Prismatic.RealtimeIntelligenceGenerator, []}
    ]

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 5, max_seconds: 60)
  end

  # Private Functions

  defp circuit_breaker_spec(service_name, opts) do
    %{
      id: {:circuit_breaker, service_name},
      start: {Prismatic.CircuitBreaker, :start_link, [service_name, opts]},
      restart: :permanent,
      shutdown: 5000,
      type: :worker
    }
  end

  @doc """
  Gets the status of all circuit breakers in the supervision tree.
  """
  @spec circuit_breaker_status() :: term()
  def circuit_breaker_status do
    services = [
      :blackboard_service,
      :health_monitor_service,
      :application_registry_service,
      :telemetry_aggregator_service,
      :mcp_exec_service
    ]

    Enum.map(services, fn service ->
      case Prismatic.CircuitBreaker.stats(service) do
        stats when is_map(stats) ->
          {service, stats}

        _ ->
          {service, %{status: :unknown, error: "Failed to get stats"}}
      end
    end)
    |> Enum.into(%{})
  end

  @doc """
  Resets all circuit breakers to closed state.

  Useful for manual recovery or testing.
  """
  @spec reset_all_circuit_breakers() :: term()
  def reset_all_circuit_breakers do
    services = [
      :blackboard_service,
      :health_monitor_service,
      :application_registry_service,
      :telemetry_aggregator_service,
      :mcp_exec_service
    ]

    Enum.each(services, fn service ->
      try do
        Prismatic.CircuitBreaker.reset(service)
        Logger.info("[IntelligenceSupervisor] Reset circuit breaker: #{service}")
      rescue
        e ->
          Logger.error("[IntelligenceSupervisor] Failed to reset #{service}: #{inspect(e)}")
      end
    end)

    :ok
  end
end

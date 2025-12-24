defmodule Prismatic.VisitorIntelligence.Broadway.CircuitBreakerSupervisor do
  @moduledoc """
  Supervisor for HAWKEYE circuit breaker processes.

  Manages circuit breakers for all enrichment services with:
  - Automatic restart on failure
  - Registry for process discovery
  - Configurable service settings
  - Health monitoring integration
  """

  use Supervisor
  require Logger

  alias Prismatic.VisitorIntelligence.Broadway.CircuitBreakerServer

  @doc """
  Starts the circuit breaker supervisor.
  """
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl Supervisor
  def init(_init_arg) do
    Logger.info("Starting HAWKEYE Circuit Breaker Supervisor")

    # Get circuit breaker configuration from application config
    config = get_circuit_breaker_config()

    children = [
      # Registry for circuit breaker processes
      {Registry, keys: :unique, name: Prismatic.VisitorIntelligence.CircuitBreakerRegistry},

      # Circuit breaker for IP-API.com service (production enrichment)
      Supervisor.child_spec({CircuitBreakerServer, service: :ip_api, config: config[:ip_api] || default_config(:ip_api)}, id: :circuit_breaker_ip_api),

      # Circuit breaker for MaxMind service
      Supervisor.child_spec({CircuitBreakerServer, service: :maxmind, config: config[:maxmind] || default_config(:maxmind)}, id: :circuit_breaker_maxmind),

      # Circuit breaker for Clearbit (future use)
      Supervisor.child_spec({CircuitBreakerServer, service: :clearbit, config: config[:clearbit] || default_config(:clearbit)}, id: :circuit_breaker_clearbit),

      # Circuit breaker for Apollo (future use)
      Supervisor.child_spec({CircuitBreakerServer, service: :apollo, config: config[:apollo] || default_config(:apollo)}, id: :circuit_breaker_apollo),

      # Circuit breaker for RB2B (future use)
      Supervisor.child_spec({CircuitBreakerServer, service: :rb2b, config: config[:rb2b] || default_config(:rb2b)}, id: :circuit_breaker_rb2b)
    ]

    # Restart strategy: :one_for_one - if a circuit breaker crashes, only restart that one
    Supervisor.init(children, strategy: :one_for_one, max_restarts: 10, max_seconds: 60)
  end

  @doc """
  Gets the health status of all circuit breakers.
  """
  def health_check do
    services = [:ip_api, :maxmind, :clearbit, :apollo, :rb2b]

    health_data = Enum.map(services, fn service ->
      case CircuitBreakerServer.health_check(service) do
        {:ok, health} -> {service, health}
        {:error, reason} -> {service, %{healthy: false, error: reason}}
      end
    end)

    overall_healthy = Enum.all?(health_data, fn {_service, health} ->
      Map.get(health, :healthy, false)
    end)

    %{
      overall_healthy: overall_healthy,
      services: Map.new(health_data),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Resets all circuit breakers to closed state.
  """
  def reset_all do
    services = [:ip_api, :maxmind, :clearbit, :apollo, :rb2b]

    results = Enum.map(services, fn service ->
      case CircuitBreakerServer.reset(service) do
        :ok -> {service, :reset}
        error -> {service, error}
      end
    end)

    Logger.info("Reset all circuit breakers: #{inspect(results)}")
    {:ok, results}
  end

  @doc """
  Gets the status of all circuit breakers.
  """
  def get_all_status do
    services = [:ip_api, :maxmind, :clearbit, :apollo, :rb2b]

    Enum.map(services, fn service ->
      case CircuitBreakerServer.get_status(service) do
        {:ok, status} -> {service, status}
        error -> {service, error}
      end
    end)
    |> Map.new()
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_circuit_breaker_config do
    Application.get_env(:prismatic, :visitor_intelligence_circuit_breakers, %{})
  end

  defp default_config(:ip_api) do
    %{
      # IP-API.com specific settings
      threshold: 10,          # Higher threshold for production service
      timeout: 30_000,        # 30 seconds reset timeout
      half_open_requests: 5,  # More test requests in half-open
      success_threshold: 3    # Need 3 successes to close
    }
  end

  defp default_config(:maxmind) do
    %{
      # MaxMind is local/cached, should be more reliable
      threshold: 15,          # Higher threshold since local lookups
      timeout: 15_000,        # 15 seconds reset timeout
      half_open_requests: 3,  # Fewer test requests needed
      success_threshold: 2    # Need 2 successes to close
    }
  end

  defp default_config(:clearbit) do
    %{
      # Clearbit is more expensive, be more conservative
      threshold: 5,
      timeout: 60_000,        # 1 minute reset
      half_open_requests: 3,
      success_threshold: 2
    }
  end

  defp default_config(:apollo) do
    %{
      # Apollo API settings
      threshold: 5,
      timeout: 60_000,
      half_open_requests: 3,
      success_threshold: 2
    }
  end

  defp default_config(:rb2b) do
    %{
      # RB2B has higher volume, more lenient
      threshold: 15,
      timeout: 30_000,
      half_open_requests: 5,
      success_threshold: 3
    }
  end
end
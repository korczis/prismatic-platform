defmodule PrismaticPatterns.CircuitBreakers.Supervisor do
  @moduledoc """
  Supervisor for circuit breakers used in defensive service calls.

  Manages circuit breaker processes for external services to prevent
  cascading failures and implement automatic recovery.
  """

  use Supervisor

  require Logger

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Circuit breakers for different service types
      {DynamicSupervisor, name: :circuit_breaker_dynamic_supervisor, strategy: :one_for_one}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Starts a circuit breaker for a specific service.
  """
  def start_circuit_breaker(service_name, opts \\ []) do
    child_spec = {
      PrismaticPatterns.CircuitBreaker,
      [name: service_name] ++ opts
    }

    DynamicSupervisor.start_child(:circuit_breaker_dynamic_supervisor, child_spec)
  end

  @doc """
  Stops a circuit breaker for a specific service.
  """
  def stop_circuit_breaker(service_name) do
    case Process.whereis(service_name) do
      nil -> {:error, :not_running}
      pid -> DynamicSupervisor.terminate_child(:circuit_breaker_dynamic_supervisor, pid)
    end
  end
end

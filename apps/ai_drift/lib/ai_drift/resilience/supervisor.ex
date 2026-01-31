defmodule AiDrift.Resilience.Supervisor do
  @moduledoc """
  Supervisor for resilience components including circuit breakers.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Registry for circuit breakers
      {Registry, keys: :unique, name: AiDrift.CircuitBreakerRegistry},

      # Circuit breakers for external dependencies
      Supervisor.child_spec(
        {AiDrift.Resilience.CircuitBreaker,
         name: :webhook_delivery,
         failure_threshold: 5,
         reset_timeout: 60_000,
         half_open_requests: 3},
        id: :circuit_breaker_webhook
      ),

      Supervisor.child_spec(
        {AiDrift.Resilience.CircuitBreaker,
         name: :external_api,
         failure_threshold: 3,
         reset_timeout: 30_000,
         half_open_requests: 2},
        id: :circuit_breaker_api
      ),

      Supervisor.child_spec(
        {AiDrift.Resilience.CircuitBreaker,
         name: :database_write,
         failure_threshold: 10,
         reset_timeout: 10_000,
         half_open_requests: 5},
        id: :circuit_breaker_database
      )
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
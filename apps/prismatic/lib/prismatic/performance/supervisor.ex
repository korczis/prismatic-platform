defmodule Prismatic.Performance.Supervisor do
  @moduledoc """
  Supervisor for performance pattern infrastructure.

  Manages registries and shared resources for:
  - Circuit breakers
  - Rate limiters
  - Async queues
  """

  use Supervisor

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Registries for pattern instances
      {Registry,
       keys: :unique, name: Prismatic.Performance.CircuitBreakerRegistry},
      {Registry,
       keys: :unique, name: Prismatic.Performance.RateLimiterRegistry},
      {Registry,
       keys: :unique, name: Prismatic.Performance.AsyncQueueRegistry}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end

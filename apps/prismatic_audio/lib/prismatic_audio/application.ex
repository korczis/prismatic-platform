defmodule PrismaticAudio.Application do
  @moduledoc false

  use Application

  @impl true
  @spec start(term(), term()) :: term()
  @doc """
  Executes start.

iex> PrismaticAudio.Application.start(arg_1, arg_1)
    result

iex> PrismaticAudio.Application.start(arg_2, arg_2)
    result

iex> PrismaticAudio.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    # Store application start time for uptime tracking
    :application.set_env(:prismatic_audio, :started_at, System.monotonic_time(:millisecond))

    # Get provider configuration
    providers = Application.get_env(:prismatic_audio, :providers, [])

    children = [
      # Telemetry supervisor for metrics
      PrismaticAudio.Telemetry,

      # Registry for circuit breakers
      {Registry, keys: :unique, name: PrismaticAudio.STT.Registry},

      # Registry for sessions
      {Registry, keys: :unique, name: PrismaticAudio.Session.Registry},

      # Circuit breakers for each provider
      {DynamicSupervisor,
       name: PrismaticAudio.STT.CircuitBreakerSupervisor, strategy: :one_for_one},

      # Session supervisor
      {DynamicSupervisor, name: PrismaticAudio.Session.Supervisor, strategy: :one_for_one},

      # STT Router
      {PrismaticAudio.STT.Router, providers: providers, policy: :latency}
    ]

    opts = [strategy: :one_for_one, name: PrismaticAudio.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, _pid} = result ->
        # Start circuit breakers for each provider
        start_circuit_breakers(providers)
        result

      error ->
        error
    end
  end

  defp start_circuit_breakers(providers) do
    Enum.each(providers, fn provider ->
      spec = {PrismaticAudio.STT.CircuitBreaker, provider: provider}
      DynamicSupervisor.start_child(PrismaticAudio.STT.CircuitBreakerSupervisor, spec)
    end)
  end
end

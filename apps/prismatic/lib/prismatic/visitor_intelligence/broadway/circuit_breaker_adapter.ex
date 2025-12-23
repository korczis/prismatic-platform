defmodule Prismatic.VisitorIntelligence.Broadway.CircuitBreakerAdapter do
  @moduledoc """
  Adapter module to bridge between the existing CircuitBreaker interface
  and the new GenServer-based CircuitBreakerServer.

  This allows backward compatibility with existing code while providing
  production-grade circuit breaker functionality.
  """

  alias Prismatic.VisitorIntelligence.Broadway.CircuitBreakerServer

  @doc """
  Executes a function through the circuit breaker.

  This adapter method converts the old CircuitBreaker.call interface
  to work with the GenServer-based implementation.

  ## Parameters
    - breaker: Can be either an atom (service name) or the old breaker struct
    - fun: The function to execute

  ## Returns
    - {:ok, result} on success
    - {:error, :circuit_open} when circuit is open
    - {:error, reason} on failure
  """
  def call(breaker, fun) when is_atom(breaker) do
    # Direct service name, use GenServer
    CircuitBreakerServer.call(breaker, fun)
  end

  def call(%{name: service}, fun) when is_atom(service) do
    # Old breaker struct with service name, use GenServer
    CircuitBreakerServer.call(service, fun)
  end

  def call(_breaker, fun) do
    # Fallback for testing or unknown formats
    # Execute directly without circuit breaker protection
    try do
      result = fun.()
      {:ok, result}
    rescue
      exception ->
        {:error, exception}
    end
  end

  @doc """
  Creates a circuit breaker reference for backward compatibility.

  Returns a map that mimics the old CircuitBreaker struct format
  but delegates to the GenServer implementation.
  """
  def new(service, opts \\ []) do
    %{
      name: service,
      threshold: opts[:threshold] || 5,
      timeout: opts[:timeout] || 60_000
    }
  end

  @doc """
  Gets the current status of a circuit breaker.
  """
  def get_status(service) when is_atom(service) do
    CircuitBreakerServer.get_status(service)
  end

  def get_status(%{name: service}) do
    CircuitBreakerServer.get_status(service)
  end

  @doc """
  Resets a circuit breaker to closed state.
  """
  def reset(service) when is_atom(service) do
    CircuitBreakerServer.reset(service)
  end

  def reset(%{name: service}) do
    CircuitBreakerServer.reset(service)
  end
end
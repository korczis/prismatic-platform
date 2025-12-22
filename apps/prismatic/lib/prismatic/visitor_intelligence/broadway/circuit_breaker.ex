defmodule Prismatic.VisitorIntelligence.Broadway.CircuitBreaker do
  @moduledoc """
  Circuit breaker implementation for external service calls.

  States:
  - :closed - Normal operation, requests pass through
  - :open - Service is failing, requests are blocked
  - :half_open - Testing if service has recovered
  """

  require Logger

  defstruct [
    :name,
    :status,
    :failure_count,
    :success_count,
    :threshold,
    :timeout,
    :last_failure,
    :reset_at
  ]

  @type t :: %__MODULE__{
    name: atom(),
    status: :closed | :open | :half_open,
    failure_count: non_neg_integer(),
    success_count: non_neg_integer(),
    threshold: pos_integer(),
    timeout: pos_integer(),
    last_failure: DateTime.t() | nil,
    reset_at: DateTime.t() | nil
  }

  @doc """
  Creates a new circuit breaker.

  ## Options
    - :threshold - Number of failures before opening (default: 5)
    - :timeout - Time in milliseconds before attempting reset (default: 60_000)
  """
  def new(name, opts \\ []) do
    %__MODULE__{
      name: name,
      status: :closed,
      failure_count: 0,
      success_count: 0,
      threshold: opts[:threshold] || 5,
      timeout: opts[:timeout] || 60_000,
      last_failure: nil,
      reset_at: nil
    }
  end

  @doc """
  Executes a function through the circuit breaker.
  """
  def call(%__MODULE__{status: :open, reset_at: reset_at} = breaker, fun) do
    if DateTime.compare(DateTime.utc_now(), reset_at) == :gt do
      # Timeout expired, try half-open
      call(%{breaker | status: :half_open}, fun)
    else
      Logger.debug("Circuit breaker #{breaker.name} is open")
      {:error, :circuit_open}
    end
  end

  def call(%__MODULE__{status: status} = breaker, fun) when status in [:closed, :half_open] do
    try do
      result = fun.()

      # Success - update breaker state
      new_breaker = on_success(breaker)

      {:ok, result, new_breaker}
    rescue
      exception ->
        # Failure - update breaker state
        new_breaker = on_failure(breaker)

        Logger.warning("Circuit breaker #{breaker.name} caught exception: #{inspect(exception)}")

        {:error, exception, new_breaker}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp on_success(%{status: :half_open} = breaker) do
    # Service recovered, close the circuit
    Logger.info("Circuit breaker #{breaker.name} closing after successful test")

    %{breaker |
      status: :closed,
      failure_count: 0,
      success_count: breaker.success_count + 1,
      last_failure: nil,
      reset_at: nil
    }
  end

  defp on_success(breaker) do
    # Normal success in closed state
    %{breaker |
      success_count: breaker.success_count + 1
    }
  end

  defp on_failure(%{failure_count: count, threshold: threshold} = breaker)
       when count + 1 >= threshold do
    # Threshold reached, open the circuit
    now = DateTime.utc_now()
    reset_at = DateTime.add(now, breaker.timeout, :millisecond)

    Logger.warning("Circuit breaker #{breaker.name} opening after #{count + 1} failures")

    %{breaker |
      status: :open,
      failure_count: count + 1,
      last_failure: now,
      reset_at: reset_at
    }
  end

  defp on_failure(breaker) do
    # Increment failure count
    %{breaker |
      failure_count: breaker.failure_count + 1,
      last_failure: DateTime.utc_now()
    }
  end
end
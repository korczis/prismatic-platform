defmodule PrismaticWeb.LLM.CircuitBreaker do
  @moduledoc """
  Circuit breaker for provider health checks.

  Implements the circuit breaker pattern to prevent repeated checks to failing
  providers, reducing resource waste and improving system stability.

  ## States

  - `:closed` (normal) - Provider is healthy, check every interval
  - `:open` (failing) - Provider is unhealthy, skip checks with exponential backoff
  - `:half_open` (testing) - Single probe check to test recovery

  ## State Transitions

      :closed --[failures >= threshold]--> :open
      :open --[backoff elapsed]--> :half_open
      :half_open --[success]--> :closed
      :half_open --[failure]--> :open

  ## Usage

      cb = CircuitBreaker.new("ollama")

      if CircuitBreaker.should_check?(cb) do
        case check_provider() do
          {:ok, _} -> CircuitBreaker.record_success(cb)
          {:error, _} -> CircuitBreaker.record_failure(cb)
        end
      end
  """

  require Logger

  defstruct [
    :provider_name,
    :state,
    :failure_count,
    :last_failure_time,
    :next_attempt_time,
    :success_count
  ]

  @type t :: %__MODULE__{
          provider_name: String.t(),
          state: :closed | :open | :half_open,
          failure_count: non_neg_integer(),
          last_failure_time: DateTime.t() | nil,
          next_attempt_time: DateTime.t() | nil,
          success_count: non_neg_integer()
        }

  @failure_threshold 3
  @half_open_success_threshold 2
  @max_backoff to_timeout(minute: 5)

  @doc """
  Creates a new circuit breaker for the given provider.

  ## Examples

      iex> cb = CircuitBreaker.new("ollama")
      iex> cb.state
      :closed
      iex> cb.failure_count
      0
  """
  @spec new(String.t()) :: t()
  def new(provider_name) do
    %__MODULE__{
      provider_name: provider_name,
      state: :closed,
      failure_count: 0,
      last_failure_time: nil,
      next_attempt_time: nil,
      success_count: 0
    }
  end

  @doc """
  Checks if the provider should be health-checked based on circuit breaker state.

  ## Examples

      iex> cb = CircuitBreaker.new("ollama")
      iex> CircuitBreaker.should_check?(cb)
      true

      iex> cb = %{CircuitBreaker.new("ollama") | state: :open}
      iex> CircuitBreaker.should_check?(cb)
      false
  """
  @spec should_check?(t()) :: boolean()
  def should_check?(%__MODULE__{state: :closed}), do: true
  def should_check?(%__MODULE__{state: :half_open}), do: true

  def should_check?(%__MODULE__{state: :open, next_attempt_time: next_time}) do
    DateTime.utc_now()
    |> DateTime.truncate(:second)
    |> DateTime.compare(next_time)
    |> case do
      comp when comp in [:gt, :eq] -> true
      _ -> false
    end
  end

  @doc """
  Records a successful provider check.

  - In `:closed` state: No-op
  - In `:half_open` state: Increment success count, transition to `:closed` if threshold met
  - In `:open` state: Transition to `:half_open`

  ## Examples

      iex> cb = CircuitBreaker.new("ollama")
      iex> cb = CircuitBreaker.record_success(cb)
      iex> cb.state
      :closed
  """
  @spec record_success(t()) :: t()
  def record_success(%__MODULE__{state: :closed} = cb), do: cb

  def record_success(%__MODULE__{state: :half_open, success_count: count} = cb) do
    new_count = count + 1

    if new_count >= @half_open_success_threshold do
      Logger.info("Circuit breaker transitioning to :closed (recovered)",
        provider: cb.provider_name,
        success_count: new_count
      )

      %{cb | state: :closed, failure_count: 0, success_count: 0}
    else
      Logger.debug("Circuit breaker success in :half_open",
        provider: cb.provider_name,
        success_count: new_count,
        threshold: @half_open_success_threshold
      )

      %{cb | success_count: new_count}
    end
  end

  @spec record_success(term()) :: term()
  def record_success(%__MODULE__{state: :open} = cb) do
    Logger.info("Circuit breaker transitioning to :half_open (first success)",
      provider: cb.provider_name
    )

    %{cb | state: :half_open, success_count: 1, failure_count: 0}
  end

  @doc """
  Records a failed provider check.

  Increments failure count and transitions to `:open` if threshold exceeded.
  Calculates exponential backoff for next attempt.

  ## Examples

      iex> cb = CircuitBreaker.new("ollama")
      iex> cb = CircuitBreaker.record_failure(cb)
      iex> cb.failure_count
      1
      iex> cb.state
      :closed

      iex> cb = CircuitBreaker.record_failure(cb)
      iex> cb = CircuitBreaker.record_failure(cb)
      iex> cb.state
      :open
  """
  @spec record_failure(t()) :: t()
  def record_failure(%__MODULE__{failure_count: count} = cb) do
    new_count = count + 1
    now = DateTime.truncate(DateTime.utc_now(), :second)

    new_state =
      if new_count >= @failure_threshold do
        Logger.debug("Circuit breaker transitioning to :open",
          provider: cb.provider_name,
          failure_count: new_count
        )

        :open
      else
        cb.state
      end

    backoff = calculate_backoff(new_count)
    next_attempt = DateTime.add(now, backoff, :millisecond)

    Logger.debug("Circuit breaker recorded failure",
      provider: cb.provider_name,
      failure_count: new_count,
      state: new_state,
      backoff_ms: backoff
    )

    %{
      cb
      | state: new_state,
        failure_count: new_count,
        last_failure_time: now,
        next_attempt_time: next_attempt,
        success_count: 0
    }
  end

  @doc """
  Gets current state of the circuit breaker.

  ## Examples

      iex> cb = CircuitBreaker.new("ollama")
      iex> CircuitBreaker.state(cb)
      :closed
  """
  @spec state(t()) :: :closed | :open | :half_open
  def state(%__MODULE__{state: state}), do: state

  @doc """
  Checks if the circuit breaker is healthy (closed state).

  ## Examples

      iex> cb = CircuitBreaker.new("ollama")
      iex> CircuitBreaker.healthy?(cb)
      true
  """
  @spec healthy?(t()) :: boolean()
  def healthy?(%__MODULE__{state: :closed}), do: true
  def healthy?(%__MODULE__{}), do: false

  # Private Functions

  @spec calculate_backoff(non_neg_integer()) :: non_neg_integer()
  defp calculate_backoff(failure_count) do
    # Exponential backoff: 2^n seconds, capped at max_backoff
    # Example: 2s, 4s, 8s, 16s, 32s, ... up to 5 minutes
    base_backoff = :math.pow(2, failure_count) * 1000
    capped_backoff = min(round(base_backoff), @max_backoff)

    # Add jitter to prevent thundering herd
    # credo:disable-for-next-line Credo.Check.Warning.RandInProduction
    # Why: Anti-thundering-herd jitter REQUIRES non-determinism. Seeded RNG defeats the purpose.
    jitter = :rand.uniform(div(capped_backoff, 4))
    capped_backoff + jitter
  end
end

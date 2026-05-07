defmodule PrismaticResilience.Retry do
  @moduledoc """
  Retry execution with configurable backoff strategies.

  Supports exponential backoff with jitter, linear backoff, and constant delay.
  Integrates with telemetry for observability.

  ## Options

    * `:max_attempts` - Maximum number of attempts (including first). Default: 3.
    * `:backoff` - Strategy: `:exponential` (default), `:linear`, `:constant`.
    * `:base_delay` - Base delay in ms. Default: 100.
    * `:max_delay` - Maximum delay cap in ms. Default: 30_000.
    * `:jitter` - Add randomized jitter. Default: true.
    * `:retryable` - Function `(reason -> boolean)` to decide if error is retryable.
      Default: all errors are retryable.

  ## Usage

      PrismaticResilience.Retry.with_retry(
        fn -> flaky_operation() end,
        max_attempts: 3,
        backoff: :exponential,
        base_delay: 100
      )
  """

  require Logger

  @default_max_attempts 3
  @default_base_delay 100
  @default_max_delay 30_000

  @doc """
  Execute a function with automatic retry on failure.

  Returns `{:ok, result}` on success or `{:error, reason}` after exhausting
  all attempts.
  """
  @spec with_retry((-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def with_retry(fun, opts \\ []) do
    max_attempts = Keyword.get(opts, :max_attempts, @default_max_attempts)
    backoff = Keyword.get(opts, :backoff, :exponential)
    base_delay = Keyword.get(opts, :base_delay, @default_base_delay)
    max_delay = Keyword.get(opts, :max_delay, @default_max_delay)
    jitter = Keyword.get(opts, :jitter, true)
    retryable = Keyword.get(opts, :retryable, fn _reason -> true end)

    config = %{
      max_attempts: max_attempts,
      backoff: backoff,
      base_delay: base_delay,
      max_delay: max_delay,
      jitter: jitter,
      retryable: retryable
    }

    emit_telemetry(:start, %{max_attempts: max_attempts, backoff: backoff})
    do_retry(fun, config, 1)
  end

  # Private Functions

  defp do_retry(fun, config, attempt) do
    case safe_call(fun) do
      {:ok, result} ->
        emit_telemetry(:success, %{attempt: attempt})
        {:ok, result}

      {:error, reason} ->
        if attempt >= config.max_attempts or not config.retryable.(reason) do
          emit_telemetry(:exhausted, %{attempt: attempt, reason: inspect(reason)})
          {:error, reason}
        else
          delay = calculate_delay(config, attempt)
          emit_telemetry(:retry, %{attempt: attempt, delay: delay, reason: inspect(reason)})

          receive do
          after
            delay -> :ok
          end

          do_retry(fun, config, attempt + 1)
        end
    end
  end

  defp safe_call(fun) do
    case fun.() do
      {:ok, _} = result -> result
      {:error, _} = result -> result
      :ok -> {:ok, :ok}
      :error -> {:error, :error}
      other -> {:ok, other}
    end
  rescue
    e -> {:error, e}
  catch
    :exit, reason -> {:error, {:exit, reason}}
    kind, reason -> {:error, {kind, reason}}
  end

  @doc """
  Calculate delay for a given attempt number and config.
  """
  @spec calculate_delay(map(), pos_integer()) :: non_neg_integer()
  def calculate_delay(config, attempt) do
    base =
      case config.backoff do
        :exponential ->
          config.base_delay * Integer.pow(2, attempt - 1)

        :linear ->
          config.base_delay * attempt

        :constant ->
          config.base_delay
      end

    capped = min(base, config.max_delay)

    if config.jitter do
      add_jitter(capped)
    else
      capped
    end
  end

  defp add_jitter(delay) do
    # Full jitter: random value between 0 and delay.
    # ZERO/non-determinism doctrine: jitter MUST be non-deterministic by design —
    # deterministic jitter defeats thundering-herd protection. :rand.uniform/1 is
    # correct here; seeded generators would synchronize all callers.
    # credo:disable-for-next-line Credo.Check.Warning.RandInProduction
    :rand.uniform(max(delay, 1))
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_resilience, :retry, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end

defmodule Prismatic.RetryHelper do
  @moduledoc """
  Retry helper with exponential backoff and jitter.

  Provides configurable retry logic for transient failures with:
  - Exponential backoff strategy
  - Jitter to prevent thundering herd
  - Maximum retry limits
  - Per-service retry policies
  - Telemetry integration

  ## Usage

      RetryHelper.retry(fn ->
        ExternalService.call()
      end,
        max_attempts: 5,
        base_delay: 100,
        max_delay: 5000,
        jitter: true
      )

  ## Retry Policies

  Different services can have different retry policies:

      config :prismatic, :retry_policies,
        blackboard: [max_attempts: 3, base_delay: 50],
        health_monitor: [max_attempts: 5, base_delay: 100],
        telemetry: [max_attempts: 2, base_delay: 200]

  ## Telemetry Events

  - `[:retry, :attempt]` - Retry attempt started
  - `[:retry, :success]` - Retry succeeded
  - `[:retry, :exhausted]` - All retry attempts failed
  """

  require Logger

  @type retry_opts :: [
          max_attempts: pos_integer(),
          base_delay: pos_integer(),
          max_delay: pos_integer(),
          jitter: boolean(),
          service: atom()
        ]

  @type retry_result :: {:ok, term()} | {:error, term()}

  @default_opts [
    max_attempts: 5,
    base_delay: 100,
    max_delay: 5000,
    jitter: true,
    service: :unknown
  ]

  @doc """
  Retries a function with exponential backoff.

  ## Options

  - `:max_attempts` - Maximum number of retry attempts (default: 5)
  - `:base_delay` - Base delay in milliseconds (default: 100)
  - `:max_delay` - Maximum delay in milliseconds (default: 5000)
  - `:jitter` - Add random jitter to delays (default: true)
  - `:service` - Service name for telemetry (default: :unknown)

  ## Backoff Strategy

  Delay = min(base_delay * 2^attempt, max_delay) + jitter

  Where jitter is random value between 0 and base_delay/2.
  """
  @spec retry((-> retry_result()), retry_opts()) :: retry_result()
  def retry(fun, opts \\ []) do
    opts = Keyword.merge(@default_opts, opts)
    max_attempts = Keyword.get(opts, :max_attempts)

    do_retry(fun, opts, 1, max_attempts, nil)
  end

  @doc """
  Retries with a specific service policy from configuration.

  ## Example

      RetryHelper.with_policy(:blackboard, fn ->
        Blackboard.post_frame(frame)
      end)
  """
  @spec with_policy(atom(), (-> retry_result()), keyword()) :: retry_result()
  def with_policy(service, fun, override_opts \\ []) do
    policy_opts = get_service_policy(service)
    opts = Keyword.merge(policy_opts, override_opts)
    opts = Keyword.put(opts, :service, service)

    retry(fun, opts)
  end

  @doc """
  Gets the retry policy for a specific service.
  """
  @spec get_service_policy(atom()) :: keyword()
  def get_service_policy(service) do
    policies = Application.get_env(:prismatic, :retry_policies, %{})
    Map.get(policies, service, @default_opts)
  end

  @doc """
  Calculates the next retry delay with exponential backoff.

  ## Examples

      iex> RetryHelper.calculate_delay(1, base_delay: 100)
      100

      iex> RetryHelper.calculate_delay(2, base_delay: 100)
      200

      iex> RetryHelper.calculate_delay(3, base_delay: 100)
      400

      iex> RetryHelper.calculate_delay(10, base_delay: 100, max_delay: 1000)
      1000
  """
  @spec calculate_delay(pos_integer(), keyword()) :: pos_integer()
  def calculate_delay(attempt, opts \\ []) do
    base_delay = Keyword.get(opts, :base_delay, 100)
    max_delay = Keyword.get(opts, :max_delay, 5000)
    use_jitter = Keyword.get(opts, :jitter, true)

    # Exponential backoff: base_delay * 2^(attempt - 1)
    exponential_delay =
      (base_delay * :math.pow(2, attempt - 1))
      |> trunc()
      |> min(max_delay)

    if use_jitter do
      add_jitter(exponential_delay, base_delay)
    else
      exponential_delay
    end
  end

  # Private Functions

  defp do_retry(_fun, opts, attempt, max_attempts, last_error) when attempt > max_attempts do
    service = Keyword.get(opts, :service)

    Logger.error(
      "[RetryHelper:#{service}] All #{max_attempts} retry attempts exhausted. Last error: #{inspect(last_error)}"
    )

    emit_telemetry(:exhausted, service, %{attempts: attempt - 1}, %{last_error: last_error})

    {:error, {:retry_exhausted, last_error}}
  end

  defp do_retry(fun, opts, attempt, max_attempts, _last_error) do
    service = Keyword.get(opts, :service)

    apply_retry_delay_if_needed(attempt, opts, service, max_attempts)

    start_time = System.monotonic_time()

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time
      handle_retry_result(result, fun, opts, attempt, max_attempts, service, duration)
    catch
      kind, reason ->
        stacktrace = __STACKTRACE__
        duration = System.monotonic_time() - start_time

        handle_retry_exception(
          kind,
          reason,
          stacktrace,
          fun,
          opts,
          attempt,
          max_attempts,
          service,
          duration
        )
    end
  end

  defp apply_retry_delay_if_needed(attempt, opts, service, max_attempts) when attempt > 1 do
    delay = calculate_delay(attempt - 1, opts)

    Logger.debug(
      "[RetryHelper:#{service}] Attempt #{attempt}/#{max_attempts} after #{delay}ms delay"
    )

    emit_telemetry(:attempt, service, %{attempt: attempt, delay: delay}, %{})

    # Use non-blocking delay with receive to allow message handling
    ref = make_ref()
    Process.send_after(self(), {__MODULE__, :retry_delay_complete, ref}, delay)

    receive do
      {__MODULE__, :retry_delay_complete, ^ref} -> :ok
    after
      # Safety timeout slightly longer than delay
      delay + 100 -> :ok
    end
  end

  defp apply_retry_delay_if_needed(_attempt, _opts, _service, _max_attempts), do: :ok

  defp handle_retry_result(
         {:ok, _value} = success,
         _fun,
         _opts,
         attempt,
         max_attempts,
         service,
         duration
       ) do
    if attempt > 1 do
      Logger.info("[RetryHelper:#{service}] Succeeded on attempt #{attempt}/#{max_attempts}")
    end

    emit_telemetry(:success, service, %{attempt: attempt, duration: duration}, %{
      retry_count: attempt - 1
    })

    success
  end

  defp handle_retry_result(
         {:error, reason} = error,
         fun,
         opts,
         attempt,
         max_attempts,
         service,
         duration
       ) do
    Logger.warning(
      "[RetryHelper:#{service}] Attempt #{attempt}/#{max_attempts} failed: #{inspect(reason)}"
    )

    if should_retry?(reason) do
      do_retry(fun, opts, attempt + 1, max_attempts, error)
    else
      Logger.error("[RetryHelper:#{service}] Non-retriable error: #{inspect(reason)}")
      emit_telemetry(:failed, service, %{attempt: attempt, duration: duration}, %{error: reason})
      error
    end
  end

  defp handle_retry_result(other, _fun, _opts, attempt, _max_attempts, service, duration) do
    # Non-standard return, treat as success
    Logger.debug(
      "[RetryHelper:#{service}] Non-standard return on attempt #{attempt}: #{inspect(other)}"
    )

    emit_telemetry(:success, service, %{attempt: attempt, duration: duration}, %{
      type: :non_standard
    })

    {:ok, other}
  end

  defp handle_retry_exception(
         kind,
         reason,
         stacktrace,
         fun,
         opts,
         attempt,
         max_attempts,
         service,
         duration
       ) do
    error = {kind, reason, stacktrace}

    Logger.error("[RetryHelper:#{service}] Exception on attempt #{attempt}: #{inspect(error)}")

    emit_telemetry(:exception, service, %{attempt: attempt, duration: duration}, %{
      kind: kind,
      reason: reason
    })

    if should_retry?(error) do
      do_retry(fun, opts, attempt + 1, max_attempts, {:error, error})
    else
      {:error, error}
    end
  end

  defp should_retry?(reason) do
    case reason do
      # Definitely retry
      :timeout -> true
      :econnrefused -> true
      :nxdomain -> true
      {:timeout, _} -> true
      {:error, :timeout} -> true
      {:error, :econnrefused} -> true
      # Don't retry
      :circuit_open -> false
      {:error, :circuit_open} -> false
      :not_found -> false
      {:error, :not_found} -> false
      :unauthorized -> false
      {:error, :unauthorized} -> false
      # Exception - check if retriable
      {kind, _reason, _stacktrace} when kind in [:error, :exit] -> true
      {:error, {kind, _reason, _stacktrace}} when kind in [:error, :exit] -> true
      # Default: retry
      _ -> true
    end
  end

  defp add_jitter(delay, base_delay) do
    # Add random jitter: 0 to base_delay/2
    jitter_range = div(base_delay, 2)
    # credo:disable-for-next-line Credo.Check.Warning.RandInProduction
    # Why: Anti-thundering-herd jitter REQUIRES non-determinism. Seeded RNG defeats the purpose.
    jitter = :rand.uniform(jitter_range + 1) - 1

    delay + jitter
  end

  defp emit_telemetry(event_type, service, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :retry, event_type],
      measurements,
      Map.merge(metadata, %{service: service})
    )
  end
end

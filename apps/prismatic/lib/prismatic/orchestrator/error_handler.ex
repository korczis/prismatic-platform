defmodule Prismatic.Orchestrator.ErrorHandler do
  @moduledoc """
  Error handling with retry, circuit breaker, and rollback for orchestrator.

  Provides robust error handling mechanisms to ensure orchestrator reliability
  and deterministic recovery from failures. Implements proven resilience patterns
  for distributed systems.

  ## Features

  - Retry policy with exponential/linear backoff
  - Circuit breaker pattern for cascading failure prevention
  - Rollback to last good snapshot
  - Error classification and handling strategies
  - Comprehensive error logging

  ## Usage Examples

      iex> # Basic retry with defaults (3 attempts, exponential backoff)
      iex> result = ErrorHandler.with_retry(fn ->
      iex>   {:ok, "success"}
      iex> end)
      iex> result
      {:ok, "success"}

      iex> # Custom retry policy with linear backoff
      iex> result = ErrorHandler.with_retry(fn ->
      iex>   {:error, :transient}
      iex> end, max_retries: 2, backoff_strategy: :linear)
      iex> match?({:error, _}, result)
      true

      iex> # Circuit breaker pattern for external services
      iex> result = ErrorHandler.with_circuit_breaker("test_service", fn ->
      iex>   {:ok, "api_response"}
      iex> end, failure_threshold: 3)
      iex> result
      {:ok, "api_response"}

      iex> # Error classification system
      iex> strategy = ErrorHandler.handle_error({:error, :timeout}, %{session_id: "session-123"})
      iex> match?({:retry, _}, strategy)
      true

      iex> # Critical error handling
      iex> strategy = ErrorHandler.handle_error(%RuntimeError{}, %{session_id: "session-456"})
      iex> match?({:rollback, _}, strategy)
      true

      iex> # Circuit breaker struct creation
      iex> cb = %ErrorHandler{name: "test", failure_threshold: 5, recovery_time_ms: 60_000, timeout_ms: 30_000}
      iex> cb.state
      :closed

  ## Error Classification

  Errors are automatically classified into categories:
  - **:transient** - Temporary failures (retry with short delay)
  - **:timeout** - Timeout errors (retry with medium delay)
  - **:network** - Network connectivity issues (retry with backoff)
  - **:resource** - Resource exhaustion (may trigger rollback)
  - **:critical** - Critical system errors (immediate rollback)
  - **:permanent** - Permanent failures (no retry, fail fast)
  - **:unknown** - Unclassified errors (conservative retry once)

  ## Circuit Breaker States

  - **:closed** - Normal operation, requests pass through
  - **:open** - Circuit is open, requests fail immediately
  - **:half_open** - Testing recovery, limited requests allowed
  """

  require Logger

  alias Prismatic.Orchestrator.{EventStreamingAdapter, SnapshotManager, TelemetryBroadcaster}

  # Circuit breaker state
  defstruct [
    :name,
    :failure_threshold,
    :recovery_time_ms,
    :timeout_ms,
    failures: 0,
    last_failure: nil,
    # :closed, :open, :half_open
    state: :closed
  ]

  @type circuit_breaker :: %__MODULE__{
          name: String.t(),
          failure_threshold: pos_integer(),
          recovery_time_ms: pos_integer(),
          timeout_ms: pos_integer(),
          failures: non_neg_integer(),
          last_failure: DateTime.t() | nil,
          state: :closed | :open | :half_open
        }

  @doc """
  Execute function with retry policy.

  ## Parameters

    * `fun` - Function to execute
    * `options` - Retry options

  ## Options

    * `:max_retries` - Maximum retry attempts (default: 3)
    * `:retry_delay_ms` - Base delay between retries (default: 1000)
    * `:backoff_strategy` - `:linear` or `:exponential` (default: :exponential)
    * `:retriable_errors` - List of error patterns to retry (default: all)

  ## Returns

  Result of function execution or `{:error, reason}` after max retries

  ## Examples

      # Basic retry with defaults
      result = ErrorHandler.with_retry(fn ->
        risky_operation()
      end)

      # Custom retry policy
      result = ErrorHandler.with_retry(fn ->
        api_call()
      end, max_retries: 5, backoff_strategy: :linear)

  """
  @spec with_retry((-> any()), keyword()) :: any()
  def with_retry(fun, options \\ []) when is_function(fun, 0) do
    max_retries = Keyword.get(options, :max_retries, 3)
    retry_delay_ms = Keyword.get(options, :retry_delay_ms, 1_000)
    backoff_strategy = Keyword.get(options, :backoff_strategy, :exponential)
    retriable_errors = Keyword.get(options, :retriable_errors, :all)

    execute_with_retry(fun, max_retries, retry_delay_ms, backoff_strategy, retriable_errors, 0)
  end

  @doc """
  Execute function with circuit breaker protection.

  ## Parameters

    * `circuit_name` - Unique name for circuit breaker
    * `fun` - Function to execute
    * `options` - Circuit breaker options

  ## Options

    * `:failure_threshold` - Failures before opening circuit (default: 5)
    * `:recovery_time_ms` - Time to wait before retry (default: 60_000)
    * `:timeout_ms` - Function execution timeout (default: 30_000)

  ## Returns

  Result of function execution or `{:error, :circuit_open}`

  ## Examples

      # Basic circuit breaker
      result = ErrorHandler.with_circuit_breaker("external_api", fn ->
        ExternalAPI.call()
      end)

  """
  @spec with_circuit_breaker(String.t(), (-> any()), keyword()) :: any()
  def with_circuit_breaker(circuit_name, fun, options \\ []) when is_function(fun, 0) do
    circuit_breaker = get_or_create_circuit_breaker(circuit_name, options)

    case circuit_breaker.state do
      :closed ->
        execute_with_circuit_breaker(circuit_name, fun, circuit_breaker)

      :open ->
        if can_attempt_recovery?(circuit_breaker) do
          # Transition to half-open state
          updated_circuit = %{circuit_breaker | state: :half_open}
          store_circuit_breaker(circuit_name, updated_circuit)

          execute_with_circuit_breaker(circuit_name, fun, updated_circuit)
        else
          {:error, :circuit_open}
        end

      :half_open ->
        execute_with_circuit_breaker(circuit_name, fun, circuit_breaker)
    end
  end

  @doc """
  Rollback session to last good snapshot.

  ## Parameters

    * `session_id` - Session identifier
    * `reason` - Reason for rollback

  ## Returns

  `{:ok, restored_state}` or `{:error, reason}`

  ## Examples

      # Rollback on critical failure
      {:ok, state} = ErrorHandler.rollback_to_snapshot("session-123", "IR execution timeout")

  """
  @spec rollback_to_snapshot(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def rollback_to_snapshot(session_id, reason) do
    Logger.warning("ErrorHandler: Rolling back session #{session_id}: #{reason}")

    try do
      # Load latest snapshot
      case SnapshotManager.load_latest_snapshot(session_id) do
        {:ok, snapshot} ->
          # Log rollback event
          EventStreamingAdapter.write_event(
            :error_occurred,
            session_id,
            %{
              type: "rollback_event",
              rollback_reason: reason,
              rolled_back_to_sequence: snapshot.sequence,
              rollback_timestamp:
                DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
            }
          )

          # Broadcast rollback event
          TelemetryBroadcaster.broadcast_error(session_id, :session, %{
            error_type: :rollback,
            reason: reason,
            snapshot_sequence: snapshot.sequence
          })

          # Return snapshot state
          restored_state = %{
            session: snapshot.session,
            jobs: snapshot.jobs,
            artifacts: snapshot.artifacts,
            restored_from_sequence: snapshot.sequence
          }

          {:ok, restored_state}

        {:error, reason} ->
          Logger.error("ErrorHandler: Failed to load snapshot for rollback: #{inspect(reason)}")
          {:error, {:rollback_failed, reason}}
      end
    rescue
      error ->
        Logger.error("ErrorHandler: Rollback exception: #{inspect(error)}")
        {:error, {:rollback_exception, error}}
    end
  end

  @doc """
  Handle orchestrator error with appropriate strategy.

  ## Parameters

    * `error` - Error that occurred
    * `context` - Error context (session_id, job_id, etc.)
    * `options` - Error handling options

  ## Returns

  `{:retry, delay_ms}`, `{:rollback, reason}`, or `{:fail, error}`

  ## Examples

      # Determine error handling strategy
      case ErrorHandler.handle_error(error, %{session_id: "session-123"}) do
        {:retry, delay} ->
          # Wait and retry
        {:rollback, reason} ->
          # Rollback to snapshot
        {:fail, error} ->
          # Fail the operation
      end

  """
  @spec handle_error(term(), map(), keyword()) ::
          {:retry, non_neg_integer()} | {:rollback, String.t()} | {:fail, term()}
  def handle_error(error, context, options \\ []) do
    session_id = Map.get(context, :session_id, "unknown")
    error_type = classify_error(error)

    Logger.warning(
      "ErrorHandler: Handling #{error_type} error in session #{session_id}: #{inspect(error)}"
    )

    # Log error event
    EventStreamingAdapter.write_event(
      :error_occurred,
      session_id,
      %{
        error: inspect(error),
        error_type: error_type,
        context: context
      }
    )

    # Determine handling strategy based on error type
    case error_type do
      :transient ->
        retry_delay = Keyword.get(options, :retry_delay_ms, 1_000)
        {:retry, retry_delay}

      :timeout ->
        retry_delay = Keyword.get(options, :timeout_retry_delay_ms, 5_000)
        {:retry, retry_delay}

      :network ->
        retry_delay = Keyword.get(options, :network_retry_delay_ms, 2_000)
        {:retry, retry_delay}

      :resource ->
        # Resource errors may require rollback
        if Keyword.get(options, :rollback_on_resource_error, true) do
          {:rollback, "Resource exhaustion detected"}
        else
          # Longer delay for resource recovery
          {:retry, 10_000}
        end

      :critical ->
        {:rollback, "Critical error requiring rollback"}

      :permanent ->
        {:fail, error}

      _ ->
        # Unknown error type - be conservative and retry once
        retry_count = Map.get(context, :retry_count, 0)

        if retry_count < 1 do
          {:retry, 5_000}
        else
          {:fail, error}
        end
    end
  end

  # Private functions

  @doc false
  @spec execute_with_retry(
          (-> any()),
          non_neg_integer(),
          pos_integer(),
          :linear | :exponential,
          :all | [term()],
          non_neg_integer()
        ) :: any()
  defp execute_with_retry(
         fun,
         max_retries,
         retry_delay_ms,
         backoff_strategy,
         retriable_errors,
         attempt
       ) do
    if attempt > max_retries do
      {:error, {:max_retries_exceeded, max_retries}}
    else
      try do
        fun.()
      rescue
        error ->
          handle_retry_error(
            error,
            fun,
            max_retries,
            retry_delay_ms,
            backoff_strategy,
            retriable_errors,
            attempt
          )
      catch
        :throw, error ->
          handle_retry_error(
            error,
            fun,
            max_retries,
            retry_delay_ms,
            backoff_strategy,
            retriable_errors,
            attempt
          )

        kind, error ->
          handle_retry_error(
            {kind, error},
            fun,
            max_retries,
            retry_delay_ms,
            backoff_strategy,
            retriable_errors,
            attempt
          )
      end
    end
  end

  @doc false
  @spec handle_retry_error(
          term(),
          (-> any()),
          non_neg_integer(),
          pos_integer(),
          :linear | :exponential,
          :all | [term()],
          non_neg_integer()
        ) :: any()
  defp handle_retry_error(
         error,
         fun,
         max_retries,
         retry_delay_ms,
         backoff_strategy,
         retriable_errors,
         attempt
       ) do
    if should_retry_error?(error, retriable_errors) and attempt < max_retries do
      delay = calculate_retry_delay(retry_delay_ms, backoff_strategy, attempt)

      Logger.warning(
        "ErrorHandler: Retrying after #{delay}ms (attempt #{attempt + 1}/#{max_retries}): #{inspect(error)}"
      )

      receive do
        _ -> :ok
      after
        delay -> :ok
      end

      execute_with_retry(
        fun,
        max_retries,
        retry_delay_ms,
        backoff_strategy,
        retriable_errors,
        attempt + 1
      )
    else
      {:error, error}
    end
  end

  @doc false
  @spec should_retry_error?(term(), :all | [term()]) :: boolean()
  defp should_retry_error?(_error, :all), do: true

  @doc false
  @spec should_retry_error?(term(), [term()]) :: boolean()
  defp should_retry_error?(error, retriable_patterns) when is_list(retriable_patterns) do
    Enum.any?(retriable_patterns, fn pattern ->
      case pattern do
        {:error, error_pattern} -> match?({:error, ^error_pattern}, error)
        error_pattern when is_atom(error_pattern) -> match?(^error_pattern, error)
        _ -> false
      end
    end)
  end

  @doc false
  @spec should_retry_error?(term(), term()) :: boolean()
  defp should_retry_error?(_, _), do: false

  @doc false
  @spec calculate_retry_delay(pos_integer(), :linear, non_neg_integer()) :: pos_integer()
  defp calculate_retry_delay(base_delay, :linear, attempt) do
    base_delay * (attempt + 1)
  end

  @doc false
  @spec calculate_retry_delay(pos_integer(), :exponential, non_neg_integer()) :: pos_integer()
  defp calculate_retry_delay(base_delay, :exponential, attempt) do
    (base_delay * :math.pow(2, attempt)) |> round()
  end

  @doc false
  @spec get_or_create_circuit_breaker(String.t(), keyword()) :: circuit_breaker()
  defp get_or_create_circuit_breaker(name, options) do
    case :ets.lookup(:orchestrator_circuit_breakers, name) do
      [{^name, circuit_breaker}] ->
        circuit_breaker

      [] ->
        # Create new circuit breaker
        circuit_breaker = %__MODULE__{
          name: name,
          failure_threshold: Keyword.get(options, :failure_threshold, 5),
          recovery_time_ms: Keyword.get(options, :recovery_time_ms, 60_000),
          timeout_ms: Keyword.get(options, :timeout_ms, 30_000),
          failures: 0,
          last_failure: nil,
          state: :closed
        }

        # Ensure ETS table exists
        ensure_circuit_breaker_table()
        store_circuit_breaker(name, circuit_breaker)

        circuit_breaker
    end
  end

  @doc false
  @spec ensure_circuit_breaker_table() :: :ok
  defp ensure_circuit_breaker_table do
    case :ets.info(:orchestrator_circuit_breakers) do
      :undefined ->
        :ets.new(:orchestrator_circuit_breakers, [:set, :public, :named_table])

      _ ->
        :ok
    end
  end

  @doc false
  @spec store_circuit_breaker(String.t(), circuit_breaker()) :: true
  defp store_circuit_breaker(name, circuit_breaker) do
    :ets.insert(:orchestrator_circuit_breakers, {name, circuit_breaker})
  end

  @doc false
  @spec can_attempt_recovery?(circuit_breaker()) :: boolean()
  defp can_attempt_recovery?(circuit_breaker) do
    case circuit_breaker.last_failure do
      nil ->
        true

      last_failure ->
        elapsed_ms =
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            last_failure,
            :millisecond
          )

        elapsed_ms >= circuit_breaker.recovery_time_ms
    end
  end

  @doc false
  @spec execute_with_circuit_breaker(String.t(), (-> any()), circuit_breaker()) :: any()
  defp execute_with_circuit_breaker(circuit_name, fun, circuit_breaker) do
    try do
      # Execute with timeout
      task = Task.async(fun)

      case Task.yield(task, circuit_breaker.timeout_ms) do
        {:ok, result} ->
          # Success - reset circuit breaker
          updated_circuit = %{circuit_breaker | failures: 0, state: :closed}
          store_circuit_breaker(circuit_name, updated_circuit)
          result

        nil ->
          # Timeout
          Task.shutdown(task)
          handle_circuit_breaker_failure(circuit_name, circuit_breaker, :timeout)

        {:exit, reason} ->
          # Task failed
          handle_circuit_breaker_failure(circuit_name, circuit_breaker, reason)
      end
    rescue
      error ->
        handle_circuit_breaker_failure(circuit_name, circuit_breaker, error)
    end
  end

  @doc false
  @spec handle_circuit_breaker_failure(String.t(), circuit_breaker(), term()) :: {:error, term()}
  defp handle_circuit_breaker_failure(circuit_name, circuit_breaker, error) do
    failures = circuit_breaker.failures + 1
    last_failure = DateTime.utc_now() |> DateTime.truncate(:second)

    new_state =
      if failures >= circuit_breaker.failure_threshold do
        Logger.warning(
          "ErrorHandler: Circuit breaker #{circuit_name} opened after #{failures} failures"
        )

        :open
      else
        circuit_breaker.state
      end

    updated_circuit = %{
      circuit_breaker
      | failures: failures,
        last_failure: last_failure,
        state: new_state
    }

    store_circuit_breaker(circuit_name, updated_circuit)

    {:error, error}
  end

  @doc false
  @spec classify_error(term()) ::
          :timeout | :network | :transient | :resource | :critical | :permanent | :unknown
  defp classify_error(error) do
    case error do
      {:error, :timeout} -> :timeout
      {:error, :network_error} -> :network
      {:error, :econnrefused} -> :network
      {:error, :nxdomain} -> :network
      {:error, :temporary_failure} -> :transient
      {:error, :rate_limited} -> :transient
      {:error, :resource_exhausted} -> :resource
      {:error, :out_of_memory} -> :critical
      {:error, :disk_full} -> :critical
      {:error, :invalid_input} -> :permanent
      {:error, :not_found} -> :permanent
      %RuntimeError{} -> :critical
      %ArgumentError{} -> :permanent
      _ -> :unknown
    end
  end
end

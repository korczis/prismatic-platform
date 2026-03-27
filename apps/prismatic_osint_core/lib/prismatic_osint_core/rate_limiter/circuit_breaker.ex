# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintCore.RateLimiter.CircuitBreaker do
  @moduledoc """
  Circuit Breaker for Rate Limiting with Automatic Recovery.

  ## ARCHER SUPREME CIRCUIT BREAKER ARCHITECTURE

  Production-grade circuit breaker with intelligent failure detection:
  - **Failure Detection**: Track consecutive failures and success rates
  - **Automatic Recovery**: Half-open state for gradual recovery testing
  - **Configurable Thresholds**: Failure count and recovery thresholds
  - **Telemetry Integration**: Real-time monitoring and alerting
  - **Test Mode Integration**: Controllable state for E2E testing

  ## States

  - **Closed**: Normal operation, allowing all requests
  - **Open**: Failing fast, blocking all requests
  - **Half-Open**: Testing recovery, allowing limited requests

  ## Configuration

      config = %{
        failure_threshold: 5,      # Number of failures before opening
        timeout: 30_000,          # Time to wait before trying half-open (ms)
        recovery_threshold: 3,    # Number of successes needed to close
        success_rate_threshold: 0.5  # Minimum success rate to stay closed
      }

  ## Usage

      # Create new circuit breaker
      cb = CircuitBreaker.new(config)

      # Check if request is allowed
      case CircuitBreaker.allow_request?(cb) do
        true ->
          # Execute request and record result
          result = execute_request()
          new_cb = CircuitBreaker.record_result(cb, result)

        false ->
          # Circuit is open, fail fast
          {:error, :circuit_open}
      end
  """

  use PrismaticCore.InvariantAnnotation

  invariant(:circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test
  )

  invariant(:failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test
  )

  require Logger

  @type state :: :closed | :open | :half_open
  @type result :: {:ok, term()} | {:error, term()}

  @type config :: %{
          failure_threshold: pos_integer(),
          timeout: pos_integer(),
          recovery_threshold: pos_integer(),
          success_rate_threshold: float()
        }

  @type t :: %__MODULE__{
          state: state(),
          config: config(),
          failures: non_neg_integer(),
          successes: non_neg_integer(),
          last_failure_time: integer() | nil,
          recovery_successes: non_neg_integer(),
          total_requests: non_neg_integer(),
          window_start: integer()
        }

  defstruct [
    :state,
    :config,
    :failures,
    :successes,
    :last_failure_time,
    :recovery_successes,
    :total_requests,
    :window_start
  ]

  @default_config %{
    failure_threshold: 5,
    timeout: 30_000,
    recovery_threshold: 3,
    success_rate_threshold: 0.5
  }

  # Window for calculating success rate (5 minutes)
  @success_rate_window 300_000

  # =============================================================================
  # Public API
  # =============================================================================

  @spec new(config() | keyword()) :: t()
  @doc "Create a new circuit breaker with configuration."
  def new(config \\ %{})

  @doc false
  def new(config) when is_list(config) do
    new(Enum.into(config, %{}))
  end

  @doc false
  def new(config) when is_map(config) do
    merged_config = Map.merge(@default_config, config)

    %__MODULE__{
      state: :closed,
      config: merged_config,
      failures: 0,
      successes: 0,
      last_failure_time: nil,
      recovery_successes: 0,
      total_requests: 0,
      window_start: current_time()
    }
  end

  @spec allow_request?(t()) :: boolean()
  @doc "Check if the circuit breaker allows the request."
  def allow_request?(%__MODULE__{state: :closed}), do: true

  @doc false
  def allow_request?(%__MODULE__{state: :open} = cb) do
    # Check if enough time has passed to try half-open
    if should_attempt_reset?(cb) do
      true
    else
      false
    end
  end

  @doc false
  def allow_request?(%__MODULE__{state: :half_open}), do: true

  @spec record_result(t(), result()) :: t()
  @doc "Record the result of a request and update circuit breaker state."
  def record_result(cb, result) do
    cb
    |> update_window_if_needed()
    |> increment_total_requests()
    |> handle_result(result)
    |> update_state()
    |> emit_telemetry(result)
  end

  @spec status(t()) :: map()
  @doc "Get current status of the circuit breaker."
  def status(cb) do
    success_rate = calculate_success_rate(cb)

    %{
      state: cb.state,
      failures: cb.failures,
      successes: cb.successes,
      total_requests: cb.total_requests,
      success_rate: success_rate,
      recovery_successes: cb.recovery_successes,
      time_until_retry: time_until_retry(cb)
    }
  end

  @spec force_state(t(), state()) :: t()
  @doc "Force circuit breaker to specific state (for testing)."
  def force_state(cb, new_state) when new_state in [:closed, :open, :half_open] do
    Logger.info("Circuit breaker state forced to: #{new_state}")

    %{cb | state: new_state}
    |> reset_recovery_if_needed(new_state)
  end

  @spec reset(t()) :: t()
  @doc "Reset circuit breaker to initial state."
  def reset(cb) do
    %{
      cb
      | state: :closed,
        failures: 0,
        successes: 0,
        last_failure_time: nil,
        recovery_successes: 0,
        total_requests: 0,
        window_start: current_time()
    }
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp handle_result(cb, {:ok, _result}) do
    case cb.state do
      :closed ->
        %{cb | successes: cb.successes + 1, failures: 0}

      :half_open ->
        new_recovery = cb.recovery_successes + 1
        %{cb | successes: cb.successes + 1, recovery_successes: new_recovery}

      :open ->
        # Shouldn't happen, but handle gracefully
        %{cb | successes: cb.successes + 1}
    end
  end

  defp handle_result(cb, {:error, _reason}) do
    current_time = current_time()

    %{
      cb
      | failures: cb.failures + 1,
        last_failure_time: current_time,
        # Reset recovery progress on any failure
        recovery_successes: 0
    }
  end

  defp update_state(%{state: :closed} = cb) do
    # Check if we should open due to failures
    if cb.failures >= cb.config.failure_threshold do
      Logger.warning("Circuit breaker opening due to #{cb.failures} consecutive failures")
      %{cb | state: :open}
    else
      # Check success rate in current window
      success_rate = calculate_success_rate(cb)

      if success_rate < cb.config.success_rate_threshold and cb.total_requests >= 10 do
        Logger.warning(
          "Circuit breaker opening due to low success rate: #{Float.round(success_rate * 100, 1)}%"
        )

        %{cb | state: :open}
      else
        cb
      end
    end
  end

  defp update_state(%{state: :half_open} = cb) do
    cond do
      # Close if we have enough recovery successes
      cb.recovery_successes >= cb.config.recovery_threshold ->
        Logger.info(
          "Circuit breaker closing after #{cb.recovery_successes} successful recovery requests"
        )

        %{cb | state: :closed, recovery_successes: 0, failures: 0}

      # Open if we get any failure during recovery
      cb.failures > 0 ->
        Logger.warning("Circuit breaker opening due to failure during recovery")
        %{cb | state: :open}

      true ->
        cb
    end
  end

  defp update_state(%{state: :open} = cb) do
    if should_attempt_reset?(cb) do
      Logger.info("Circuit breaker moving to half-open state for recovery attempt")
      %{cb | state: :half_open, recovery_successes: 0}
    else
      cb
    end
  end

  defp should_attempt_reset?(%{state: :open, last_failure_time: nil}), do: false

  defp should_attempt_reset?(%{state: :open, last_failure_time: last_failure, config: config}) do
    current_time() - last_failure >= config.timeout
  end

  defp should_attempt_reset?(_), do: false

  defp increment_total_requests(cb) do
    %{cb | total_requests: cb.total_requests + 1}
  end

  defp update_window_if_needed(cb) do
    current = current_time()

    if current - cb.window_start >= @success_rate_window do
      %{cb | window_start: current, successes: 0, total_requests: 0}
    else
      cb
    end
  end

  defp calculate_success_rate(cb) do
    if cb.total_requests > 0 do
      cb.successes / cb.total_requests
    else
      # No requests = 100% success rate
      1.0
    end
  end

  defp time_until_retry(%{state: :open, last_failure_time: nil}), do: nil

  defp time_until_retry(%{state: :open, last_failure_time: last_failure, config: config}) do
    elapsed = current_time() - last_failure
    max(0, config.timeout - elapsed)
  end

  defp time_until_retry(_), do: nil

  defp reset_recovery_if_needed(cb, :closed) do
    %{cb | recovery_successes: 0, failures: 0}
  end

  defp reset_recovery_if_needed(cb, _), do: cb

  defp emit_telemetry(cb, result) do
    # Emit state change telemetry
    :telemetry.execute(
      [:prismatic_osint, :circuit_breaker, :request_completed],
      %{
        failures: cb.failures,
        successes: cb.successes,
        success_rate: calculate_success_rate(cb)
      },
      %{
        state: cb.state,
        result: result_type(result)
      }
    )

    cb
  end

  defp result_type({:ok, _}), do: :success
  defp result_type({:error, _}), do: :failure

  defp current_time, do: System.monotonic_time(:millisecond)

  # =============================================================================
  # Test Helpers
  # =============================================================================

  @spec simulate_failures(t(), pos_integer()) :: t()
  @doc "Simulate multiple failures for testing."
  # REAL:DEMO_OK - demo/simulation data generator
  def simulate_failures(cb, count) when is_integer(count) and count > 0 do
    Enum.reduce(1..count, cb, fn _, acc_cb ->
      record_result(acc_cb, {:error, :test_failure})
    end)
  end

  @spec simulate_successes(t(), pos_integer()) :: t()
  @doc "Simulate multiple successes for testing."
  # REAL:DEMO_OK - demo/simulation data generator
  def simulate_successes(cb, count) when is_integer(count) and count > 0 do
    Enum.reduce(1..count, cb, fn _, acc_cb ->
      record_result(acc_cb, {:ok, :test_success})
    end)
  end
end

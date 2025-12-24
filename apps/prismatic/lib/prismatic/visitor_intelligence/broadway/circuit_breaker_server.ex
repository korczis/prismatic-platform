defmodule Prismatic.VisitorIntelligence.Broadway.CircuitBreakerServer do
  @moduledoc """
  Production-grade GenServer-based circuit breaker for HAWKEYE enrichment services.

  This module provides stateful circuit breaker functionality with:
  - Automatic state transitions (closed → open → half-open)
  - Configurable failure thresholds and timeout periods
  - Telemetry integration for monitoring
  - Health check capabilities
  - Graceful degradation support

  ## Circuit Breaker States

  * `:closed` - Normal operation, all requests pass through
  * `:open` - Service is failing, requests are immediately rejected
  * `:half_open` - Testing if service has recovered with limited requests

  ## Configuration

  Circuit breakers are configured per service:

      config :prismatic, :visitor_intelligence_circuit_breakers,
        ip_api: [
          threshold: 5,           # Failures before opening
          timeout: 60_000,        # Reset timeout in ms
          half_open_requests: 3,  # Test requests in half-open state
          success_threshold: 2    # Successes needed to close
        ]
  """

  use GenServer
  require Logger

  @type status :: :closed | :open | :half_open
  @type service :: :ip_api | :clearbit | :apollo | :rb2b

  @default_config %{
    threshold: 5,
    timeout: 60_000,
    half_open_requests: 3,
    success_threshold: 2
  }

  defstruct [
    :service,
    :status,
    :config,
    :failure_count,
    :success_count,
    :half_open_attempts,
    :last_failure,
    :reset_at,
    :consecutive_successes
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Builds a child specification with unique ID based on service name.
  """
  def child_spec(opts) do
    service = Keyword.fetch!(opts, :service)

    %{
      id: {__MODULE__, service},
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end

  @doc """
  Starts a circuit breaker for the given service.
  """
  def start_link(opts) do
    service = Keyword.fetch!(opts, :service)
    config = Keyword.get(opts, :config, @default_config)

    GenServer.start_link(__MODULE__, {service, config}, name: via_tuple(service))
  end

  @doc """
  Executes a function through the circuit breaker.

  Returns:
  - `{:ok, result}` on success
  - `{:error, :circuit_open}` when circuit is open
  - `{:error, reason}` on failure
  """
  def call(service, fun, timeout \\ 5000) do
    GenServer.call(via_tuple(service), {:call, fun}, timeout)
  catch
    :exit, {:timeout, _} ->
      # Record timeout as failure
      GenServer.cast(via_tuple(service), :timeout_failure)
      {:error, :timeout}
  end

  @doc """
  Gets the current status of the circuit breaker.
  """
  def get_status(service) do
    GenServer.call(via_tuple(service), :get_status)
  end

  @doc """
  Manually resets the circuit breaker to closed state.
  """
  def reset(service) do
    GenServer.call(via_tuple(service), :reset)
  end

  @doc """
  Gets health check information for the circuit breaker.
  """
  def health_check(service) do
    GenServer.call(via_tuple(service), :health_check)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init({service, config}) do
    state = %__MODULE__{
      service: service,
      status: :closed,
      config: Map.merge(@default_config, config),
      failure_count: 0,
      success_count: 0,
      half_open_attempts: 0,
      consecutive_successes: 0,
      last_failure: nil,
      reset_at: nil
    }

    Logger.info("Circuit breaker initialized for #{service}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:call, fun}, _from, state) do
    case check_status(state) do
      {:open, state} ->
        emit_telemetry(:rejected, state)
        {:reply, {:error, :circuit_open}, state}

      {:proceed, state} ->
        {result, new_state} = execute_with_monitoring(fun, state)
        {:reply, result, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      service: state.service,
      status: state.status,
      failure_count: state.failure_count,
      success_count: state.success_count,
      last_failure: state.last_failure,
      reset_at: state.reset_at
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    new_state = %{state |
      status: :closed,
      failure_count: 0,
      success_count: 0,
      half_open_attempts: 0,
      consecutive_successes: 0,
      last_failure: nil,
      reset_at: nil
    }

    Logger.info("Circuit breaker manually reset for #{state.service}")
    emit_telemetry(:reset, new_state)

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    health = %{
      service: state.service,
      status: state.status,
      healthy: state.status == :closed,
      failure_rate: calculate_failure_rate(state),
      uptime_percentage: calculate_uptime(state)
    }

    {:reply, {:ok, health}, state}
  end

  @impl GenServer
  def handle_cast(:timeout_failure, state) do
    new_state = record_failure(state, :timeout)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:reset_timeout, state) do
    # Transition from open to half-open
    new_state = %{state |
      status: :half_open,
      half_open_attempts: 0,
      consecutive_successes: 0
    }

    Logger.info("Circuit breaker entering half-open state for #{state.service}")
    emit_telemetry(:half_open, new_state)

    {:noreply, new_state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp via_tuple(service) do
    {:via, Registry, {Prismatic.VisitorIntelligence.CircuitBreakerRegistry, service}}
  end

  defp check_status(%{status: :open, reset_at: reset_at} = state) do
    if DateTime.compare(DateTime.utc_now(), reset_at) == :gt do
      # Timeout expired, transition to half-open
      new_state = %{state |
        status: :half_open,
        half_open_attempts: 0,
        consecutive_successes: 0
      }

      Logger.info("Circuit breaker entering half-open state for #{state.service}")
      emit_telemetry(:half_open, new_state)

      {:proceed, new_state}
    else
      {:open, state}
    end
  end

  defp check_status(%{status: :half_open, half_open_attempts: attempts, config: config} = state) do
    if attempts >= config.half_open_requests do
      # Too many attempts in half-open, re-open circuit
      new_state = open_circuit(state, "Half-open request limit exceeded")
      {:open, new_state}
    else
      {:proceed, %{state | half_open_attempts: attempts + 1}}
    end
  end

  defp check_status(state) do
    {:proceed, state}
  end

  defp execute_with_monitoring(fun, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = fun.()
      duration = System.monotonic_time(:millisecond) - start_time

      new_state = record_success(state)
      emit_telemetry(:success, new_state, %{duration: duration})

      case result do
        {:ok, _} = ok_result ->
          {ok_result, new_state}

        {:error, _} = error_result ->
          # Application-level error, not a circuit breaker failure
          {error_result, new_state}

        other ->
          # Unexpected format, wrap in ok tuple
          {{:ok, other}, new_state}
      end
    rescue
      exception ->
        duration = System.monotonic_time(:millisecond) - start_time
        new_state = record_failure(state, exception)

        emit_telemetry(:failure, new_state, %{
          duration: duration,
          error: Exception.format(:error, exception)
        })

        Logger.warning("Circuit breaker caught exception for #{state.service}: #{inspect(exception)}")

        {{:error, exception}, new_state}
    end
  end

  defp record_success(%{status: :half_open, consecutive_successes: successes, config: config} = state) do
    new_successes = successes + 1

    if new_successes >= config.success_threshold do
      # Enough successes, close the circuit
      Logger.info("Circuit breaker closing for #{state.service} after #{new_successes} successful requests")

      %{state |
        status: :closed,
        failure_count: 0,
        success_count: state.success_count + 1,
        consecutive_successes: 0,
        half_open_attempts: 0,
        last_failure: nil,
        reset_at: nil
      }
    else
      %{state |
        success_count: state.success_count + 1,
        consecutive_successes: new_successes
      }
    end
  end

  defp record_success(state) do
    %{state | success_count: state.success_count + 1}
  end

  defp record_failure(%{status: :half_open} = state, _reason) do
    # Any failure in half-open state reopens the circuit
    open_circuit(state, "Failure in half-open state")
  end

  defp record_failure(%{failure_count: count, config: config} = state, _reason) do
    new_count = count + 1

    if new_count >= config.threshold do
      open_circuit(state, "Threshold exceeded: #{new_count} failures")
    else
      %{state |
        failure_count: new_count,
        last_failure: DateTime.utc_now()
      }
    end
  end

  defp open_circuit(state, reason) do
    now = DateTime.utc_now()
    reset_at = DateTime.add(now, state.config.timeout, :millisecond)

    # Schedule reset timer
    Process.send_after(self(), :reset_timeout, state.config.timeout)

    Logger.warning("Circuit breaker opening for #{state.service}: #{reason}")

    new_state = %{state |
      status: :open,
      failure_count: state.failure_count + 1,
      last_failure: now,
      reset_at: reset_at,
      half_open_attempts: 0,
      consecutive_successes: 0
    }

    emit_telemetry(:open, new_state)
    new_state
  end

  defp calculate_failure_rate(%{failure_count: failures, success_count: successes}) do
    total = failures + successes

    if total > 0 do
      failures / total
    else
      0.0
    end
  end

  defp calculate_uptime(%{success_count: successes, failure_count: failures}) do
    total = successes + failures

    if total > 0 do
      successes / total * 100
    else
      100.0
    end
  end

  defp emit_telemetry(event, state, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :visitor_intelligence, :circuit_breaker, event],
      %{count: 1},
      Map.merge(%{
        service: state.service,
        status: state.status,
        failure_count: state.failure_count,
        success_count: state.success_count
      }, metadata)
    )
  end
end
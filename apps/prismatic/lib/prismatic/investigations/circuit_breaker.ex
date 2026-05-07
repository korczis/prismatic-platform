defmodule Prismatic.Investigations.MCPClient.CircuitBreaker do
  @moduledoc """
  Circuit breaker pattern implementation for MCP client fault tolerance.

  Implements three-state circuit breaker to prevent cascading failures:
  - `:closed` - Healthy state, requests pass through
  - `:open` - Failing state, requests rejected immediately
  - `:half_open` - Testing recovery, limited requests allowed

  ## State Transitions

  - `closed` → `open`: After 5 consecutive failures
  - `open` → `half_open`: After 5 minute timeout
  - `half_open` → `closed`: After 1 successful request
  - `half_open` → `open`: On any failure

  ## Configuration

  - Failure threshold: 5 consecutive failures
  - Reset timeout: 5 minutes
  - Half-open test period: Single request

  ## Examples

      # Check if request allowed
      GenServer.call(CircuitBreaker, :check, 5_000)
      # => :allow | :reject

      # Record successful request
      GenServer.cast(CircuitBreaker, :success)

      # Record failed request
      GenServer.cast(CircuitBreaker, {:failure, :timeout})

      # Get current status
      GenServer.call(CircuitBreaker, :get_status, 5_000)
      # => %{status: :closed, failure_count: 0, ...}
  """

  use GenServer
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

  @vsn "1.0.0"

  @type status :: :closed | :open | :half_open
  @type state :: %{
          status: status(),
          failure_count: non_neg_integer(),
          failure_threshold: pos_integer(),
          success_count: non_neg_integer(),
          reset_timeout: pos_integer(),
          last_failure: DateTime.t() | nil,
          last_state_change: DateTime.t(),
          total_requests: non_neg_integer(),
          total_successes: non_neg_integer(),
          total_failures: non_neg_integer()
        }

  @failure_threshold 5
  @reset_timeout :timer.minutes(5)

  ## Client API

  @doc """
  Start circuit breaker GenServer.

  ## Options
    - `:failure_threshold` - Number of failures to open circuit (default: 5)
    - `:reset_timeout` - Timeout before half_open state (default: 5 minutes)

  ## Examples

      {:ok, pid} = CircuitBreaker.start_link()
      {:ok, pid} = CircuitBreaker.start_link(failure_threshold: 3, reset_timeout: :timer.minutes(2))
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  ## Server Callbacks

  @impl true
  def init(opts) do
    failure_threshold = Keyword.get(opts, :failure_threshold, @failure_threshold)
    reset_timeout = Keyword.get(opts, :reset_timeout, @reset_timeout)

    state = %{
      status: :closed,
      failure_count: 0,
      failure_threshold: failure_threshold,
      success_count: 0,
      reset_timeout: reset_timeout,
      last_failure: nil,
      last_state_change: DateTime.utc_now() |> DateTime.truncate(:second),
      total_requests: 0,
      total_successes: 0,
      total_failures: 0
    }

    Logger.info("Circuit breaker initialized: #{inspect(state)}")

    {:ok, state}
  end

  @impl true
  def handle_call(:check, _from, state) do
    case state.status do
      :closed ->
        # Allow request in closed state
        {:reply, :allow, %{state | total_requests: state.total_requests + 1}}

      :open ->
        # Check if reset timeout has elapsed
        if should_attempt_reset?(state) do
          Logger.info("Circuit breaker: OPEN → HALF_OPEN (testing recovery)")

          new_state = %{
            state
            | status: :half_open,
              last_state_change: DateTime.utc_now() |> DateTime.truncate(:second),
              total_requests: state.total_requests + 1
          }

          {:reply, :allow, new_state}
        else
          # Reject request in open state
          {:reply, :reject, state}
        end

      :half_open ->
        # Allow single request in half_open state for testing
        {:reply, :allow, %{state | total_requests: state.total_requests + 1}}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      status: state.status,
      failure_count: state.failure_count,
      failure_threshold: state.failure_threshold,
      success_count: state.success_count,
      last_failure: state.last_failure,
      last_state_change: state.last_state_change,
      total_requests: state.total_requests,
      total_successes: state.total_successes,
      total_failures: state.total_failures,
      success_rate:
        if(state.total_requests > 0,
          do: state.total_successes / state.total_requests * 100,
          else: 0.0
        )
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    Logger.info("Circuit breaker: Manual reset to CLOSED")

    new_state = %{
      state
      | status: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure: nil,
        last_state_change: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast(:success, state) do
    Logger.debug("Circuit breaker: Successful request")

    new_state =
      case state.status do
        :closed ->
          # Reset failure count on success in closed state
          %{
            state
            | failure_count: 0,
              total_successes: state.total_successes + 1
          }

        :half_open ->
          # Success in half_open → transition to closed
          Logger.info("Circuit breaker: HALF_OPEN → CLOSED (recovery successful)")

          %{
            state
            | status: :closed,
              failure_count: 0,
              success_count: 0,
              last_state_change: DateTime.utc_now() |> DateTime.truncate(:second),
              total_successes: state.total_successes + 1
          }

        :open ->
          # Success in open state (shouldn't happen, but handle gracefully)
          %{state | total_successes: state.total_successes + 1}
      end

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:failure, reason}, state) do
    Logger.warning("Circuit breaker: Failed request - #{inspect(reason)}")

    new_failure_count = state.failure_count + 1
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_state =
      case state.status do
        :closed ->
          # Check if threshold reached
          if new_failure_count >= state.failure_threshold do
            Logger.error(
              "Circuit breaker: CLOSED → OPEN (threshold reached: #{new_failure_count}/#{state.failure_threshold})"
            )

            %{
              state
              | status: :open,
                failure_count: new_failure_count,
                last_failure: now,
                last_state_change: now,
                total_failures: state.total_failures + 1
            }
          else
            %{
              state
              | failure_count: new_failure_count,
                last_failure: now,
                total_failures: state.total_failures + 1
            }
          end

        :half_open ->
          # Failure in half_open → back to open
          Logger.warning("Circuit breaker: HALF_OPEN → OPEN (recovery failed)")

          %{
            state
            | status: :open,
              failure_count: new_failure_count,
              last_failure: now,
              last_state_change: now,
              total_failures: state.total_failures + 1
          }

        :open ->
          # Already open, just increment failure count
          %{
            state
            | failure_count: new_failure_count,
              last_failure: now,
              total_failures: state.total_failures + 1
          }
      end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :investigations, :circuit_breaker, :state_change],
      %{failure_count: new_state.failure_count},
      %{status: new_state.status, reason: reason}
    )

    {:noreply, new_state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # No changes needed for version 1.0.0
    {:ok, state}
  end

  def code_change(_old_vsn, state, _extra) do
    # Default migration for unknown versions
    Logger.info("Circuit breaker code_change from unknown version")
    {:ok, state}
  end

  ## Private Functions

  @spec should_attempt_reset?(state()) :: boolean()
  defp should_attempt_reset?(state) do
    if state.last_failure do
      elapsed_ms =
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.last_failure,
          :millisecond
        )

      elapsed_ms >= state.reset_timeout
    else
      false
    end
  end
end

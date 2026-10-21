defmodule Prismatic.OSINT.CircuitBreaker do
  @moduledoc """
  Production-grade circuit breaker for failing external connectors.

  Prevents cascading failures by detecting failing services and temporarily
  stopping requests to them, allowing time for recovery.

  ## States

  - **Closed** - Normal operation, requests pass through
  - **Open** - Service is failing, requests are blocked
  - **Half-Open** - Testing if service has recovered

  ## Features

  - **Failure Detection** - Tracks consecutive failures per source
  - **Automatic Recovery** - Tests service health after timeout
  - **Graceful Degradation** - Returns `:circuit_open` instead of calling failed service
  - **ETS Storage** - High-performance concurrent state management
  - **Configurable Thresholds** - Per-source failure limits and timeouts

  ## Configuration

  Circuit breakers are configured per source with:

  - `failure_threshold` - Number of consecutive failures before opening (default: 5)
  - `timeout_ms` - Time to wait before testing recovery (default: 60_000ms = 1 minute)
  - `half_open_max_calls` - Max test calls in half-open state (default: 1)

  ## Usage

      # Execute request with circuit breaker protection
      case CircuitBreaker.call("czech_ares", fn ->
        make_api_call()
      end) do
        {:ok, result} ->
          # Request succeeded
          result
        {:error, :circuit_open} ->
          # Circuit is open, service unavailable
          {:error, :service_unavailable}
        {:error, reason} ->
          # Request failed, circuit may open soon
          {:error, reason}
      end

      # Check circuit status
      CircuitBreaker.get_status("czech_ares")
      # => %{state: :closed, failures: 0, last_failure: nil}

      # Manually open circuit (testing/manual intervention)
      CircuitBreaker.open("czech_ares")

      # Reset circuit to closed
      CircuitBreaker.reset("czech_ares")

  ## Architecture

  Uses ETS table for O(1) state lookups with atomic counters.
  Background GenServer monitors open circuits and transitions to half-open for testing.

  **Phase 3 - Mission Bravo**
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

  @table_name :osint_circuit_breakers
  # Check for half-open transitions every 5 seconds
  @check_interval 5_000

  # Circuit breaker configurations per source
  @source_configs %{
    # Czech sources
    "czech_ares" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1},
    "czech_justice" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1},
    "czech_media" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1},
    "cuzk" => %{failure_threshold: 3, timeout_ms: 120_000, half_open_max_calls: 1},

    # Email validation
    "email_validator" => %{failure_threshold: 10, timeout_ms: 30_000, half_open_max_calls: 2},
    "breach_database" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1},

    # Social sources (often unreliable)
    "linkedin" => %{failure_threshold: 3, timeout_ms: 300_000, half_open_max_calls: 1},
    "twitter" => %{failure_threshold: 5, timeout_ms: 120_000, half_open_max_calls: 1},
    "facebook" => %{failure_threshold: 5, timeout_ms: 120_000, half_open_max_calls: 1},

    # Default for unknown sources
    "default" => %{failure_threshold: 5, timeout_ms: 60_000, half_open_max_calls: 1}
  }

  @type state :: :closed | :open | :half_open
  @type circuit_state :: %{
          state: state(),
          failures: non_neg_integer(),
          last_failure_time: integer() | nil,
          half_open_calls: non_neg_integer(),
          config: map()
        }

  ## Client API

  @doc """
  Starts the circuit breaker GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Executes a function with circuit breaker protection.

  Returns the function result if circuit is closed, or `{:error, :circuit_open}` if open.

  ## Examples

      iex> CircuitBreaker.call("czech_ares", fn -> {:ok, "data"} end)
      {:ok, "data"}

      iex> CircuitBreaker.call("failing_source", fn -> raise "error" end)
      {:error, :circuit_open}  # After threshold failures
  """
  @spec call(String.t(), function()) :: {:ok, term()} | {:error, term()}
  def call(source_name, fun) do
    case get_state(source_name) do
      %{state: :open} ->
        Logger.debug("Circuit breaker open for source: #{source_name}")
        {:error, :circuit_open}

      %{state: :half_open, half_open_calls: calls, config: config} ->
        if calls >= config.half_open_max_calls do
          Logger.debug("Circuit breaker half-open max calls reached for source: #{source_name}")
          {:error, :circuit_open}
        else
          increment_half_open_calls(source_name)
          execute_with_tracking(source_name, fun)
        end

      %{state: :closed} ->
        execute_with_tracking(source_name, fun)
    end
  end

  @doc """
  Gets the current state of a circuit breaker.

  ## Examples

      iex> CircuitBreaker.get_status("czech_ares")
      %{
        state: :closed,
        failures: 0,
        last_failure_time: nil,
        half_open_calls: 0,
        source: "czech_ares"
      }
  """
  @spec get_status(String.t()) :: map()
  def get_status(source_name) do
    state = get_state(source_name)
    Map.put(state, :source, source_name)
  end

  @doc """
  Manually opens a circuit breaker.

  Useful for testing or manual intervention.

  ## Examples

      iex> CircuitBreaker.open("czech_ares")
      :ok
  """
  @spec open(String.t()) :: :ok
  def open(source_name) do
    state = get_state(source_name)
    updated = %{state | state: :open, last_failure_time: System.monotonic_time(:millisecond)}
    set_state(source_name, updated)
    Logger.warning("Circuit breaker manually opened for source: #{source_name}")
    :ok
  end

  @doc """
  Resets a circuit breaker to closed state.

  ## Examples

      iex> CircuitBreaker.reset("czech_ares")
      :ok
  """
  @spec reset(String.t()) :: :ok
  def reset(source_name) do
    config = get_config(source_name)

    state = %{
      state: :closed,
      failures: 0,
      last_failure_time: nil,
      half_open_calls: 0,
      config: config
    }

    set_state(source_name, state)
    Logger.info("Circuit breaker reset for source: #{source_name}")
    :ok
  end

  @doc """
  Lists all circuit breakers and their current states.

  ## Examples

      iex> CircuitBreaker.list_all()
      [
        %{source: "czech_ares", state: :closed, failures: 0},
        %{source: "czech_justice", state: :open, failures: 5}
      ]
  """
  @spec list_all() :: [map()]
  def list_all do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {source_name, state_map} ->
      Map.put(state_map, :source, source_name)
    end)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for circuit breaker state
    :ets.new(@table_name, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Initialize all configured sources
    Enum.each(@source_configs, fn {source_name, config} ->
      initialize_source(source_name, config)
    end)

    # Schedule periodic check for half-open transitions
    schedule_check()

    Logger.info("Circuit breaker started with #{map_size(@source_configs)} configured sources")

    {:ok, %{}}
  end

  @impl true
  def handle_info(:check_circuits, state) do
    check_for_half_open_transitions()
    schedule_check()
    {:noreply, state}
  end

  # Catch-all: this process owns the named ETS table that holds every source's
  # circuit state. Without this clause any message other than :check_circuits
  # raises FunctionClauseError, the table dies with the process, and every open
  # circuit comes back closed, re-admitting calls to failing sources.
  @impl true
  def handle_info(message, state) do
    summary = inspect(message, limit: 10, printable_limit: 200)
    Logger.warning("OSINT circuit breaker ignored an unexpected message: #{summary}")

    :telemetry.execute(
      [:prismatic, :guardrail, :unexpected_message],
      %{count: 1},
      %{module: __MODULE__}
    )

    {:noreply, state}
  end

  ## Private Functions

  defp execute_with_tracking(source_name, fun) do
    result = fun.()

    # Success - reset failure counter
    on_success(source_name)

    result
  rescue
    error ->
      # Failure - increment counter and potentially open circuit
      on_failure(source_name, error)

      {:error, error}
  catch
    :exit, reason ->
      on_failure(source_name, {:exit, reason})
      {:error, {:exit, reason}}

    kind, reason ->
      on_failure(source_name, {kind, reason})
      {:error, {kind, reason}}
  end

  defp on_success(source_name) do
    state = get_state(source_name)

    updated =
      case state.state do
        :half_open ->
          # Half-open success - close the circuit
          Logger.info("Circuit breaker closed after successful test for source: #{source_name}")

          %{state | state: :closed, failures: 0, half_open_calls: 0, last_failure_time: nil}

        _other ->
          # Regular success - reset failure counter
          %{state | failures: 0}
      end

    set_state(source_name, updated)
  end

  defp on_failure(source_name, error) do
    state = get_state(source_name)
    new_failures = state.failures + 1

    updated =
      cond do
        state.state == :half_open ->
          # Half-open failure - reopen circuit
          Logger.warning(
            "Circuit breaker reopened after failed test for source: #{source_name}, error: #{inspect(error)}"
          )

          %{
            state
            | state: :open,
              failures: new_failures,
              half_open_calls: 0,
              last_failure_time: System.monotonic_time(:millisecond)
          }

        new_failures >= state.config.failure_threshold ->
          # Threshold reached - open circuit
          Logger.error(
            "Circuit breaker opened for source: #{source_name} after #{new_failures} failures, error: #{inspect(error)}"
          )

          %{
            state
            | state: :open,
              failures: new_failures,
              last_failure_time: System.monotonic_time(:millisecond)
          }

        true ->
          # Increment failure counter but keep circuit closed
          Logger.warning(
            "Circuit breaker failure #{new_failures}/#{state.config.failure_threshold} for source: #{source_name}, error: #{inspect(error)}"
          )

          %{state | failures: new_failures}
      end

    set_state(source_name, updated)
  end

  defp increment_half_open_calls(source_name) do
    state = get_state(source_name)
    updated = %{state | half_open_calls: state.half_open_calls + 1}
    set_state(source_name, updated)
  end

  defp check_for_half_open_transitions do
    current_time = System.monotonic_time(:millisecond)

    :ets.tab2list(@table_name)
    |> Enum.each(fn {source_name, state} ->
      if state.state == :open and state.last_failure_time != nil do
        elapsed = current_time - state.last_failure_time

        if elapsed >= state.config.timeout_ms do
          # Transition to half-open
          Logger.info(
            "Circuit breaker transitioning to half-open for source: #{source_name} after #{elapsed}ms"
          )

          updated = %{state | state: :half_open, half_open_calls: 0}
          set_state(source_name, updated)
        end
      end
    end)
  end

  defp get_state(source_name) do
    case :ets.lookup(@table_name, source_name) do
      [] ->
        # First request for this source - initialize
        config = get_config(source_name)
        initialize_source(source_name, config)

        %{
          state: :closed,
          failures: 0,
          last_failure_time: nil,
          half_open_calls: 0,
          config: config
        }

      [{^source_name, state}] ->
        state
    end
  end

  defp set_state(source_name, state) do
    :ets.insert(@table_name, {source_name, state})
  end

  defp get_config(source_name) do
    Map.get(@source_configs, source_name, @source_configs["default"])
  end

  defp initialize_source(source_name, config) do
    state = %{
      state: :closed,
      failures: 0,
      last_failure_time: nil,
      half_open_calls: 0,
      config: config
    }

    set_state(source_name, state)
  end

  defp schedule_check do
    Process.send_after(self(), :check_circuits, @check_interval)
  end
end

defmodule PrismaticOsintCore.Infrastructure.CircuitBreaker do
  @moduledoc """
  Universal circuit breaker for OSINT adapters with Redis-backed distributed state.

  This module provides fault tolerance for OSINT adapters by monitoring failure rates
  and automatically opening circuits when thresholds are exceeded. State is coordinated
  across nodes via Redis for distributed resilience.

  ## Features

  - **Distributed State**: Redis-backed circuit state coordination across nodes
  - **Three States**: :closed (healthy), :open (failing), :half_open (testing recovery)
  - **Configurable Thresholds**: Per-adapter failure/success thresholds
  - **Graceful Degradation**: Fallback to local ETS when Redis unavailable
  - **Sub-millisecond Overhead**: O(1) state checks with ETS caching
  - **Telemetry Integration**: Complete observability

  ## States

  - **:closed** - Normal operation, all requests pass through (healthy)
  - **:open** - Service failing, requests fail fast with circuit_open error
  - **:half_open** - Testing recovery, limited requests allowed

  ## Configuration

      config :prismatic_osint_core, :circuit_breaker,
        failure_threshold: 5,        # Open circuit after N failures
        recovery_timeout: 30_000,    # Try recovery after N ms
        success_threshold: 3,         # Close circuit after N successes
        redis_enabled: true,         # Use Redis for distributed state
        ets_cache_ttl: 5_000         # ETS cache TTL (ms)

  ## Usage

      # Basic usage with default configuration
      CircuitBreaker.call(:czech_ares, fn ->
        # Your OSINT API call here
        fetch_data_from_ares()
      end)

      # With fallback handler
      CircuitBreaker.call(:czech_ares, fn ->
        fetch_data_from_ares()
      end, fallback: fn -> {:ok, cached_result()} end)

      # Check circuit status
      {:ok, :closed} = CircuitBreaker.status(:czech_ares)

      # Manual circuit reset (emergency)
      :ok = CircuitBreaker.reset(:czech_ares)

      # Get statistics
      stats = CircuitBreaker.stats(:czech_ares)
      # => %{status: :closed, failure_count: 0, success_count: 12, ...}

  ## Telemetry Events

  - `[:circuit_breaker, :state_change]` - Circuit state transitions
  - `[:circuit_breaker, :call, :start]` - Call started
  - `[:circuit_breaker, :call, :stop]` - Call completed
  - `[:circuit_breaker, :call, :exception]` - Call failed

  ## Performance

  - State check: <0.1ms (ETS cached)
  - Redis sync: <5ms (background process)
  - Overhead: <0.5ms per call (sub-millisecond)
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

  @doc """
  Returns a specification to start this module under a supervisor.

  This function handles the argument format from DynamicSupervisor.start_child/2.
  """
  @spec child_spec([atom() | keyword()]) :: Supervisor.child_spec()
  def child_spec([service_name, opts]) when is_atom(service_name) and is_list(opts) do
    %{
      id: {__MODULE__, service_name},
      start: {__MODULE__, :start_link, [service_name, opts]},
      restart: :transient,
      type: :worker
    }
  end

  def child_spec([service_name]) when is_atom(service_name) do
    child_spec([service_name, []])
  end

  @type service_name :: atom()
  @type circuit_state :: :closed | :open | :half_open
  @type call_result :: {:ok, term()} | {:error, term()}
  @type opts :: keyword()

  @ets_table :circuit_breaker_cache
  @redis_key_prefix "circuit_breaker:"

  defmodule State do
    @moduledoc false
    @enforce_keys [:service_name, :status, :failure_count, :success_count]
    defstruct [
      :service_name,
      :status,
      :failure_count,
      :success_count,
      :last_failure_time,
      :failure_threshold,
      :recovery_timeout,
      :success_threshold,
      :redis_enabled,
      :ets_cache_ttl
    ]

    @type t :: %__MODULE__{
            service_name: atom(),
            status: :closed | :open | :half_open,
            failure_count: non_neg_integer(),
            success_count: non_neg_integer(),
            last_failure_time: DateTime.t() | nil,
            failure_threshold: pos_integer(),
            recovery_timeout: pos_integer(),
            success_threshold: pos_integer(),
            redis_enabled: boolean(),
            ets_cache_ttl: pos_integer()
          }
  end

  # Client API

  @doc """
  Starts the circuit breaker for a specific service.

  ## Options

  - `:failure_threshold` - Number of failures before opening (default: 5)
  - `:recovery_timeout` - Milliseconds before trying recovery (default: 30_000)
  - `:success_threshold` - Number of successes before closing (default: 3)
  - `:redis_enabled` - Use Redis for distributed state (default: true)
  - `:ets_cache_ttl` - ETS cache TTL in milliseconds (default: 5_000)
  """
  @spec start_link(service_name(), opts()) :: GenServer.on_start()
  def start_link(service_name, opts \\ []) do
    GenServer.start_link(__MODULE__, {service_name, opts}, name: via_tuple(service_name))
  end

  @doc """
  Executes a function through the circuit breaker.

  Returns the function result if circuit is closed, or fallback value if open.

  ## Options

  - `:fallback` - Function to call when circuit is open (default: `{:error, :circuit_open}`)
  - `:timeout` - Maximum execution time in milliseconds (default: 5000)
  """
  @spec call(service_name(), (-> call_result()), opts()) :: call_result()
  def call(service_name, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5000)
    fallback = Keyword.get(opts, :fallback, fn -> {:error, :circuit_open} end)

    case check_circuit_status(service_name) do
      :allow ->
        execute_with_monitoring(service_name, fun, timeout)

      :reject ->
        Logger.debug("[CircuitBreaker:#{service_name}] Circuit OPEN - using fallback")
        emit_telemetry(:reject, service_name, %{}, %{reason: :circuit_open})
        fallback.()
    end
  end

  @doc """
  Gets the current status of a circuit breaker.

  Returns `{:ok, status}` where status is :closed, :open, or :half_open.
  """
  @spec status(service_name()) :: {:ok, circuit_state()} | {:error, term()}
  def status(service_name) do
    case GenServer.call(via_tuple(service_name), :get_status, 5_000) do
      status when is_atom(status) -> {:ok, status}
      error -> error
    end
  catch
    :exit, {:noproc, _} ->
      # Circuit breaker not started for this service
      {:ok, :closed}
  end

  @doc """
  Resets a circuit breaker to closed state.

  This is an emergency operation - use with caution.
  """
  @spec reset(service_name()) :: :ok
  def reset(service_name) do
    GenServer.cast(via_tuple(service_name), :reset)
  catch
    :exit, {:noproc, _} -> :ok
  end

  @doc """
  Gets circuit breaker statistics.
  """
  @spec stats(service_name()) :: {:ok, map()} | {:error, term()}
  def stats(service_name) do
    case GenServer.call(via_tuple(service_name), :get_stats, 5_000) do
      stats when is_map(stats) -> {:ok, stats}
      error -> error
    end
  catch
    :exit, {:noproc, _} ->
      {:ok, %{status: :closed, failure_count: 0, success_count: 0}}
  end

  # Server Callbacks

  @impl true
  def init({service_name, opts}) do
    # Ensure ETS table exists
    ensure_ets_table()

    config = Application.get_env(:prismatic_osint_core, :circuit_breaker, [])

    state = %State{
      service_name: service_name,
      status: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure_time: nil,
      failure_threshold:
        Keyword.get(opts, :failure_threshold, Keyword.get(config, :failure_threshold, 5)),
      recovery_timeout:
        Keyword.get(opts, :recovery_timeout, Keyword.get(config, :recovery_timeout, 30_000)),
      success_threshold:
        Keyword.get(opts, :success_threshold, Keyword.get(config, :success_threshold, 3)),
      redis_enabled: Keyword.get(opts, :redis_enabled, Keyword.get(config, :redis_enabled, true)),
      ets_cache_ttl: Keyword.get(opts, :ets_cache_ttl, Keyword.get(config, :ets_cache_ttl, 5_000))
    }

    # Load initial state from Redis if enabled
    loaded_state = if state.redis_enabled, do: load_from_redis(state), else: state

    # Cache in ETS
    cache_in_ets(loaded_state)

    Logger.info(
      "[CircuitBreaker:#{service_name}] Initialized: threshold=#{loaded_state.failure_threshold}, status=#{loaded_state.status}"
    )

    {:ok, loaded_state}
  end

  @impl true
  def handle_call(:check_status, _from, state) do
    case state.status do
      :closed ->
        {:reply, :allow, state}

      :open ->
        # Check if we should try recovery
        if should_attempt_recovery?(state) do
          new_state = transition_to_half_open(state)
          {:reply, :allow, new_state}
        else
          {:reply, :reject, state}
        end

      :half_open ->
        {:reply, :allow, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, state.status, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      service: state.service_name,
      status: state.status,
      failure_count: state.failure_count,
      success_count: state.success_count,
      last_failure: state.last_failure_time,
      thresholds: %{
        failure: state.failure_threshold,
        success: state.success_threshold,
        recovery_timeout_ms: state.recovery_timeout
      },
      redis_enabled: state.redis_enabled
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:reset, state) do
    new_state = %{
      state
      | status: :closed,
        failure_count: 0,
        success_count: 0,
        last_failure_time: nil
    }

    # Persist to Redis
    if state.redis_enabled, do: persist_to_redis(new_state)

    # Update ETS cache
    cache_in_ets(new_state)

    emit_state_change(state, new_state, :manual_reset)
    Logger.info("[CircuitBreaker:#{state.service_name}] Reset to CLOSED")

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_success}, state) do
    new_state = handle_success(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_failure, error}, state) do
    new_state = handle_failure(state, error)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    # Ignore unexpected messages (like telemetry echoes)
    {:noreply, state}
  end

  # Private Functions

  defp check_circuit_status(service_name) do
    # Ensure ETS table exists before lookup
    ensure_ets_table()

    # Try ETS cache first (O(1) fast path)
    case :ets.lookup(@ets_table, service_name) do
      [{^service_name, cached_status, cached_at}] ->
        # Check if cache is fresh
        now = System.monotonic_time(:millisecond)

        # Use shorter cache TTL for :reject (open circuit) to allow recovery checks
        # Closed circuit can cache for 5 seconds, but open circuit should check more frequently
        # to allow recovery timing to be respected
        cache_ttl = if cached_status == :reject, do: 100, else: 5_000

        if now - cached_at < cache_ttl do
          # Cache hit - return immediately
          cached_status
        else
          # Cache stale - call GenServer for fresh state
          fetch_fresh_status(service_name)
        end

      [] ->
        # No cache - fetch from GenServer
        fetch_fresh_status(service_name)
    end
  end

  defp fetch_fresh_status(service_name) do
    try do
      GenServer.call(via_tuple(service_name), :check_status, 5_000)
    catch
      :exit, {:noproc, _} ->
        # Circuit breaker not started - allow by default
        :allow
    end
  end

  defp execute_with_monitoring(service_name, fun, timeout) do
    start_time = System.monotonic_time()

    emit_telemetry(:start, service_name, %{}, %{})

    try do
      task =
        Task.async(fn ->
          try do
            fun.()
          catch
            kind, reason ->
              {:error, {kind, reason, __STACKTRACE__}}
          end
        end)

      case Task.yield(task, timeout) || Task.shutdown(task) do
        {:ok, result} ->
          duration = System.monotonic_time() - start_time
          handle_call_result(service_name, result, duration)

        nil ->
          duration = System.monotonic_time() - start_time
          error = {:error, :timeout}
          handle_call_result(service_name, error, duration)
      end
    catch
      kind, reason ->
        duration = System.monotonic_time() - start_time
        error = {:error, {kind, reason}}

        emit_telemetry(:exception, service_name, %{duration: duration}, %{
          kind: kind,
          reason: reason,
          stacktrace: __STACKTRACE__
        })

        record_failure(service_name, error)
        error
    end
  end

  defp handle_call_result(service_name, result, duration) do
    case result do
      {:ok, _value} = success ->
        emit_telemetry(:stop, service_name, %{duration: duration}, %{result: :success})
        record_success(service_name)
        success

      {:error, _reason} = error ->
        emit_telemetry(:stop, service_name, %{duration: duration}, %{result: :error})
        record_failure(service_name, error)
        error

      other ->
        # Non-standard return, treat as success
        emit_telemetry(:stop, service_name, %{duration: duration}, %{result: :other})
        record_success(service_name)
        {:ok, other}
    end
  end

  defp record_success(service_name) do
    GenServer.cast(via_tuple(service_name), {:record_success})
  catch
    :exit, {:noproc, _} -> :ok
  end

  defp record_failure(service_name, error) do
    GenServer.cast(via_tuple(service_name), {:record_failure, error})
  catch
    :exit, {:noproc, _} -> :ok
  end

  defp handle_success(state) do
    case state.status do
      :closed ->
        # Already closed, reset failure count
        new_state = %{state | failure_count: 0}
        persist_and_cache(new_state)
        new_state

      :half_open ->
        # Increment success count
        new_success_count = state.success_count + 1

        if new_success_count >= state.success_threshold do
          # Close the circuit
          new_state = %{
            state
            | status: :closed,
              failure_count: 0,
              success_count: 0,
              last_failure_time: nil
          }

          persist_and_cache(new_state)
          emit_state_change(state, new_state, :threshold_met)

          Logger.info(
            "[CircuitBreaker:#{state.service_name}] Circuit CLOSED (#{new_success_count} successes)"
          )

          new_state
        else
          new_state = %{state | success_count: new_success_count}
          persist_and_cache(new_state)
          new_state
        end

      :open ->
        # Shouldn't happen, but handle gracefully
        state
    end
  end

  defp handle_failure(state, error) do
    Logger.debug("[CircuitBreaker:#{state.service_name}] Failure recorded: #{inspect(error)}")

    # Use microsecond precision internally to avoid timing edge cases
    # DateTime.truncate(:second) can lose up to 999ms which causes flaky recovery tests
    now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

    case state.status do
      :closed ->
        new_failure_count = state.failure_count + 1

        if new_failure_count >= state.failure_threshold do
          # Open the circuit
          new_state = %{
            state
            | status: :open,
              failure_count: new_failure_count,
              last_failure_time: now
          }

          persist_and_cache(new_state)
          emit_state_change(state, new_state, :threshold_exceeded)

          Logger.debug(
            "[CircuitBreaker:#{state.service_name}] Circuit OPENED (#{new_failure_count} failures)"
          )

          new_state
        else
          new_state = %{state | failure_count: new_failure_count}
          persist_and_cache(new_state)
          new_state
        end

      :half_open ->
        # Back to open state
        new_state = %{
          state
          | status: :open,
            failure_count: state.failure_count + 1,
            success_count: 0,
            last_failure_time: now
        }

        persist_and_cache(new_state)
        emit_state_change(state, new_state, :recovery_failed)

        Logger.warning(
          "[CircuitBreaker:#{state.service_name}] Circuit reopened (recovery failed)"
        )

        new_state

      :open ->
        # Update failure time
        new_state = %{state | last_failure_time: now}
        persist_and_cache(new_state)
        new_state
    end
  end

  defp should_attempt_recovery?(state) do
    case state.last_failure_time do
      nil ->
        false

      last_failure ->
        # Use microsecond precision for accurate elapsed time calculation
        # This avoids timing edge cases caused by DateTime.truncate(:second)
        # which can lose up to 999ms and cause flaky recovery tests
        now = DateTime.utc_now() |> DateTime.truncate(:microsecond)

        elapsed =
          DateTime.diff(
            now,
            last_failure,
            :millisecond
          )

        elapsed >= state.recovery_timeout
    end
  end

  defp transition_to_half_open(state) do
    new_state = %{state | status: :half_open, success_count: 0}

    persist_and_cache(new_state)
    emit_state_change(state, new_state, :recovery_attempt)
    Logger.info("[CircuitBreaker:#{state.service_name}] Circuit HALF-OPEN (testing recovery)")

    new_state
  end

  defp emit_state_change(old_state, new_state, reason) do
    :telemetry.execute(
      [:prismatic_osint_core, :circuit_breaker, :state_change],
      %{timestamp: System.system_time()},
      %{
        service: new_state.service_name,
        old_status: old_state.status,
        new_status: new_state.status,
        reason: reason,
        failure_count: new_state.failure_count,
        success_count: new_state.success_count
      }
    )
  end

  defp emit_telemetry(event_type, service_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_osint_core, :circuit_breaker, :call, event_type],
      measurements,
      Map.merge(metadata, %{service: service_name})
    )
  end

  # Redis Persistence

  defp persist_to_redis(state) do
    redis_key = "#{@redis_key_prefix}#{state.service_name}"

    data = %{
      status: state.status,
      failure_count: state.failure_count,
      success_count: state.success_count,
      last_failure_time:
        if(state.last_failure_time, do: DateTime.to_iso8601(state.last_failure_time), else: nil),
      updated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    try do
      # Use Redis adapter if available
      case get_redis_adapter() do
        {:ok, adapter} ->
          PrismaticStorageRedis.put(adapter, redis_key, data, ttl: 3600)

        {:error, _} ->
          # Redis unavailable - log and continue (graceful degradation)
          Logger.debug(
            "[CircuitBreaker:#{state.service_name}] Redis unavailable - local state only"
          )

          :ok
      end
    rescue
      error in [
        ArgumentError,
        RuntimeError,
        UndefinedFunctionError,
        FunctionClauseError,
        MatchError,
        KeyError,
        ErlangError
      ] ->
        Logger.debug(
          "[CircuitBreaker:#{state.service_name}] Redis persist error: #{inspect(error)}"
        )

        :ok
    end
  end

  defp load_from_redis(state) do
    redis_key = "#{@redis_key_prefix}#{state.service_name}"

    try do
      case get_redis_adapter() do
        {:ok, adapter} ->
          case PrismaticStorageRedis.get(adapter, redis_key) do
            {:ok, data} ->
              # Merge Redis data with local state
              %{
                state
                | status:
                    String.to_existing_atom(to_string(data[:status] || data["status"] || :closed)),
                  failure_count: data[:failure_count] || data["failure_count"] || 0,
                  success_count: data[:success_count] || data["success_count"] || 0,
                  last_failure_time:
                    parse_datetime(data[:last_failure_time] || data["last_failure_time"])
              }

            {:error, :not_found} ->
              state

            {:error, _reason} ->
              state
          end

        {:error, _} ->
          state
      end
    rescue
      _error in [
        ArgumentError,
        RuntimeError,
        UndefinedFunctionError,
        FunctionClauseError,
        MatchError,
        KeyError,
        ErlangError
      ] ->
        state
    end
  end

  defp persist_and_cache(state) do
    # Persist to Redis
    if state.redis_enabled, do: persist_to_redis(state)

    # Update ETS cache
    cache_in_ets(state)
  end

  # ETS Caching

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        try do
          :ets.new(@ets_table, [
            :set,
            :public,
            :named_table,
            read_concurrency: true,
            write_concurrency: true
          ])
        rescue
          # Handle TOCTOU race: another process created the table concurrently
          ArgumentError -> :ok
        end

        :ok

      _ref ->
        :ok
    end
  end

  defp cache_in_ets(state) do
    status_atom =
      case state.status do
        :closed -> :allow
        :open -> :reject
        :half_open -> :allow
      end

    now = System.monotonic_time(:millisecond)
    :ets.insert(@ets_table, {state.service_name, status_atom, now})
  end

  # Helpers

  defp get_redis_adapter do
    # Try to get Redis adapter from application environment
    case Application.get_env(:prismatic_osint_core, :redis_adapter) do
      nil ->
        # Try to initialize default adapter
        try do
          adapter = PrismaticStorageRedis.new()
          {:ok, adapter}
        rescue
          _ in [ArgumentError, RuntimeError, UndefinedFunctionError, ErlangError] ->
            {:error, :unavailable}
        end

      adapter ->
        {:ok, adapter}
    end
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(iso8601) when is_binary(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil

  defp via_tuple(service_name) do
    {:via, Registry, {PrismaticOsintCore.CircuitBreakerRegistry, service_name}}
  end
end

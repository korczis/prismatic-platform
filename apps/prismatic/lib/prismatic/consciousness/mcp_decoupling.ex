defmodule Prismatic.Consciousness.MCPDecoupling do
  @moduledoc """
  PROTOCOL 5: MCP DECOUPLING - Search Indexing Cascade Prevention

  Decouples MCP coordination from search indexing to prevent cascading
  reindexing loops when agents update shared state.

  This protocol prevents the MCP blackboard from triggering infinite
  search reindexing cascades when multiple agents update coordination state.

  ## Protection Mechanisms

  - **Indexing Rate Limiting**: Limit search index updates (max 10/sec)
  - **Cascade Detection**: Identify and break reindexing chains
  - **Update Debouncing**: Batch rapid state updates before indexing
  - **Indexing Circuit Breakers**: Pause indexing during high-frequency updates
  - **Selective Indexing**: Only index meaningful state changes

  ## Tactical Deployment

      # Enable MCP decoupling
      MCPDecoupling.enable()

      # Check if indexing should proceed
      MCPDecoupling.check_indexing(frame_id, update_type)

      # Monitor indexing cascades
      MCPDecoupling.monitor_cascades()
  """

  use GenServer
  require Logger

  # updates per second
  @max_indexing_rate 10
  # milliseconds
  @debounce_window 500
  # consecutive updates before cascade detected
  @cascade_threshold 5
  # 10 seconds
  @circuit_breaker_duration 10_000
  # Minimum change significance for indexing
  @significance_threshold 0.3

  defmodule State do
    @moduledoc false
    defstruct [
      :enabled,
      :indexing_rates,
      :pending_updates,
      :cascade_detections,
      :circuit_breakers,
      :last_indexed,
      :debounce_timers,
      :cascade_count
    ]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec enable() :: term()
  def enable do
    GenServer.call(__MODULE__, :enable, 30_000)
  end

  @spec disable() :: term()
  def disable do
    GenServer.call(__MODULE__, :disable, 30_000)
  end

  @doc """
  Check if a search indexing operation should proceed.

  Returns:
  - {:ok, :allowed} - Indexing is safe
  - {:ok, :debounced} - Update queued for batch indexing
  - {:error, :rate_limited} - Too many indexing operations
  - {:error, :cascade_detected} - Indexing cascade in progress
  - {:error, :circuit_breaker_active} - Indexing paused
  - {:error, :insignificant_change} - Change too small to index
  """
  @spec check_indexing(term(), term(), term()) :: term()
  def check_indexing(frame_id, update_type, opts \\ []) do
    GenServer.call(__MODULE__, {:check_indexing, frame_id, update_type, opts}, 30_000)
  end

  @doc """
  Track an indexing operation.
  """
  @spec track_indexing(term(), term()) :: term()
  def track_indexing(frame_id, update_type) do
    GenServer.cast(__MODULE__, {:track_indexing, frame_id, update_type})
  end

  @doc """
  Monitor indexing cascades.
  """
  @spec monitor_cascades() :: term()
  def monitor_cascades do
    GenServer.call(__MODULE__, :monitor_cascades, 30_000)
  end

  @doc """
  Get MCP decoupling statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Force flush pending updates (execute batch indexing).
  """
  @spec flush_pending() :: term()
  def flush_pending do
    GenServer.call(__MODULE__, :flush_pending, 30_000)
  end

  @doc """
  Emergency stop all indexing.
  """
  @spec emergency_stop() :: term()
  def emergency_stop do
    GenServer.call(__MODULE__, :emergency_stop, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("[MCPDecoupling] Initializing search indexing cascade prevention")

    state = %State{
      enabled: true,
      indexing_rates: %{},
      pending_updates: %{},
      cascade_detections: [],
      circuit_breakers: %{},
      last_indexed: %{},
      debounce_timers: %{},
      cascade_count: 0
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:enable, _from, state) do
    Logger.info("[MCPDecoupling] Protection ENABLED")
    {:reply, :ok, %{state | enabled: true}}
  end

  @impl true
  def handle_call(:disable, _from, state) do
    Logger.warning("[MCPDecoupling] Protection DISABLED - indexing cascades may occur")
    {:reply, :ok, %{state | enabled: false}}
  end

  @impl true
  def handle_call({:check_indexing, frame_id, update_type, opts}, _from, state) do
    if state.enabled do
      significance = Keyword.get(opts, :significance, 1.0)

      cond do
        # Check if circuit breaker is active
        circuit_breaker_active?(state, frame_id) ->
          Logger.warning("[MCPDecoupling] Circuit breaker active for: #{frame_id}")
          {:reply, {:error, :circuit_breaker_active}, state}

        # Check for indexing cascade
        cascade_detected?(state, frame_id) ->
          Logger.warning("[MCPDecoupling] Indexing cascade detected for: #{frame_id}")
          new_state = record_cascade(state, frame_id)
          {:reply, {:error, :cascade_detected}, new_state}

        # Check rate limiting
        rate_limited?(state, frame_id) ->
          Logger.warning("[MCPDecoupling] Rate limit exceeded for: #{frame_id}")
          {:reply, {:error, :rate_limited}, state}

        # Check change significance
        significance < @significance_threshold ->
          Logger.debug("[MCPDecoupling] Insignificant change, skipping index: #{frame_id}")
          {:reply, {:error, :insignificant_change}, state}

        # Check if should debounce
        should_debounce?(state, frame_id) ->
          new_state = queue_for_debounce(state, frame_id, update_type)
          {:reply, {:ok, :debounced}, new_state}

        # Indexing is safe
        true ->
          {:reply, {:ok, :allowed}, state}
      end
    else
      {:reply, {:ok, :allowed}, state}
    end
  end

  @impl true
  def handle_call(:monitor_cascades, _from, state) do
    now = System.monotonic_time(:millisecond)

    recent_cascades =
      state.cascade_detections
      |> Enum.filter(fn detection ->
        # Last minute
        now - detection.detected_at < 60_000
      end)
      |> length()

    active_circuit_breakers =
      state.circuit_breakers
      |> Enum.filter(fn {_id, timestamp} ->
        now - timestamp < @circuit_breaker_duration
      end)
      |> length()

    pending_updates_count =
      state.pending_updates
      |> Map.values()
      |> Enum.map(&length/1)
      |> Enum.sum()

    status =
      cond do
        recent_cascades > 10 -> :critical
        recent_cascades > 5 -> :warning
        recent_cascades > 0 -> :elevated
        true -> :normal
      end

    result = %{
      status: status,
      recent_cascades_1min: recent_cascades,
      total_cascade_count: state.cascade_count,
      active_circuit_breakers: active_circuit_breakers,
      pending_updates: pending_updates_count,
      debounce_timers_active: map_size(state.debounce_timers),
      max_indexing_rate: @max_indexing_rate
    }

    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      enabled: state.enabled,
      cascade_count: state.cascade_count,
      active_circuit_breakers: count_active_circuit_breakers(state),
      pending_updates: count_pending_updates(state),
      debounce_timers: map_size(state.debounce_timers),
      max_indexing_rate: @max_indexing_rate,
      debounce_window_ms: @debounce_window,
      cascade_threshold: @cascade_threshold,
      circuit_breaker_duration_ms: @circuit_breaker_duration
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:flush_pending, _from, state) do
    Logger.info("[MCPDecoupling] Flushing pending updates")

    # Process all pending updates
    updates_processed = count_pending_updates(state)

    # Clear pending updates and debounce timers
    new_state = %{state | pending_updates: %{}, debounce_timers: %{}}

    {:reply, {:ok, updates_processed}, new_state}
  end

  @impl true
  def handle_call(:emergency_stop, _from, state) do
    Logger.warning("[MCPDecoupling] EMERGENCY STOP - halting all indexing")

    now = System.monotonic_time(:millisecond)

    # Activate circuit breakers for all tracked frames
    new_circuit_breakers =
      state.indexing_rates
      |> Map.keys()
      |> Enum.map(fn frame_id -> {frame_id, now} end)
      |> Map.new()

    # Clear all pending updates
    new_state = %{
      state
      | circuit_breakers: new_circuit_breakers,
        pending_updates: %{},
        debounce_timers: %{}
    }

    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:track_indexing, frame_id, update_type}, state) do
    now = System.monotonic_time(:millisecond)

    # Update indexing rate
    new_indexing_rates =
      Map.update(
        state.indexing_rates,
        frame_id,
        [{update_type, now}],
        fn history ->
          # Keep last second of history
          recent =
            Enum.filter(history, fn {_type, timestamp} ->
              now - timestamp < 1_000
            end)

          [{update_type, now} | recent] |> Enum.take(20)
        end
      )

    # Update last indexed timestamp
    new_last_indexed = Map.put(state.last_indexed, frame_id, now)

    new_state = %{state | indexing_rates: new_indexing_rates, last_indexed: new_last_indexed}

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info({:debounce_flush, frame_id}, state) do
    # Flush pending updates for this frame
    case Map.get(state.pending_updates, frame_id) do
      nil ->
        {:noreply, state}

      pending ->
        Logger.debug(
          "[MCPDecoupling] Flushing debounced updates for: #{frame_id} (#{length(pending)} updates)"
        )

        # Remove from pending and debounce timers
        new_state = %{
          state
          | pending_updates: Map.delete(state.pending_updates, frame_id),
            debounce_timers: Map.delete(state.debounce_timers, frame_id)
        }

        # Track the batch indexing
        send(self(), {:track_indexing, frame_id, :batch})

        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:track_indexing, frame_id, update_type}, state) do
    # Internal tracking message
    new_state = track_indexing_internal(state, frame_id, update_type)
    {:noreply, new_state}
  end

  ## Private Functions

  defp circuit_breaker_active?(state, frame_id) do
    case Map.get(state.circuit_breakers, frame_id) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @circuit_breaker_duration
    end
  end

  defp cascade_detected?(state, frame_id) do
    case Map.get(state.indexing_rates, frame_id) do
      nil ->
        false

      history ->
        now = System.monotonic_time(:millisecond)

        # Count recent updates (last second)
        recent_count =
          Enum.count(history, fn {_type, timestamp} ->
            now - timestamp < 1_000
          end)

        recent_count >= @cascade_threshold
    end
  end

  defp rate_limited?(state, frame_id) do
    case Map.get(state.indexing_rates, frame_id) do
      nil ->
        false

      history ->
        now = System.monotonic_time(:millisecond)

        # Count updates in last second
        recent_count =
          Enum.count(history, fn {_type, timestamp} ->
            now - timestamp < 1_000
          end)

        recent_count >= @max_indexing_rate
    end
  end

  defp should_debounce?(state, frame_id) do
    case Map.get(state.last_indexed, frame_id) do
      nil ->
        false

      last_indexed ->
        now = System.monotonic_time(:millisecond)
        now - last_indexed < @debounce_window
    end
  end

  defp queue_for_debounce(state, frame_id, update_type) do
    now = System.monotonic_time(:millisecond)

    # Add to pending updates
    new_pending =
      Map.update(
        state.pending_updates,
        frame_id,
        [{update_type, now}],
        fn pending -> [{update_type, now} | pending] end
      )

    # Set/reset debounce timer
    new_debounce_timers =
      case Map.get(state.debounce_timers, frame_id) do
        nil ->
          # Create new timer
          timer_ref = Process.send_after(self(), {:debounce_flush, frame_id}, @debounce_window)
          Map.put(state.debounce_timers, frame_id, timer_ref)

        existing_timer ->
          # Cancel and recreate timer (reset debounce window)
          Process.cancel_timer(existing_timer)
          timer_ref = Process.send_after(self(), {:debounce_flush, frame_id}, @debounce_window)
          Map.put(state.debounce_timers, frame_id, timer_ref)
      end

    %{state | pending_updates: new_pending, debounce_timers: new_debounce_timers}
  end

  defp record_cascade(state, frame_id) do
    detection = %{
      frame_id: frame_id,
      detected_at: System.monotonic_time(:millisecond)
    }

    new_cascade_detections = [detection | state.cascade_detections] |> Enum.take(100)
    new_cascade_count = state.cascade_count + 1

    # Activate circuit breaker
    new_circuit_breakers =
      Map.put(
        state.circuit_breakers,
        frame_id,
        System.monotonic_time(:millisecond)
      )

    Logger.error(
      "[MCPDecoupling] Cascade #{new_cascade_count}: Activating circuit breaker for #{frame_id}"
    )

    %{
      state
      | cascade_detections: new_cascade_detections,
        cascade_count: new_cascade_count,
        circuit_breakers: new_circuit_breakers
    }
  end

  defp track_indexing_internal(state, frame_id, update_type) do
    now = System.monotonic_time(:millisecond)

    new_indexing_rates =
      Map.update(
        state.indexing_rates,
        frame_id,
        [{update_type, now}],
        fn history ->
          recent =
            Enum.filter(history, fn {_type, timestamp} ->
              now - timestamp < 1_000
            end)

          [{update_type, now} | recent] |> Enum.take(20)
        end
      )

    new_last_indexed = Map.put(state.last_indexed, frame_id, now)

    %{state | indexing_rates: new_indexing_rates, last_indexed: new_last_indexed}
  end

  defp count_active_circuit_breakers(state) do
    now = System.monotonic_time(:millisecond)

    state.circuit_breakers
    |> Enum.count(fn {_id, timestamp} ->
      now - timestamp < @circuit_breaker_duration
    end)
  end

  defp count_pending_updates(state) do
    state.pending_updates
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end
end

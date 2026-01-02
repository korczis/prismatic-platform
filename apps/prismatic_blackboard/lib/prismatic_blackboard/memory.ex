defmodule PrismaticBlackboard.Memory do
  @moduledoc """
  Biological Memory Management for Blackboard System.

  Implements a five-tier biological memory architecture inspired by human memory
  systems, using ETS for high-performance in-memory storage.

  ## Memory Tiers

  ### Hot Memory (Working Memory)
  - **Capacity**: Last 1 hour of data or 10,000 frames
  - **Access Time**: <1ms
  - **Use Case**: Active processing, real-time queries
  - **Eviction**: Age-based (1 hour) or LRU when capacity reached
  - **ETS Table**: Instance-specific (ordered_set, read_concurrency)

  ### Warm Memory (Short-term Memory)
  - **Capacity**: Last 24 hours or 100,000 frames
  - **Access Time**: <5ms
  - **Use Case**: Recent history, trend analysis
  - **Eviction**: Age-based (24 hours) or size-based
  - **ETS Table**: Instance-specific (ordered_set, read_concurrency)

  ### Cold Memory (Long-term Memory)
  - **Capacity**: Last 30 days or 1,000,000 frames
  - **Access Time**: <50ms
  - **Use Case**: Historical analysis, compliance
  - **Eviction**: Age-based (30 days) or size-based
  - **ETS Table**: Instance-specific (ordered_set, read_concurrency)

  ### Pattern Memory (Semantic Memory)
  - **Capacity**: Unlimited (patterns, not raw data)
  - **Access Time**: <10ms
  - **Use Case**: Learned patterns, frequent queries
  - **Eviction**: Relevance-based (rarely used patterns)
  - **ETS Table**: Instance-specific (set, read_concurrency)

  ### Statistics Memory (Procedural Memory)
  - **Capacity**: Unlimited (aggregated stats)
  - **Access Time**: <5ms
  - **Use Case**: Performance metrics, summaries
  - **Eviction**: Never (compact representation)
  - **ETS Table**: Instance-specific (set, read_concurrency)

  ## Memory Frame Structure

      %{
        id: "unique-frame-id",
        type: :task | :event | :result | :metric,
        data: %{...},
        created_at: ~U[2024-01-01 12:00:00Z],
        tier: :hot,
        access_count: 0,
        last_accessed: ~U[2024-01-01 12:00:00Z],
        metadata: %{...}
      }

  ## Breathing Cycles

  The memory system performs periodic "breathing cycles" to:
  - Move frames between tiers (hot → warm → cold)
  - Evict old or least-used frames
  - Extract patterns from cold memory
  - Update statistics
  - Compact and optimize storage

  **Default Frequency**: Every 5 minutes

  ## Usage Examples

      # Start memory system
      {:ok, pid} = Memory.start_link([])

      # Store frame in hot memory
      frame = %{
        id: "frame-123",
        type: :task,
        data: %{result: "success"},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
      :ok = Memory.put(pid, frame)

      # Retrieve frame
      {:ok, frame} = Memory.get(pid, "frame-123")

      # Trigger breathing cycle manually
      :ok = Memory.trigger_breathing_cycle(pid)

      # Get memory statistics
      stats = Memory.get_statistics(pid)
  """

  use GenServer
  require Logger

  alias PrismaticBlackboard.Telemetry

  @type memory_tier :: :hot | :warm | :cold | :pattern | :stats

  @type memory_frame :: %{
          required(:id) => String.t(),
          required(:type) => atom(),
          required(:data) => map(),
          required(:created_at) => DateTime.t(),
          optional(:tier) => memory_tier(),
          optional(:access_count) => non_neg_integer(),
          optional(:last_accessed) => DateTime.t(),
          optional(:metadata) => map()
        }

  @type memory_statistics :: %{
          hot_count: non_neg_integer(),
          warm_count: non_neg_integer(),
          cold_count: non_neg_integer(),
          pattern_count: non_neg_integer(),
          stats_count: non_neg_integer(),
          total_count: non_neg_integer(),
          total_memory_bytes: non_neg_integer(),
          breathing_cycles: non_neg_integer(),
          last_breathing_cycle: DateTime.t() | nil
        }

  # Tier Capacity Limits
  @hot_max_frames 10_000
  @warm_max_frames 100_000
  @cold_max_frames 1_000_000

  # Tier Age Limits (seconds)
  # 1 hour
  @hot_max_age 3600
  # 24 hours
  @warm_max_age 86_400
  # 30 days
  @cold_max_age 2_592_000

  # Breathing Cycle Interval (milliseconds)
  # 5 minutes
  @breathing_interval 300_000

  defmodule State do
    @moduledoc false
    defstruct breathing_cycles: 0,
              last_breathing_cycle: nil,
              breathing_timer: nil,
              tables: %{}
  end

  # Client API

  @doc """
  Start the memory system.

  ## Options
  - `:name` - Registered name for the GenServer (default: `__MODULE__`)
  - `:breathing_interval` - Breathing cycle interval in ms (default: 300_000)
  - `:table_prefix` - Custom prefix for ETS table names (default: auto-generated)

  ## Examples

      {:ok, pid} = Memory.start_link([])
      {:ok, pid} = Memory.start_link(name: :my_blackboard)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> State.start_link(arg_1)
    result

    iex> State.start_link(arg_2)
    result

    iex> State.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Store a memory frame.

  The frame will be stored in the hot tier by default. During breathing cycles,
  it may be moved to warm or cold tiers based on age.

  ## Examples

      frame = %{
        id: "task-123",
        type: :task,
        data: %{status: "completed"},
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
      :ok = Memory.put(pid, frame)
  """
  @spec put(GenServer.server(), memory_frame()) :: :ok | {:error, term()}
  @doc """
  Executes put.

    iex> State.put(arg_1, arg_1)
    result

    iex> State.put(arg_2, arg_2)
    result

    iex> State.put(arg_3, arg_3)
    result
  """
  def put(server, frame) do
    GenServer.call(server, {:put, frame}, 30_000)
  end

  @doc """
  Retrieve a memory frame by ID.

  Searches all tiers (hot → warm → cold → pattern) until found.
  Updates access count and last_accessed timestamp.

  ## Examples

      {:ok, frame} = Memory.get(pid, "task-123")
      {:error, :not_found} = Memory.get(pid, "nonexistent")
  """
  @spec get(GenServer.server(), String.t()) :: {:ok, memory_frame()} | {:error, :not_found}
  @doc """
  Executes get.

    iex> State.get(arg_1, "id_1")
    result

    iex> State.get(arg_2, "id_2")
    result

    iex> State.get(arg_3, "id_3")
    result
  """
  def get(server, id) do
    GenServer.call(server, {:get, id}, 30_000)
  end

  @doc """
  Delete a memory frame by ID.

  ## Examples

      :ok = Memory.delete(pid, "task-123")
  """
  @spec delete(GenServer.server(), String.t()) :: :ok
  @doc """
  Executes delete.

    iex> State.delete(arg_1, "id_1")
    result

    iex> State.delete(arg_2, "id_2")
    result

    iex> State.delete(arg_3, "id_3")
    result
  """
  def delete(server, id) do
    GenServer.call(server, {:delete, id}, 30_000)
  end

  @doc """
  Trigger a breathing cycle manually.

  Breathing cycles normally run automatically every 5 minutes.

  ## Examples

      :ok = Memory.trigger_breathing_cycle(pid)
  """
  @spec trigger_breathing_cycle(GenServer.server()) :: :ok
  @doc """
  Executes trigger breathing cycle.

    iex> State.trigger_breathing_cycle(arg_1)
    result

    iex> State.trigger_breathing_cycle(arg_2)
    result

    iex> State.trigger_breathing_cycle(arg_3)
    result
  """
  def trigger_breathing_cycle(server) do
    GenServer.cast(server, :breathing_cycle)
  end

  @doc """
  Get memory system statistics.

  ## Examples

      stats = Memory.get_statistics(pid)
      IO.inspect(stats.hot_count)
      IO.inspect(stats.total_memory_bytes)
  """
  @spec get_statistics(GenServer.server()) :: memory_statistics()
  @doc """
  Gets statistics given server.

    iex> State.get_statistics(arg_1)
    {:ok, result}

    iex> State.get_statistics(arg_2)
    {:ok, result}

    iex> State.get_statistics(arg_3)
    {:ok, result}
  """
  def get_statistics(server) do
    GenServer.call(server, :get_statistics, 30_000)
  end

  @doc """
  Clear all memory tiers (WARNING: destructive operation).

  ## Examples

      :ok = Memory.clear_all(pid)
  """
  @spec clear_all(GenServer.server()) :: :ok
  @doc """
  Executes clear all.

    iex> State.clear_all(arg_1)
    result

    iex> State.clear_all(arg_2)
    result

    iex> State.clear_all(arg_3)
    result
  """
  def clear_all(server) do
    GenServer.call(server, :clear_all, 30_000)
  end

  @doc """
  Get the ETS table references for this Memory instance.

  Returns a map with keys `:hot`, `:warm`, `:cold`, `:pattern`, `:stats`
  mapping to the actual ETS table atoms.

  Primarily useful for testing and debugging.

  ## Examples

      tables = Memory.get_tables(pid)
      :ets.lookup(tables.hot, "frame-id")
  """
  @spec get_tables(GenServer.server()) :: %{atom() => atom()}
  @doc """
  Gets tables given server.

    iex> State.get_tables(arg_1)
    {:ok, result}

    iex> State.get_tables(arg_2)
    {:ok, result}

    iex> State.get_tables(arg_3)
    {:ok, result}
  """
  def get_tables(server) do
    GenServer.call(server, :get_tables, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    # Generate unique table names based on prefix or PID
    table_prefix = Keyword.get(opts, :table_prefix) || generate_table_prefix()

    tables = %{
      hot: :"blackboard_hot_#{table_prefix}",
      warm: :"blackboard_warm_#{table_prefix}",
      cold: :"blackboard_cold_#{table_prefix}",
      pattern: :"blackboard_pattern_#{table_prefix}",
      stats: :"blackboard_stats_#{table_prefix}"
    }

    # Create ETS tables for each memory tier with unique names
    :ets.new(tables.hot, [:ordered_set, :named_table, :public, read_concurrency: true])
    :ets.new(tables.warm, [:ordered_set, :named_table, :public, read_concurrency: true])
    :ets.new(tables.cold, [:ordered_set, :named_table, :public, read_concurrency: true])
    :ets.new(tables.pattern, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(tables.stats, [:set, :named_table, :public, read_concurrency: true])

    # Schedule first breathing cycle
    breathing_interval = Keyword.get(opts, :breathing_interval, @breathing_interval)
    timer = Process.send_after(self(), :breathing_cycle, breathing_interval)

    state = %State{
      breathing_timer: timer,
      last_breathing_cycle: nil,
      breathing_cycles: 0,
      tables: tables
    }

    Logger.info("Blackboard Memory system started",
      tables: Map.values(tables)
    )

    {:ok, state}
  end

  defp generate_table_prefix do
    # Generate unique prefix based on process PID and timestamp
    pid_str = self() |> :erlang.pid_to_list() |> to_string() |> String.replace(~r/[<>.]/, "_")
    "#{pid_str}_#{System.unique_integer([:positive, :monotonic])}"
  end

  @impl true
  def handle_call({:put, frame}, _from, state) do
    result =
      Telemetry.measure(
        [:blackboard, :memory, :put],
        fn ->
          frame_with_metadata =
            frame
            |> Map.put(:tier, :hot)
            |> Map.put(:access_count, 0)
            |> Map.put(:last_accessed, DateTime.utc_now() |> DateTime.truncate(:second))
            |> Map.put_new(:created_at, DateTime.utc_now() |> DateTime.truncate(:second))

          :ets.insert(state.tables.hot, {frame_with_metadata.id, frame_with_metadata})
          :ok
        end,
        %{tier: :hot}
      )

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get, id}, _from, state) do
    result =
      Telemetry.measure(
        [:blackboard, :memory, :get],
        fn ->
          # Search tiers in order: hot → warm → cold → pattern
          case find_in_tiers(id, [:hot, :warm, :cold, :pattern], state.tables) do
            {:ok, frame, tier} ->
              # Update access metadata
              updated_frame =
                frame
                |> Map.update(:access_count, 1, &(&1 + 1))
                |> Map.put(:last_accessed, DateTime.utc_now() |> DateTime.truncate(:second))

              # Write back to same tier
              table = tier_to_table(tier, state.tables)
              :ets.insert(table, {id, updated_frame})

              {:ok, updated_frame}

            :not_found ->
              {:error, :not_found}
          end
        end,
        %{}
      )

    {:reply, result, state}
  end

  @impl true
  def handle_call({:delete, id}, _from, state) do
    # Delete from all tiers
    :ets.delete(state.tables.hot, id)
    :ets.delete(state.tables.warm, id)
    :ets.delete(state.tables.cold, id)
    :ets.delete(state.tables.pattern, id)

    {:reply, :ok, state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> State.handle_call(arg_1, arg_1, %{})
    result

    iex> State.handle_call(arg_2, arg_2, %{})
    result

    iex> State.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      hot_count: :ets.info(state.tables.hot, :size),
      warm_count: :ets.info(state.tables.warm, :size),
      cold_count: :ets.info(state.tables.cold, :size),
      pattern_count: :ets.info(state.tables.pattern, :size),
      stats_count: :ets.info(state.tables.stats, :size),
      total_count:
        :ets.info(state.tables.hot, :size) + :ets.info(state.tables.warm, :size) +
          :ets.info(state.tables.cold, :size),
      total_memory_bytes:
        :ets.info(state.tables.hot, :memory) + :ets.info(state.tables.warm, :memory) +
          :ets.info(state.tables.cold, :memory) + :ets.info(state.tables.pattern, :memory) +
          :ets.info(state.tables.stats, :memory),
      breathing_cycles: state.breathing_cycles,
      last_breathing_cycle: state.last_breathing_cycle
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear_all, _from, state) do
    :ets.delete_all_objects(state.tables.hot)
    :ets.delete_all_objects(state.tables.warm)
    :ets.delete_all_objects(state.tables.cold)
    :ets.delete_all_objects(state.tables.pattern)
    :ets.delete_all_objects(state.tables.stats)

    Logger.warning("Blackboard Memory: All tiers cleared")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_tables, _from, state) do
    {:reply, state.tables, state}
  end

  @impl true
  @spec handle_cast(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> State.handle_cast(:value, %{})
    result

    iex> State.handle_cast(:value, %{})
    result

    iex> State.handle_cast(:value, %{})
    result
  """
  def handle_cast(:breathing_cycle, state) do
    send(self(), :breathing_cycle)
    {:noreply, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result
  """
  def handle_info(:breathing_cycle, state) do
    start_time = System.monotonic_time(:nanosecond)

    # Perform breathing cycle operations
    perform_breathing_cycle(state.tables)

    duration = System.monotonic_time(:nanosecond) - start_time

    Logger.debug("Breathing cycle completed",
      duration_ms: div(duration, 1_000_000),
      cycle: state.breathing_cycles + 1
    )

    # Schedule next breathing cycle
    timer = Process.send_after(self(), :breathing_cycle, @breathing_interval)

    new_state = %{
      state
      | breathing_cycles: state.breathing_cycles + 1,
        last_breathing_cycle: DateTime.utc_now() |> DateTime.truncate(:second),
        breathing_timer: timer
    }

    {:noreply, new_state}
  end

  # Private Functions

  defp find_in_tiers(id, tiers, tables) do
    Enum.reduce_while(tiers, :not_found, fn tier, _acc ->
      table = tier_to_table(tier, tables)

      case :ets.lookup(table, id) do
        [{^id, frame}] -> {:halt, {:ok, frame, tier}}
        [] -> {:cont, :not_found}
      end
    end)
  end

  defp tier_to_table(:hot, tables), do: tables.hot
  defp tier_to_table(:warm, tables), do: tables.warm
  defp tier_to_table(:cold, tables), do: tables.cold
  defp tier_to_table(:pattern, tables), do: tables.pattern
  defp tier_to_table(:stats, tables), do: tables.stats

  defp perform_breathing_cycle(tables) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # 1. Move aged frames: hot → warm
    move_aged_frames(:hot, :warm, @hot_max_age, now, tables)

    # 2. Move aged frames: warm → cold
    move_aged_frames(:warm, :cold, @warm_max_age, now, tables)

    # 3. Evict old frames from cold
    evict_old_frames(:cold, @cold_max_age, now, tables)

    # 4. Enforce capacity limits
    enforce_capacity_limit(:hot, @hot_max_frames, tables)
    enforce_capacity_limit(:warm, @warm_max_frames, tables)
    enforce_capacity_limit(:cold, @cold_max_frames, tables)

    # 5. Extract patterns from cold memory (future enhancement)
    # extract_patterns()

    # 6. Update statistics
    update_statistics(tables)

    Telemetry.execute([:blackboard, :memory, :breathing], %{}, %{})
  end

  defp move_aged_frames(from_tier, to_tier, max_age_seconds, now, tables) do
    from_table = tier_to_table(from_tier, tables)
    to_table = tier_to_table(to_tier, tables)

    cutoff_time = DateTime.add(now, -max_age_seconds, :second)

    # Find frames older than cutoff
    aged_frames =
      :ets.tab2list(from_table)
      |> Enum.filter(fn {_id, frame} ->
        created_at = Map.get(frame, :created_at)
        created_at != nil and DateTime.compare(created_at, cutoff_time) == :lt
      end)

    # Move frames to next tier
    Enum.each(aged_frames, fn {id, frame} ->
      updated_frame = Map.put(frame, :tier, to_tier)
      :ets.insert(to_table, {id, updated_frame})
      :ets.delete(from_table, id)
    end)

    moved_count = length(aged_frames)

    if moved_count > 0 do
      Logger.debug("Breathing cycle: Moved frames",
        from: from_tier,
        to: to_tier,
        count: moved_count
      )
    end

    moved_count
  end

  defp evict_old_frames(tier, max_age_seconds, now, tables) do
    table = tier_to_table(tier, tables)
    cutoff_time = DateTime.add(now, -max_age_seconds, :second)

    # Find frames older than cutoff
    old_frames =
      :ets.tab2list(table)
      |> Enum.filter(fn {_id, frame} ->
        created_at = Map.get(frame, :created_at)
        created_at != nil and DateTime.compare(created_at, cutoff_time) == :lt
      end)

    # Delete old frames
    Enum.each(old_frames, fn {id, _frame} ->
      :ets.delete(table, id)
    end)

    evicted_count = length(old_frames)

    if evicted_count > 0 do
      Logger.info("Breathing cycle: Evicted old frames",
        tier: tier,
        count: evicted_count
      )
    end

    evicted_count
  end

  defp enforce_capacity_limit(tier, max_frames, tables) do
    table = tier_to_table(tier, tables)
    current_size = :ets.info(table, :size)

    if current_size > max_frames do
      excess = current_size - max_frames

      # Get oldest frames (by created_at)
      frames_to_evict =
        :ets.tab2list(table)
        |> Enum.sort_by(fn {_id, frame} -> Map.get(frame, :created_at) end, DateTime)
        |> Enum.take(excess)

      # Delete oldest frames
      Enum.each(frames_to_evict, fn {id, _frame} ->
        :ets.delete(table, id)
      end)

      Logger.info("Breathing cycle: Enforced capacity limit",
        tier: tier,
        evicted: excess,
        limit: max_frames
      )

      excess
    else
      0
    end
  end

  defp update_statistics(tables) do
    # Update global statistics in stats tier
    stats = %{
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      hot_count: :ets.info(tables.hot, :size),
      warm_count: :ets.info(tables.warm, :size),
      cold_count: :ets.info(tables.cold, :size),
      total_memory_bytes:
        :ets.info(tables.hot, :memory) + :ets.info(tables.warm, :memory) +
          :ets.info(tables.cold, :memory)
    }

    :ets.insert(tables.stats, {:global_stats, stats})
  end

  @impl true
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> State.terminate(arg_1, %{})
    result

    iex> State.terminate(arg_2, %{})
    result

    iex> State.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("Blackboard Memory shutting down", reason: reason, cycles: state.breathing_cycles)

    # Cancel breathing timer
    if state.breathing_timer do
      Process.cancel_timer(state.breathing_timer)
    end

    # ETS tables are automatically cleaned up when process terminates
    :ok
  end
end

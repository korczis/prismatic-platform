defmodule Prismatic.Investigations.CoordinatorCache do
  @moduledoc """
  ETS-based fallback cache for RunCoordinator resilience.

  Provides graceful degradation when MCP Blackboard is unavailable,
  ensuring investigation runs can continue with local state management.

  ## Architecture

  ```
  RunCoordinator (GenServer)
       │
       ├──> MCP Blackboard (Primary) ──> HTTP API
       │                                   │
       │                                   ▼
       │                                [TIMEOUT/FAILURE]
       │                                   │
       └──> CoordinatorCache (Fallback) ──┘
            └──> ETS :bag table (fast local storage)
  ```

  ## Performance Characteristics

  - **Read latency**: <1ms (ETS lookup)
  - **Write latency**: <1ms (ETS insert)
  - **Switching time**: <10ms (fallback activation)
  - **Memory overhead**: ~2KB per run
  - **Concurrency**: Read-optimized with write_concurrency

  ## Usage

      # Initialize cache for a run
      :ok = CoordinatorCache.init_cache(run_id)

      # Store run state
      :ok = CoordinatorCache.put_state(run_id, state_map)

      # Retrieve run state
      {:ok, state} = CoordinatorCache.get_state(run_id)

      # Store IR result
      :ok = CoordinatorCache.put_result(run_id, agent_id, result_data)

      # Get all results
      {:ok, results} = CoordinatorCache.get_results(run_id)

      # Cleanup when run completes
      :ok = CoordinatorCache.cleanup_cache(run_id)

  ## Resilience Patterns

  1. **Automatic Fallback**: RunCoordinator automatically switches to ETS on MCP failure
  2. **State Restoration**: PostgreSQL → ETS sync on coordinator restart
  3. **Memory Bounds**: Automatic cleanup on run completion
  4. **Concurrent Access**: Multiple coordinators can run simultaneously
  """

  require Logger

  @type run_id :: Ecto.UUID.t()
  @type agent_id :: String.t()
  @type state :: map()
  @type result :: map()

  @table_name :investigations_coordinator_cache
  @max_results_per_run 1000

  ## Public API

  @doc """
  Initialize ETS cache table.

  Creates a global ETS table for all coordinator caches.
  Should be called on application startup.

  ## Examples

      iex> CoordinatorCache.init()
      :ok
  """
  @spec init() :: :ok
  def init do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [
          :bag,
          :named_table,
          :public,
          read_concurrency: true,
          write_concurrency: true
        ])

        Logger.info("[CoordinatorCache] Global cache table initialized")
        :ok

      _existing ->
        Logger.debug("[CoordinatorCache] Cache table already exists")
        :ok
    end
  end

  @doc """
  Initialize cache for specific run.

  Creates initial cache entries for run tracking.

  ## Examples

      iex> CoordinatorCache.init_cache("abc-123")
      :ok
  """
  @spec init_cache(run_id()) :: :ok
  def init_cache(run_id) do
    ensure_table_exists()

    # Insert initialization marker
    :ets.insert(
      @table_name,
      {{run_id, :initialized}, DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    :ets.insert(@table_name, {{run_id, :result_count}, 0})

    Logger.info("[CoordinatorCache] Cache initialized for run: #{run_id}")
    :ok
  end

  @doc """
  Store run state in cache.

  Replaces existing state with new state.

  ## Examples

      iex> CoordinatorCache.put_state(run_id, %{status: :collecting, progress: 50})
      :ok
  """
  @spec put_state(run_id(), state()) :: :ok
  def put_state(run_id, state) when is_map(state) do
    ensure_table_exists()

    # Delete old state entries
    :ets.match_delete(@table_name, {{run_id, :state}, :_})

    # Insert new state
    :ets.insert(@table_name, {{run_id, :state}, state})

    Logger.debug("[CoordinatorCache] State stored for run: #{run_id}")
    :ok
  end

  @doc """
  Retrieve run state from cache.

  ## Returns
    - `{:ok, state}` - State found
    - `{:error, :not_found}` - No state in cache

  ## Examples

      iex> CoordinatorCache.get_state(run_id)
      {:ok, %{status: :collecting, progress: 50}}
  """
  @spec get_state(run_id()) :: {:ok, state()} | {:error, :not_found}
  def get_state(run_id) do
    case :ets.lookup(@table_name, {run_id, :state}) do
      [{{^run_id, :state}, state}] ->
        {:ok, state}

      [] ->
        {:error, :not_found}

      multiple when is_list(multiple) ->
        # Should only be one state, take most recent
        [{{^run_id, :state}, state} | _] = multiple
        Logger.warning("[CoordinatorCache] Multiple states found for run: #{run_id}, using first")
        {:ok, state}
    end
  end

  @doc """
  Store IR result in cache.

  Automatically enforces max results limit per run.

  ## Examples

      iex> CoordinatorCache.put_result(run_id, "osint-1", %{data: "..."})
      :ok
  """
  @spec put_result(run_id(), agent_id(), result()) :: :ok | {:error, :limit_exceeded}
  def put_result(run_id, agent_id, result) when is_map(result) do
    ensure_table_exists()

    # Check result count limit
    current_count = get_result_count(run_id)

    if current_count >= @max_results_per_run do
      Logger.error("[CoordinatorCache] Result limit exceeded for run: #{run_id}")
      {:error, :limit_exceeded}
    else
      # Insert result with timestamp
      result_entry = %{
        agent_id: agent_id,
        result: result,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      :ets.insert(@table_name, {{run_id, :result}, result_entry})

      # Increment result count
      :ets.update_counter(@table_name, {run_id, :result_count}, {2, 1})

      Logger.debug("[CoordinatorCache] Result stored for run: #{run_id}, agent: #{agent_id}")
      :ok
    end
  end

  @doc """
  Retrieve all results for run.

  ## Examples

      iex> CoordinatorCache.get_results(run_id)
      {:ok, [%{agent_id: "osint-1", result: %{...}, timestamp: ~U[...]}]}
  """
  @spec get_results(run_id()) :: {:ok, [result()]}
  def get_results(run_id) do
    results =
      :ets.lookup(@table_name, {run_id, :result})
      |> Enum.map(fn {{^run_id, :result}, result_entry} -> result_entry end)
      |> Enum.sort_by(& &1.timestamp, {:asc, DateTime})

    {:ok, results}
  end

  @doc """
  Get specific result by agent ID.

  ## Examples

      iex> CoordinatorCache.get_result(run_id, "osint-1")
      {:ok, %{agent_id: "osint-1", result: %{...}, timestamp: ~U[...]}}
  """
  @spec get_result(run_id(), agent_id()) :: {:ok, result()} | {:error, :not_found}
  def get_result(run_id, agent_id) do
    case get_results(run_id) do
      {:ok, results} ->
        case Enum.find(results, fn r -> r.agent_id == agent_id end) do
          nil -> {:error, :not_found}
          result -> {:ok, result}
        end

      error ->
        error
    end
  end

  @doc """
  Get count of stored results for run.

  ## Examples

      iex> CoordinatorCache.get_result_count(run_id)
      42
  """
  @spec get_result_count(run_id()) :: non_neg_integer()
  def get_result_count(run_id) do
    case :ets.lookup(@table_name, {run_id, :result_count}) do
      [{{^run_id, :result_count}, count}] -> count
      [] -> 0
    end
  end

  @doc """
  Update progress metrics for run.

  ## Examples

      iex> CoordinatorCache.put_progress(run_id, %{completion_pct: 75, agents_active: ["osint-1"]})
      :ok
  """
  @spec put_progress(run_id(), map()) :: :ok
  def put_progress(run_id, progress_data) when is_map(progress_data) do
    ensure_table_exists()

    # Delete old progress entries
    :ets.match_delete(@table_name, {{run_id, :progress}, :_})

    # Insert new progress
    progress_entry =
      Map.put(progress_data, :updated_at, DateTime.utc_now() |> DateTime.truncate(:second))

    :ets.insert(@table_name, {{run_id, :progress}, progress_entry})

    Logger.debug("[CoordinatorCache] Progress updated for run: #{run_id}")
    :ok
  end

  @doc """
  Get progress metrics for run.

  ## Examples

      iex> CoordinatorCache.get_progress(run_id)
      {:ok, %{completion_pct: 75, agents_active: ["osint-1"], updated_at: ~U[...]}}
  """
  @spec get_progress(run_id()) :: {:ok, map()} | {:error, :not_found}
  def get_progress(run_id) do
    case :ets.lookup(@table_name, {run_id, :progress}) do
      [{{^run_id, :progress}, progress}] -> {:ok, progress}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Check if cache is initialized for run.

  ## Examples

      iex> CoordinatorCache.initialized?(run_id)
      true
  """
  @spec initialized?(run_id()) :: boolean()
  def initialized?(run_id) do
    case :ets.lookup(@table_name, {run_id, :initialized}) do
      [{{^run_id, :initialized}, _timestamp}] -> true
      [] -> false
    end
  end

  @doc """
  Cleanup all cache entries for completed/failed run.

  Removes all data associated with run_id from ETS.

  ## Examples

      iex> CoordinatorCache.cleanup_cache(run_id)
      :ok
  """
  @spec cleanup_cache(run_id()) :: :ok
  def cleanup_cache(run_id) do
    ensure_table_exists()

    # Delete all entries for this run
    deleted_count =
      :ets.select_delete(@table_name, [
        {{{run_id, :_}, :_}, [], [true]}
      ])

    Logger.info("[CoordinatorCache] Cleaned up #{deleted_count} entries for run: #{run_id}")
    :ok
  end

  @doc """
  Restore cache from database state.

  Used when RunCoordinator restarts and needs to rebuild ETS cache from PostgreSQL.

  ## Examples

      iex> CoordinatorCache.restore_from_db(run_id)
      :ok
  """
  @spec restore_from_db(run_id()) :: :ok | {:error, term()}
  def restore_from_db(run_id) do
    ensure_table_exists()

    alias Prismatic.Investigations

    case Investigations.get_run_with_results(run_id) do
      {:ok, run} ->
        # Initialize cache
        init_cache(run_id)

        # Restore run state
        run_state = %{
          status: run.status,
          current_phase: Map.get(run.progress, :current_phase),
          completion_pct: Map.get(run.progress, :completion_pct) || 0,
          agents_active: Map.get(run.progress, :agents_active) || [],
          agents_completed: Map.get(run.progress, :agents_completed) || [],
          artifacts_collected: Map.get(run.progress, :artifacts_collected) || 0,
          mcp_context: run.mcp_context || %{}
        }

        put_state(run_id, run_state)

        # Restore progress
        put_progress(run_id, run.progress || %{})

        # Restore IR results
        case Investigations.list_ir_results(run_id) do
          {:ok, results} ->
            Enum.each(results, fn result ->
              put_result(run_id, result.agent_id, %{
                artifact_type: result.artifact_type,
                data: result.data || %{},
                confidence: result.confidence,
                source: result.source
              })
            end)

          {:error, reason} ->
            Logger.warning("[CoordinatorCache] Failed to restore results: #{inspect(reason)}")
        end

        Logger.info("[CoordinatorCache] Restored cache from database for run: #{run_id}")
        :ok

      {:error, :not_found} = error ->
        Logger.error("[CoordinatorCache] Run not found in database: #{run_id}")
        error

      {:error, reason} = error ->
        Logger.error("[CoordinatorCache] Failed to restore from database: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get cache statistics for monitoring.

  ## Examples

      iex> CoordinatorCache.stats()
      %{
        total_runs: 5,
        total_results: 127,
        memory_kb: 45,
        table_size: 132
      }
  """
  @spec stats() :: map()
  def stats do
    case :ets.whereis(@table_name) do
      :undefined ->
        %{error: :table_not_initialized}

      _table ->
        info = :ets.info(@table_name)

        %{
          total_runs: count_unique_runs(),
          total_results: count_total_results(),
          memory_kb: div(Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize), 1024),
          table_size: Keyword.get(info, :size, 0),
          read_concurrency: Keyword.get(info, :read_concurrency, false),
          write_concurrency: Keyword.get(info, :write_concurrency, false)
        }
    end
  end

  @doc """
  List all run IDs in cache.

  ## Examples

      iex> CoordinatorCache.list_runs()
      ["abc-123", "def-456", "ghi-789"]
  """
  @spec list_runs() :: [run_id()]
  def list_runs do
    :ets.match(@table_name, {{:"$1", :initialized}, :_})
    |> Enum.map(fn [run_id] -> run_id end)
    |> Enum.uniq()
  end

  @doc """
  Flush entire cache (dangerous - for testing only).

  ## Examples

      iex> CoordinatorCache.flush_all()
      :ok
  """
  @spec flush_all() :: :ok
  def flush_all do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ok

      _table ->
        :ets.delete_all_objects(@table_name)
        Logger.warning("[CoordinatorCache] All cache entries flushed")
        :ok
    end
  end

  ## Private Functions

  @spec ensure_table_exists() :: :ok
  defp ensure_table_exists do
    case :ets.whereis(@table_name) do
      :undefined ->
        init()

      _existing ->
        :ok
    end
  end

  @spec count_unique_runs() :: non_neg_integer()
  defp count_unique_runs do
    :ets.match(@table_name, {{:"$1", :initialized}, :_})
    |> Enum.map(fn [run_id] -> run_id end)
    |> Enum.uniq()
    |> length()
  end

  @spec count_total_results() :: non_neg_integer()
  defp count_total_results do
    :ets.match(@table_name, {{:_, :result}, :_})
    |> length()
  end
end

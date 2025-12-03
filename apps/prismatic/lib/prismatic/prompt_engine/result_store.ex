defmodule Prismatic.PromptEngine.ResultStore do
  @moduledoc """
  Result caching and execution history store.

  Provides ETS-based in-memory caching of prompt execution results with
  automatic TTL expiration and execution history tracking.

  ## Features

  - Fast in-memory ETS storage
  - Automatic TTL expiration (default: 1 hour)
  - Execution history with timestamps
  - LRU eviction when cache is full
  - Per-prompt and global statistics

  ## Cache Key Strategy

  Cache keys are generated from:
  - Prompt name or content hash
  - Parameter values (stable hash)
  - Provider and model (for consistency)

  This ensures cache hits for identical prompts with same parameters.

  ## Examples

      # Store result
      result = %{
        content: "Analysis complete",
        metadata: %{...},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        execution_time_ms: 1500
      }
      :ok = ResultStore.put("analysis-prompt", %{company: "Acme"}, result)

      # Retrieve cached result
      case ResultStore.get("analysis-prompt", %{company: "Acme"}) do
        {:ok, cached_result} -> cached_result
        {:error, :not_found} -> # Execute prompt
      end

      # Get execution history
      {:ok, history} = ResultStore.get_history("analysis-prompt", limit: 10)

      # Clear cache
      :ok = ResultStore.clear("analysis-prompt")
      :ok = ResultStore.clear(:all)
  """

  use GenServer
  require Logger

  @table_name :prompt_result_cache
  @history_table :prompt_execution_history
  @default_ttl :timer.hours(1)
  @max_cache_size 10_000
  @max_history_per_prompt 100

  # Client API

  @doc """
  Start the result store GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a prompt execution result.

  ## Parameters

  - `prompt_name` - Prompt identifier or content hash
  - `params` - Parameters used for execution
  - `result` - Execution result map

  ## Examples

      :ok = ResultStore.put("osint-analysis", %{target: "company.com"}, result)
  """
  @spec put(String.t(), map(), map()) :: :ok
  def put(prompt_name, params, result) do
    GenServer.call(__MODULE__, {:put, prompt_name, params, result}, 30_000)
  end

  @doc """
  Retrieve a cached result.

  Returns `{:ok, result}` if cached and not expired, otherwise `{:error, :not_found}`.

  ## Examples

      case ResultStore.get("analysis", %{id: 123}) do
        {:ok, cached} -> cached
        {:error, :not_found} -> # Cache miss
      end
  """
  @spec get(String.t(), map()) :: {:ok, map()} | {:error, :not_found}
  def get(prompt_name, params) do
    GenServer.call(__MODULE__, {:get, prompt_name, params}, 30_000)
  end

  @doc """
  Get execution history for a prompt.

  ## Options

  - `:limit` - Maximum number of results (default: 100)
  - `:order` - `:desc` (newest first) or `:asc` (default: :desc)

  ## Examples

      {:ok, history} = ResultStore.get_history("analysis-prompt", limit: 10)
  """
  @spec get_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(prompt_name, opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, prompt_name, opts}, 30_000)
  end

  @doc """
  Clear cached results.

  ## Parameters

  - `:all` - Clear entire cache
  - `prompt_name` - Clear cache for specific prompt

  ## Examples

      :ok = ResultStore.clear(:all)
      :ok = ResultStore.clear("analysis-prompt")
  """
  @spec clear(:all | String.t()) :: :ok
  def clear(target) do
    GenServer.call(__MODULE__, {:clear, target}, 30_000)
  end

  @doc """
  Get cache statistics.

  Returns map with:
  - `total_entries` - Total cached results
  - `total_history` - Total history entries
  - `hit_rate` - Cache hit rate percentage
  - `avg_execution_time` - Average execution time

  ## Examples

      {:ok, stats} = ResultStore.get_stats()
      # => %{
      #   total_entries: 150,
      #   total_history: 500,
      #   hit_rate: 65.5,
      #   avg_execution_time: 1234
      # }
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@table_name, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@history_table, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true
    ])

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      ttl: @default_ttl,
      max_cache_size: @max_cache_size,
      stats: %{
        hits: 0,
        misses: 0,
        total_execution_time: 0,
        execution_count: 0
      }
    }

    Logger.info("ResultStore started with TTL=#{@default_ttl}ms, max_size=#{@max_cache_size}")
    {:ok, state}
  end

  @impl true
  def handle_call({:put, prompt_name, params, result}, _from, state) do
    cache_key = generate_cache_key(prompt_name, params)

    # Check cache size and evict if needed
    if :ets.info(@table_name, :size) >= state.max_cache_size do
      evict_lru()
    end

    # Store in cache with expiration
    entry = %{
      result: result,
      inserted_at: System.monotonic_time(:millisecond),
      expires_at: System.monotonic_time(:millisecond) + state.ttl,
      access_count: 0,
      last_accessed: System.monotonic_time(:millisecond)
    }

    :ets.insert(@table_name, {cache_key, entry})

    # Store in history
    history_entry = %{
      prompt_name: prompt_name,
      params: params,
      result: result,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@history_table, {prompt_name, history_entry})

    # Trim history if too large
    trim_history(prompt_name)

    # Update stats
    new_stats =
      state.stats
      |> Map.update!(:execution_count, &(&1 + 1))
      |> Map.update!(:total_execution_time, &(&1 + Map.get(result, :execution_time_ms, 0)))

    {:reply, :ok, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:get, prompt_name, params}, _from, state) do
    cache_key = generate_cache_key(prompt_name, params)
    now = System.monotonic_time(:millisecond)

    case :ets.lookup(@table_name, cache_key) do
      [{^cache_key, entry}] when entry.expires_at > now ->
        # Cache hit - update access stats
        updated_entry = %{
          entry
          | access_count: entry.access_count + 1,
            last_accessed: now
        }

        :ets.insert(@table_name, {cache_key, updated_entry})

        new_stats = Map.update!(state.stats, :hits, &(&1 + 1))
        {:reply, {:ok, entry.result}, %{state | stats: new_stats}}

      [{^cache_key, _entry}] ->
        # Expired - delete and return miss
        :ets.delete(@table_name, cache_key)
        new_stats = Map.update!(state.stats, :misses, &(&1 + 1))
        {:reply, {:error, :not_found}, %{state | stats: new_stats}}

      [] ->
        # Cache miss
        new_stats = Map.update!(state.stats, :misses, &(&1 + 1))
        {:reply, {:error, :not_found}, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:get_history, prompt_name, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    order = Keyword.get(opts, :order, :desc)

    history =
      @history_table
      |> :ets.lookup(prompt_name)
      |> Enum.map(fn {_key, entry} -> entry end)
      |> Enum.sort_by(& &1.timestamp, order)
      |> Enum.take(limit)

    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_call({:clear, :all}, _from, state) do
    :ets.delete_all_objects(@table_name)
    :ets.delete_all_objects(@history_table)
    Logger.info("Cleared all cache and history")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:clear, prompt_name}, _from, state) do
    # Clear all cache entries for this prompt
    @table_name
    |> :ets.tab2list()
    |> Enum.each(fn {key, _entry} ->
      if String.starts_with?(key, "#{prompt_name}:") do
        :ets.delete(@table_name, key)
      end
    end)

    # Clear history
    :ets.delete(@history_table, prompt_name)

    Logger.info("Cleared cache and history for: #{prompt_name}")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    total_entries = :ets.info(@table_name, :size)
    total_history = :ets.info(@history_table, :size)

    hit_rate =
      if state.stats.hits + state.stats.misses > 0 do
        state.stats.hits / (state.stats.hits + state.stats.misses) * 100
      else
        0.0
      end

    avg_execution_time =
      if state.stats.execution_count > 0 do
        div(state.stats.total_execution_time, state.stats.execution_count)
      else
        0
      end

    stats = %{
      total_entries: total_entries,
      total_history: total_history,
      hit_rate: Float.round(hit_rate, 2),
      avg_execution_time: avg_execution_time,
      cache_hits: state.stats.hits,
      cache_misses: state.stats.misses
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove expired entries
    now = System.monotonic_time(:millisecond)
    expired_count = cleanup_expired(now)

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired cache entries")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  # Private Functions

  defp generate_cache_key(prompt_name, params) do
    # Stable hash of params for cache key
    params_hash =
      params
      |> Enum.sort()
      |> :erlang.term_to_binary()
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)
      |> String.slice(0..15)

    "#{prompt_name}:#{params_hash}"
  end

  defp cleanup_expired(now) do
    expired =
      @table_name
      |> :ets.tab2list()
      |> Enum.filter(fn {_key, entry} -> entry.expires_at <= now end)

    Enum.each(expired, fn {key, _entry} ->
      :ets.delete(@table_name, key)
    end)

    length(expired)
  end

  defp evict_lru do
    # Find least recently used entry
    case :ets.tab2list(@table_name) do
      [] ->
        :ok

      entries ->
        {key_to_evict, _entry} =
          entries
          |> Enum.min_by(fn {_key, entry} -> entry.last_accessed end)

        :ets.delete(@table_name, key_to_evict)
        Logger.debug("Evicted LRU cache entry: #{key_to_evict}")
    end
  end

  defp trim_history(prompt_name) do
    history = :ets.lookup(@history_table, prompt_name)

    if length(history) > @max_history_per_prompt do
      # Keep only most recent entries
      to_keep =
        history
        |> Enum.map(fn {_key, entry} -> entry end)
        |> Enum.sort_by(& &1.timestamp, :desc)
        |> Enum.take(@max_history_per_prompt)

      # Delete all and re-insert
      :ets.delete(@history_table, prompt_name)

      Enum.each(to_keep, fn entry ->
        :ets.insert(@history_table, {prompt_name, entry})
      end)
    end
  end

  defp schedule_cleanup do
    # Run cleanup every 5 minutes
    Process.send_after(self(), :cleanup, :timer.minutes(5))
  end
end

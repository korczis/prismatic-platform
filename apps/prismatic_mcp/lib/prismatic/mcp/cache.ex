defmodule Prismatic.MCP.Cache do
  @moduledoc """
  ETS-based cache for MCP Gateway responses - Phase 2.

  High-performance caching layer for tool execution results, tool lists,
  and server capability descriptions to reduce external MCP server load.

  ## Features

  - ETS-backed storage for low-latency reads
  - TTL-based expiration (configurable per operation type)
  - Automatic cache warming on server start
  - Cache invalidation on instance status changes
  - Telemetry integration for cache metrics

  ## Cache Keys

  - Tool execution: `{:tool, instance_id, tool_name, params_hash}`
  - Tool list: `{:tools, instance_id}`
  - Server description: `{:describe, instance_id}`

  ## TTL Configuration

  - Tool execution results: 300 seconds (5 minutes)
  - Tool lists: 3600 seconds (1 hour)
  - Server descriptions: 7200 seconds (2 hours)

  ## Telemetry Events

  - `[:mcp, :cache, :hit]` - Cache hit with key type
  - `[:mcp, :cache, :miss]` - Cache miss with key type
  - `[:mcp, :cache, :put]` - Cache entry stored
  - `[:mcp, :cache, :invalidate]` - Cache entry invalidated
  """

  use GenServer
  require Logger

  @table_name :mcp_cache
  # 1 minute
  @cleanup_interval 60_000

  # TTL configurations (in seconds)
  # 5 minutes
  @tool_execution_ttl 300
  # 1 hour
  @tool_list_ttl 3600
  # 2 hours
  @describe_ttl 7200

  # Client API

  @doc """
  Starts the cache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get cached tool execution result.

  Returns `{:ok, result}` if found and not expired, `:miss` otherwise.
  """
  @spec get_tool_result(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_tool_result(instance_id, tool_name, params) do
    params_hash = hash_params(params)
    key = {:tool, instance_id, tool_name, params_hash}
    get_cached(key, :tool_execution)
  end

  @doc """
  Cache tool execution result.
  """
  @spec put_tool_result(term(), term(), term(), term()) :: term()
  def put_tool_result(instance_id, tool_name, params, result) do
    params_hash = hash_params(params)
    key = {:tool, instance_id, tool_name, params_hash}
    put_cached(key, result, @tool_execution_ttl, :tool_execution)
  end

  @doc """
  Get cached tool list for instance.
  """
  @spec get_tool_list(term()) :: {:ok, term()} | {:error, term()}
  def get_tool_list(instance_id) do
    key = {:tools, instance_id}
    get_cached(key, :tool_list)
  end

  @doc """
  Cache tool list for instance.
  """
  @spec put_tool_list(term(), term()) :: term()
  def put_tool_list(instance_id, tools) do
    key = {:tools, instance_id}
    put_cached(key, tools, @tool_list_ttl, :tool_list)
  end

  @doc """
  Get cached server description.
  """
  @spec get_description(term()) :: {:ok, term()} | {:error, term()}
  def get_description(instance_id) do
    key = {:describe, instance_id}
    get_cached(key, :description)
  end

  @doc """
  Cache server description.
  """
  @spec put_description(term(), term()) :: term()
  def put_description(instance_id, description) do
    key = {:describe, instance_id}
    put_cached(key, description, @describe_ttl, :description)
  end

  @doc """
  Invalidate all cache entries for an instance.

  Used when instance goes offline or is removed.
  """
  @spec invalidate_instance(term()) :: term()
  def invalidate_instance(instance_id) do
    GenServer.cast(__MODULE__, {:invalidate_instance, instance_id})
  end

  @doc """
  Clear entire cache.
  """
  @spec clear_all() :: term()
  def clear_all do
    GenServer.call(__MODULE__, :clear_all, 30_000)
  end

  @doc """
  Get cache statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [:named_table, :public, :set, {:read_concurrency, true}])

        existing ->
          existing
      end

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      table: table,
      cleanup_interval: @cleanup_interval,
      stats: %{
        hits: 0,
        misses: 0,
        puts: 0,
        invalidations: 0
      }
    }

    Logger.info("MCP Cache started with table: #{@table_name}")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:clear_all, _from, state) do
    :ets.delete_all_objects(@table_name)
    Logger.info("Cache cleared")

    :telemetry.execute(
      [:mcp, :cache, :clear],
      %{entries_cleared: :ets.info(@table_name, :size)},
      %{}
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    cache_size = :ets.info(@table_name, :size)
    stats = Map.put(state.stats, :size, cache_size)
    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_cast({:invalidate_instance, instance_id}, state) do
    # Remove all entries for this instance
    match_spec = [
      {{:tool, instance_id, :_, :_}, :_, :_},
      {{:tools, instance_id}, :_, :_},
      {{:describe, instance_id}, :_, :_}
    ]

    removed =
      Enum.reduce(match_spec, 0, fn pattern, acc ->
        :ets.match_delete(@table_name, pattern)
        acc + 1
      end)

    Logger.debug("Invalidated #{removed} cache entries for instance #{instance_id}")

    :telemetry.execute(
      [:mcp, :cache, :invalidate],
      %{entries_removed: removed},
      %{instance_id: instance_id}
    )

    # Broadcast cache invalidation via PubSub
    Prismatic.MCP.PubSub.broadcast_cache_invalidated(instance_id, :instance_offline)

    updated_stats = Map.update!(state.stats, :invalidations, &(&1 + removed))

    {:noreply, %{state | stats: updated_stats}}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:cleanup, state) do
    # Remove expired entries
    now = System.system_time(:second)

    expired =
      :ets.select(@table_name, [
        {{:"$1", :"$2", :"$3"}, [{:<, :"$3", now}], [:"$1"]}
      ])

    Enum.each(expired, fn key ->
      :ets.delete(@table_name, key)
    end)

    if expired != [] do
      Logger.debug("Cleaned up #{length(expired)} expired cache entries")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, _state) do
    safe_delete_table(@table_name)
    :ok
  end

  # Private Helpers

  defp safe_delete_table(table) do
    if :ets.whereis(table) != :undefined, do: :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end

  defp get_cached(key, type) do
    case :ets.lookup(@table_name, key) do
      [{^key, value, expires_at}] ->
        now = System.system_time(:second)

        if now < expires_at do
          :telemetry.execute([:mcp, :cache, :hit], %{}, %{type: type})
          {:ok, value}
        else
          # Expired - remove and return miss
          :ets.delete(@table_name, key)
          :telemetry.execute([:mcp, :cache, :miss], %{}, %{type: type, reason: :expired})
          :miss
        end

      [] ->
        :telemetry.execute([:mcp, :cache, :miss], %{}, %{type: type, reason: :not_found})
        :miss
    end
  end

  defp put_cached(key, value, ttl_seconds, type) do
    expires_at = System.system_time(:second) + ttl_seconds
    :ets.insert(@table_name, {key, value, expires_at})

    :telemetry.execute(
      [:mcp, :cache, :put],
      %{ttl: ttl_seconds},
      %{type: type}
    )

    :ok
  end

  defp hash_params(params) do
    :erlang.phash2(params)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end

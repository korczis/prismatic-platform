defmodule PrismaticApi.Cache.RegistryCache do
  @moduledoc """
  Layered caching for the endpoint registry with optimized lookup patterns.

  Provides fast O(1) lookups for endpoint definitions with:
  - Hot path optimization using process-local caching
  - ETS-backed shared cache with write-through
  - Automatic invalidation on registry rescans

  ## Architecture

  The registry cache sits between the DispatchController and the main Registry,
  providing multiple levels of caching for endpoint lookups:

  ```
  DispatchController
        |
        v
  RegistryCache.lookup/2
        |
        +---> Process Dict (L1, ~100ns)
        |         |
        |         v miss
        +---> ETS Hot Set (L2, ~500ns)
        |         |
        |         v miss
        +---> Registry.lookup/2 (L3, ~1us)
                  |
                  v
             populate_cache
  ```

  ## Telemetry Events

  - `[:prismatic_api, :registry_cache, :hit]` - Cache hit with level
  - `[:prismatic_api, :registry_cache, :miss]` - Cache miss
  - `[:prismatic_api, :registry_cache, :invalidate]` - Cache invalidation
  """

  use GenServer

  require Logger

  @l1_key :prismatic_api_registry_l1
  @ets_table :prismatic_api_registry_cache
  @hot_set_table :prismatic_api_registry_hot_set

  # Client API

  @doc """
  Starts the RegistryCache GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Looks up an endpoint definition with multi-level caching.

  This is the primary API for dispatch controller lookups.
  """
  @spec lookup(String.t(), String.t()) ::
          {:ok, PrismaticApi.Discovery.EndpointDef.t()} | {:error, :not_found}
  def lookup(app_name, action_name) do
    key = {app_name, action_name}
    start_time = System.monotonic_time(:nanosecond)

    case get_l1(key) do
      {:ok, endpoint} ->
        emit_hit(:l1, key, start_time)
        {:ok, endpoint}

      :miss ->
        case get_hot_set(key) do
          {:ok, endpoint} ->
            put_l1(key, endpoint)
            emit_hit(:l2_hot, key, start_time)
            {:ok, endpoint}

          :miss ->
            case get_ets(key) do
              {:ok, endpoint} ->
                put_l1(key, endpoint)
                promote_to_hot_set(key, endpoint)
                emit_hit(:l2, key, start_time)
                {:ok, endpoint}

              :miss ->
                # Fall through to actual registry
                case PrismaticApi.Discovery.Registry.lookup(app_name, action_name) do
                  {:ok, endpoint} ->
                    populate_cache(key, endpoint)
                    emit_hit(:l3_registry, key, start_time)
                    {:ok, endpoint}

                  error ->
                    emit_miss(key, start_time)
                    error
                end
            end
        end
    end
  end

  @doc """
  Returns all cached endpoints.
  """
  @spec all_endpoints() :: [PrismaticApi.Discovery.EndpointDef.t()]
  def all_endpoints do
    PrismaticApi.Discovery.Registry.all_endpoints()
  end

  @doc """
  Invalidates all cache levels.

  Called when the registry is rescanned.
  """
  @spec invalidate_all() :: :ok
  def invalidate_all do
    GenServer.cast(__MODULE__, :invalidate_all)
  end

  @doc """
  Invalidates cache for a specific endpoint.
  """
  @spec invalidate(String.t(), String.t()) :: :ok
  def invalidate(app_name, action_name) do
    key = {app_name, action_name}
    GenServer.cast(__MODULE__, {:invalidate, key})
  end

  @doc """
  Invalidates cache for a specific key tuple.
  """
  @spec invalidate({String.t(), String.t()}) :: :ok
  def invalidate(key) when is_tuple(key) do
    GenServer.cast(__MODULE__, {:invalidate, key})
  end

  @doc """
  Stores an endpoint definition in the cache.
  """
  @spec put({String.t(), String.t()}, term()) :: :ok
  def put(key, endpoint) do
    :ets.insert(@ets_table, {key, endpoint})
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Retrieves an endpoint definition from the cache.
  """
  @spec get({String.t(), String.t()}) :: {:ok, term()} | :miss
  def get(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, endpoint}] -> {:ok, endpoint}
      [] -> :miss
    end
  rescue
    ArgumentError -> :miss
  end

  @doc """
  Clears all cached entries.
  """
  @spec clear() :: :ok
  def clear do
    :ets.delete_all_objects(@ets_table)
    :ets.delete_all_objects(@hot_set_table)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Returns all cached endpoints.
  """
  @spec get_all() :: [term()]
  def get_all do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {_key, endpoint} -> endpoint end)
  rescue
    ArgumentError -> []
  end

  @doc """
  Refreshes the cache from the registry.
  """
  @spec refresh_from_registry() :: :ok
  def refresh_from_registry do
    GenServer.cast(__MODULE__, :warm)
    :ok
  end

  @doc """
  Warms the cache with all known endpoints.
  """
  @spec warm() :: :ok
  def warm do
    GenServer.cast(__MODULE__, :warm)
  end

  @doc """
  Returns cache statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Returns the hot set - most frequently accessed endpoints.
  """
  @spec hot_set() :: [{String.t(), String.t()}]
  def hot_set do
    :ets.tab2list(@hot_set_table)
    |> Enum.map(fn {key, _endpoint, _access_count} -> key end)
  rescue
    ArgumentError -> []
  end

  # Server callbacks

  @impl true
  def init(opts) do
    # Create ETS tables
    ensure_ets_table(@ets_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    ensure_ets_table(@hot_set_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    config = %{
      hot_set_size: Keyword.get(opts, :hot_set_size, 100),
      hot_set_threshold: Keyword.get(opts, :hot_set_threshold, 10),
      warm_on_start: Keyword.get(opts, :warm_on_start, true)
    }

    state = %{
      config: config,
      stats: %{
        l1_hits: 0,
        l2_hot_hits: 0,
        l2_hits: 0,
        l3_hits: 0,
        misses: 0
      },
      access_counts: %{}
    }

    # Subscribe to registry scan events
    :telemetry.attach(
      "registry-cache-scan-handler",
      [:prismatic_api, :discovery, :scan_complete],
      &__MODULE__.handle_scan_complete/4,
      nil
    )

    # Warm cache on start if configured
    if config.warm_on_start do
      send(self(), :warm)
    end

    {:ok, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    ets_size = :ets.info(@ets_table, :size)
    hot_set_size = :ets.info(@hot_set_table, :size)

    stats =
      state.stats
      |> Map.put(:ets_entries, ets_size)
      |> Map.put(:hot_set_entries, hot_set_size)
      |> Map.put(
        :ets_memory_bytes,
        :ets.info(@ets_table, :memory) * :erlang.system_info(:wordsize)
      )

    {:reply, stats, state}
  end

  @impl true
  def handle_cast(:invalidate_all, state) do
    :ets.delete_all_objects(@ets_table)
    :ets.delete_all_objects(@hot_set_table)
    emit_invalidation(:all)
    {:noreply, %{state | access_counts: %{}}}
  end

  @impl true
  def handle_cast({:invalidate, key}, state) do
    :ets.delete(@ets_table, key)
    :ets.delete(@hot_set_table, key)
    emit_invalidation(key)
    {:noreply, state}
  end

  @impl true
  def handle_cast(:warm, state) do
    endpoints = PrismaticApi.Discovery.Registry.all_endpoints()

    Enum.each(endpoints, fn endpoint ->
      key = {endpoint.app_name, endpoint.action_name}
      :ets.insert(@ets_table, {key, endpoint})
    end)

    Logger.debug("Registry cache warmed with #{length(endpoints)} endpoints")
    {:noreply, state}
  end

  @impl true
  def handle_cast({:track_access, key}, state) do
    access_counts = Map.update(state.access_counts, key, 1, &(&1 + 1))

    # Check if should promote to hot set
    count = Map.get(access_counts, key, 0)

    if count >= state.config.hot_set_threshold do
      maybe_promote_to_hot_set(key, state.config.hot_set_size)
    end

    {:noreply, %{state | access_counts: access_counts}}
  end

  @impl true
  def handle_info(:warm, state) do
    GenServer.cast(self(), :warm)
    {:noreply, state}
  end

  # Private functions

  defp get_l1(key) do
    case Process.get({@l1_key, key}) do
      nil -> :miss
      endpoint -> {:ok, endpoint}
    end
  end

  defp put_l1(key, endpoint) do
    Process.put({@l1_key, key}, endpoint)
  end

  defp get_hot_set(key) do
    case :ets.lookup(@hot_set_table, key) do
      [{^key, endpoint, _count}] -> {:ok, endpoint}
      [] -> :miss
    end
  rescue
    ArgumentError -> :miss
  end

  defp get_ets(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, endpoint}] -> {:ok, endpoint}
      [] -> :miss
    end
  rescue
    ArgumentError -> :miss
  end

  defp populate_cache(key, endpoint) do
    # Write to ETS cache
    :ets.insert(@ets_table, {key, endpoint})

    # Write to L1
    put_l1(key, endpoint)

    # Track access for hot set promotion
    GenServer.cast(__MODULE__, {:track_access, key})
  rescue
    _e in ArgumentError -> :ok
  end

  defp promote_to_hot_set(key, endpoint) do
    GenServer.cast(__MODULE__, {:track_access, key})

    # Immediate promotion if not in hot set
    case :ets.lookup(@hot_set_table, key) do
      [] ->
        :ets.insert(@hot_set_table, {key, endpoint, 1})

      [{^key, ^endpoint, count}] ->
        :ets.insert(@hot_set_table, {key, endpoint, count + 1})
    end
  rescue
    _e in ArgumentError -> :ok
  end

  defp maybe_promote_to_hot_set(key, max_size) do
    current_size = :ets.info(@hot_set_table, :size)

    if current_size < max_size do
      # Just add it
      case :ets.lookup(@ets_table, key) do
        [{^key, endpoint}] ->
          :ets.insert(@hot_set_table, {key, endpoint, 1})

        [] ->
          :ok
      end
    else
      # Find least accessed entry and replace if we're more popular
      entries = :ets.tab2list(@hot_set_table)
      {min_key, _endpoint, min_count} = Enum.min_by(entries, fn {_, _, count} -> count end)

      case :ets.lookup(@ets_table, key) do
        [{^key, endpoint}] ->
          # Replace the least accessed entry
          :ets.delete(@hot_set_table, min_key)
          :ets.insert(@hot_set_table, {key, endpoint, min_count + 1})

        [] ->
          :ok
      end
    end
  rescue
    _e in ArgumentError -> :ok
  end

  @doc false
  def handle_scan_complete(_event, _measurements, _metadata, _config) do
    # Invalidate cache when registry is rescanned
    invalidate_all()
  end

  # Telemetry

  defp emit_hit(level, key, start_time) do
    duration = System.monotonic_time(:nanosecond) - start_time

    :telemetry.execute(
      [:prismatic_api, :registry_cache, :hit],
      %{duration_ns: duration},
      %{level: level, key: key}
    )
  end

  defp emit_miss(key, start_time) do
    duration = System.monotonic_time(:nanosecond) - start_time

    :telemetry.execute(
      [:prismatic_api, :registry_cache, :miss],
      %{duration_ns: duration},
      %{key: key}
    )
  end

  defp emit_invalidation(target) do
    :telemetry.execute(
      [:prismatic_api, :registry_cache, :invalidate],
      %{count: 1},
      %{target: target}
    )
  end

  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined ->
        try do
          :ets.new(name, opts)
        rescue
          ArgumentError -> name
        end

      _ref ->
        name
    end
  end
end

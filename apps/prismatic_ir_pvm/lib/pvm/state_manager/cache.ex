defmodule PVM.StateManager.Cache do
  @moduledoc """
  Hot cache for frequently accessed registers.

  Implements LRU (Least Recently Used) eviction policy with optimized
  access patterns for PVM register operations.
  """

  use GenServer

  require Logger

  defmodule State do
    @moduledoc false

    defstruct [
      :execution_id,
      :max_size,
      :cache,
      :access_order,
      :stats
    ]

    @type t :: %__MODULE__{
      execution_id: String.t(),
      max_size: integer(),
      cache: map(),
      access_order: list(),
      stats: map()
    }
  end

  # GenServer timeout constants (performance optimization)
  @quick_timeout 5_000

  # Client API

  @doc """
  Starts the cache for a specific execution.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result
  """
  def start_link(opts) do
    _execution_id = Keyword.fetch!(opts, :execution_id)
    GenServer.start_link(__MODULE__, opts)
  end

  @doc """
  Gets a value from the cache.
  """
  @spec get(pid(), term()) :: {:ok, term()} | :miss
  @doc """
  Executes get.

    iex> State.get(arg_1, arg_1)
    result

    iex> State.get(arg_2, arg_2)
    result

    iex> State.get(arg_3, arg_3)
    result
  """
  def get(cache, key) do
    GenServer.call(cache, {:get, key}, @quick_timeout)
  end

  @doc """
  Puts a value in the cache.
  """
  @spec put(pid(), term(), term()) :: :ok
  @doc """
  Executes put.

    iex> State.put(arg_1, arg_1, arg_1)
    result

    iex> State.put(arg_2, arg_2, arg_2)
    result

    iex> State.put(arg_3, arg_3, arg_3)
    result
  """
  def put(cache, key, value) do
    GenServer.call(cache, {:put, key, value}, @quick_timeout)
  end

  @doc """
  Deletes a key from the cache.
  """
  @spec delete(pid(), term()) :: :ok
  @doc """
  Executes delete.

    iex> State.delete(arg_1, arg_1)
    result

    iex> State.delete(arg_2, arg_2)
    result

    iex> State.delete(arg_3, arg_3)
    result
  """
  def delete(cache, key) do
    GenServer.call(cache, {:delete, key}, @quick_timeout)
  end

  @doc """
  Clears all entries from the cache.
  """
  @spec clear(pid()) :: :ok
  @doc """
  Executes clear.

    iex> State.clear(arg_1)
    result

    iex> State.clear(arg_2)
    result

    iex> State.clear(arg_3)
    result
  """
  def clear(cache) do
    GenServer.call(cache, :clear, @quick_timeout)
  end

  @doc """
  Gets cache statistics.
  """
  @spec get_stats(pid()) :: map()
  @doc """
  Gets stats given cache.

    iex> State.get_stats(arg_1)
    {:ok, result}

    iex> State.get_stats(arg_2)
    {:ok, result}

    iex> State.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(cache) do
    GenServer.call(cache, :get_stats, @quick_timeout)
  end

  @doc """
  Stops the cache.
  """
  @spec stop(pid()) :: :ok
  @doc """
  Executes stop.

    iex> State.stop(arg_1)
    result

    iex> State.stop(arg_2)
    result

    iex> State.stop(arg_3)
    result
  """
  def stop(cache) do
    GenServer.stop(cache)
  end

  # GenServer Callbacks

  @impl GenServer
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
    execution_id = Keyword.fetch!(opts, :execution_id)
    max_size = Keyword.get(opts, :max_size, 1000)

    state = %State{
      execution_id: execution_id,
      max_size: max_size,
      cache: %{},
      access_order: [],
      stats: %{
        hits: 0,
        misses: 0,
        evictions: 0,
        puts: 0
      }
    }

    Logger.debug("Cache started for execution #{execution_id} with max_size #{max_size}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:get, key}, _from, state) do
    case Map.get(state.cache, key) do
      nil ->
        # Cache miss
        updated_stats = Map.update!(state.stats, :misses, &(&1 + 1))
        updated_state = %{state | stats: updated_stats}

        {:reply, :miss, updated_state}

      value ->
        # Cache hit - update access order
        updated_access_order = update_access_order(state.access_order, key)
        updated_stats = Map.update!(state.stats, :hits, &(&1 + 1))

        updated_state = %{state |
          access_order: updated_access_order,
          stats: updated_stats
        }

        {:reply, {:ok, value}, updated_state}
    end
  end

  @impl true
  def handle_call({:put, key, value}, _from, state) do
    # Check if we need to evict
    {cache, access_order, stats} = if map_size(state.cache) >= state.max_size and not Map.has_key?(state.cache, key) do
      evict_lru(state.cache, state.access_order, state.stats)
    else
      {state.cache, state.access_order, state.stats}
    end

    # Add/update the value
    updated_cache = Map.put(cache, key, value)
    updated_access_order = update_access_order(access_order, key)
    updated_stats = Map.update!(stats, :puts, &(&1 + 1))

    updated_state = %{state |
      cache: updated_cache,
      access_order: updated_access_order,
      stats: updated_stats
    }

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:delete, key}, _from, state) do
    updated_cache = Map.delete(state.cache, key)
    updated_access_order = List.delete(state.access_order, key)

    updated_state = %{state |
      cache: updated_cache,
      access_order: updated_access_order
    }

    {:reply, :ok, updated_state}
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
  def handle_call(:clear, _from, state) do
    updated_state = %{state |
      cache: %{},
      access_order: []
    }

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    enhanced_stats = Map.merge(state.stats, %{
      current_size: map_size(state.cache),
      max_size: state.max_size,
      hit_ratio: calculate_hit_ratio(state.stats),
      memory_usage: estimate_memory_usage(state.cache)
    })

    {:reply, enhanced_stats, state}
  end

  # Private Implementation

  defp update_access_order(access_order, key) do
    # Remove key if it exists, then add to front
    access_order
    |> List.delete(key)
    |> List.insert_at(0, key)
  end

  defp evict_lru(cache, access_order, stats) do
    case List.last(access_order) do
      nil ->
        # No items to evict
        {cache, access_order, stats}

      lru_key ->
        # Evict the least recently used item
        updated_cache = Map.delete(cache, lru_key)
        updated_access_order = List.delete(access_order, lru_key)
        updated_stats = Map.update!(stats, :evictions, &(&1 + 1))

        {updated_cache, updated_access_order, updated_stats}
    end
  end

  defp calculate_hit_ratio(%{hits: hits, misses: misses}) do
    total = hits + misses

    if total > 0 do
      hits / total
    else
      0.0
    end
  end

  defp estimate_memory_usage(cache) do
    # Rough estimation of memory usage in bytes
    cache
    |> Enum.reduce(0, fn {key, value}, acc ->
      key_size = :erlang.external_size(key)
      value_size = :erlang.external_size(value)
      acc + key_size + value_size
    end)
  end
end

defmodule PrismaticMycelialNx.Cache.Backend.ETS do
  @moduledoc """
  ETS-based cache backend for high-performance local caching.

  Provides O(1) read/write operations using ETS tables with
  concurrent access support.

  ## Features

  - **High Performance**: O(1) operations
  - **Concurrent Access**: `read_concurrency` and `write_concurrency`
  - **Memory Efficient**: In-process storage
  - **Atomic Operations**: ETS guarantees

  ## Configuration

      config :prismatic_mycelial_nx, :cache,
        backend: PrismaticMycelialNx.Cache.Backend.ETS,
        ets_options: [
          read_concurrency: true,
          write_concurrency: true
        ]

  ## Performance

  | Operation | Complexity | Typical Time |
  |-----------|------------|--------------|
  | get | O(1) | ~0.5us |
  | put | O(1) | ~1us |
  | delete | O(1) | ~0.5us |
  | keys | O(n) | ~10us/1000 keys |
  """

  @behaviour PrismaticMycelialNx.Core.Behaviours.CacheBackend

  @type state :: %{table: :ets.tid(), name: atom()}

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @doc """
  Initializes the ETS backend.

  ## Options

  - `:name` - Table name
  - `:ets_options` - Additional ETS options

  ## Returns

  `{:ok, state}` with table reference
  """
  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    name = Keyword.get(opts, :name, :mycelial_nx_cache)
    table_name = :"#{name}_ets"

    ets_options = Keyword.get(opts, :ets_options, [])

    default_options = [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ]

    options = Keyword.merge(default_options, ets_options)

    table = :ets.new(table_name, options)

    {:ok, %{table: table, name: table_name}}
  end

  @doc """
  Gets a value from the cache.

  ## Returns

  - `{:ok, entry}` - Entry found
  - `{:error, :not_found}` - Key not found
  """
  @impl true
  @spec get(state(), term()) :: {:ok, map()} | {:error, :not_found}
  def get(%{table: table}, key) do
    case :ets.lookup(table, key) do
      [{^key, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Puts a value in the cache.

  ## Returns

  `:ok`
  """
  @impl true
  @spec put(state(), term(), map()) :: :ok
  def put(%{table: table}, key, entry) do
    :ets.insert(table, {key, entry})
    :ok
  end

  @doc """
  Deletes a key from the cache.

  ## Returns

  `:ok`
  """
  @impl true
  @spec delete(state(), term()) :: :ok
  def delete(%{table: table}, key) do
    :ets.delete(table, key)
    :ok
  end

  @doc """
  Checks if a key exists.
  """
  @impl true
  @spec exists?(state(), term()) :: boolean()
  def exists?(%{table: table}, key) do
    :ets.member(table, key)
  end

  @doc """
  Clears all entries.
  """
  @impl true
  @spec clear(state()) :: :ok
  def clear(%{table: table}) do
    :ets.delete_all_objects(table)
    :ok
  end

  @doc """
  Returns all keys.
  """
  @impl true
  @spec keys(state()) :: {:ok, [term()]}
  def keys(%{table: table}) do
    keys =
      :ets.tab2list(table)
      |> Enum.map(fn {key, _value} -> key end)

    {:ok, keys}
  end

  @doc """
  Returns the number of entries.
  """
  @impl true
  @spec size(state()) :: non_neg_integer()
  def size(%{table: table}) do
    :ets.info(table, :size)
  end

  @doc """
  Returns backend statistics.
  """
  @impl true
  @spec stats(state()) :: {:ok, map()}
  def stats(%{table: table, name: name}) do
    info = :ets.info(table)

    stats = %{
      backend: __MODULE__,
      name: name,
      size: Keyword.get(info, :size, 0),
      memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize),
      type: Keyword.get(info, :type),
      keypos: Keyword.get(info, :keypos)
    }

    {:ok, stats}
  end
end

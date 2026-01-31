defmodule PrismaticApi.Types.TypeCache do
  @moduledoc """
  ETS-backed cache for resolved OpenAPI type schemas.

  Avoids re-resolving Elixir typespec ASTs to OpenAPI schemas
  on every request by caching the results.
  """

  use GenServer

  @ets_table :prismatic_api_type_cache

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get(term()) :: {:ok, term()} | :miss
  def get(key) do
    case :ets.lookup(@ets_table, key) do
      [{_, value}] -> {:ok, value}
      [] -> :miss
    end
  rescue
    ArgumentError -> :miss
  end

  @spec put(term(), term()) :: :ok
  def put(key, value) do
    :ets.insert(@ets_table, {key, value})
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Clears all cached type schemas.

  Useful during development or when type definitions change.
  """
  @spec clear() :: :ok
  def clear do
    :ets.delete_all_objects(@ets_table)
    :ok
  rescue
    ArgumentError -> :ok
  end

  @doc """
  Returns the number of cached entries.
  """
  @spec size() :: non_neg_integer()
  def size do
    :ets.info(@ets_table, :size)
  rescue
    ArgumentError -> 0
  end

  @doc """
  Returns all cached keys.

  Useful for debugging cache contents.
  """
  @spec keys() :: [term()]
  def keys do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {key, _value} -> key end)
  rescue
    ArgumentError -> []
  end

  @impl true
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])
    {:ok, %{table: table}}
  end
end

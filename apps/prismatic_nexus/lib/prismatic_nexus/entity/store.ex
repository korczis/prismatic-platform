defmodule PrismaticNexus.Entity.Store do
  @moduledoc """
  ETS-backed entity store for in-memory entity caching.

  Provides a fast, concurrent-safe storage layer for canonical entities.
  Backed by ETS with read/write concurrency enabled for maximum throughput.

  ## Features

  - O(1) entity lookup by ID
  - Concurrent read/write access
  - Automatic telemetry emission
  - Type-based entity listing
  - Statistics tracking
  """

  use GenServer

  alias PrismaticNexus.Entity.Canonical

  @table_name :prismatic_nexus_entities
  @stats_key :__nexus_store_stats__

  # -- Public API --

  @doc """
  Starts the entity store GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a canonical entity. Overwrites if entity with same ID exists.
  """
  @spec put(Canonical.t()) :: :ok
  def put(%Canonical{} = entity) do
    GenServer.call(__MODULE__, {:put, entity}, 15_000)
  end

  @doc """
  Retrieves an entity by its ID.
  """
  @spec get(String.t()) :: {:ok, Canonical.t()} | {:error, :not_found}
  def get(entity_id) when is_binary(entity_id) do
    case :ets.lookup(@table_name, entity_id) do
      [{^entity_id, entity}] -> {:ok, entity}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Checks if an entity exists by ID.
  """
  @spec exists?(String.t()) :: boolean()
  def exists?(entity_id) when is_binary(entity_id) do
    :ets.member(@table_name, entity_id)
  end

  @doc """
  Deletes an entity by ID.
  """
  @spec delete(String.t()) :: :ok
  def delete(entity_id) when is_binary(entity_id) do
    GenServer.call(__MODULE__, {:delete, entity_id}, 15_000)
  end

  @doc """
  Returns all entities of a given type.
  """
  @spec list_by_type(Canonical.entity_type()) :: [Canonical.t()]
  def list_by_type(type) when is_atom(type) do
    match_spec = [
      {{:_, %{type: type}}, [], [:"$_"]}
    ]

    @table_name
    |> :ets.select(match_spec)
    |> Enum.map(fn {_id, entity} -> entity end)
  end

  @doc """
  Returns the total number of entities in the store.
  """
  @spec count() :: non_neg_integer()
  def count do
    size = :ets.info(@table_name, :size)
    # Subtract the stats entry
    max(size - 1, 0)
  end

  @doc """
  Returns store statistics.
  """
  @spec stats() :: map()
  def stats do
    case :ets.lookup(@table_name, @stats_key) do
      [{@stats_key, stats}] -> stats
      [] -> %{puts: 0, gets: 0, deletes: 0}
    end
  end

  @doc """
  Clears all entities from the store.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 15_000)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    :ets.insert(table, {@stats_key, %{puts: 0, gets: 0, deletes: 0}})

    emit_telemetry(:store_started, %{table: table})
    {:ok, %{table: table}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:put, %Canonical{} = entity}, _from, state) do
    :ets.insert(@table_name, {entity.id, entity})
    increment_stat(:puts)
    emit_telemetry(:entity_stored, %{entity_id: entity.id, entity_type: entity.type})
    {:reply, :ok, state}
  end

  def handle_call({:delete, entity_id}, _from, state) do
    :ets.delete(@table_name, entity_id)
    increment_stat(:deletes)
    emit_telemetry(:entity_deleted, %{entity_id: entity_id})
    {:reply, :ok, state}
  end

  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@table_name)
    :ets.insert(@table_name, {@stats_key, %{puts: 0, gets: 0, deletes: 0}})
    emit_telemetry(:store_cleared, %{})
    {:reply, :ok, state}
  end

  # -- Private Functions --

  @spec increment_stat(atom()) :: true
  defp increment_stat(field) do
    case :ets.lookup(@table_name, @stats_key) do
      [{@stats_key, stats}] ->
        updated = Map.update(stats, field, 1, &(&1 + 1))
        :ets.insert(@table_name, {@stats_key, updated})

      [] ->
        :ets.insert(@table_name, {@stats_key, %{field => 1}})
    end
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_nexus, :store, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end

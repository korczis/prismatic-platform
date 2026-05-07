defmodule PrismaticPowerGraph.VersionedStore.Coordinator do
  @moduledoc """
  Coordinates multiple VersionedStore processes and provides unified access.

  The Coordinator serves as the main entry point for versioned storage operations,
  managing entity discovery, lifecycle, and providing batch operations across
  multiple entities. It also handles cleanup, monitoring, and statistics collection.
  """

  use GenServer
  require Logger

  alias PrismaticPowerGraph.{Entity, FileLayout, VersionedStore}

  @type coordinator_state :: %{
          active_stores: MapSet.t(),
          store_stats: map(),
          last_cleanup: DateTime.t(),
          total_entities: non_neg_integer(),
          total_versions: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current version of an entity, starting its store if needed.
  """
  @spec get_entity(Entity.entity_id()) :: {:ok, Entity.entity()} | {:error, term()}
  def get_entity(entity_id) do
    GenServer.call(__MODULE__, {:get_entity, entity_id}, 5_000)
  end

  @doc """
  Puts a new version of an entity, creating store if needed.
  """
  @spec put_entity(Entity.entity_id(), Entity.entity()) :: {:ok, String.t()} | {:error, term()}
  def put_entity(entity_id, entity_data) do
    GenServer.call(__MODULE__, {:put_entity, entity_id, entity_data}, 5_000)
  end

  @doc """
  Updates an entity with changes, creating a new version.
  """
  @spec update_entity(Entity.entity_id(), keyword()) ::
          {:ok, {String.t(), Entity.entity()}} | {:error, term()}
  def update_entity(entity_id, updates) do
    GenServer.call(__MODULE__, {:update_entity, entity_id, updates}, 5_000)
  end

  @doc """
  Lists all entities of a specific type.
  """
  @spec list_entities_by_type(Entity.entity_type()) ::
          {:ok, [Entity.entity_id()]} | {:error, term()}
  def list_entities_by_type(entity_type) do
    GenServer.call(__MODULE__, {:list_entities_by_type, entity_type}, 5_000)
  end

  @doc """
  Gets statistics about all managed entities.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  @doc """
  Forces cleanup of idle stores.
  """
  @spec cleanup_idle_stores() :: :ok
  def cleanup_idle_stores do
    GenServer.call(__MODULE__, :cleanup_idle_stores, 5_000)
  end

  @doc """
  Batch operation: gets multiple entities in parallel.
  """
  @spec batch_get_entities([Entity.entity_id()]) :: {:ok, map()} | {:error, term()}
  def batch_get_entities(entity_ids) do
    GenServer.call(__MODULE__, {:batch_get_entities, entity_ids}, 30_000)
  end

  @doc """
  Batch operation: puts multiple entities in parallel.
  """
  @spec batch_put_entities(%{Entity.entity_id() => Entity.entity()}) ::
          {:ok, map()} | {:error, term()}
  def batch_put_entities(entities_map) do
    GenServer.call(__MODULE__, {:batch_put_entities, entities_map}, 60_000)
  end

  @doc """
  Syncs all active stores to disk.
  """
  @spec sync_all_to_disk() :: :ok
  def sync_all_to_disk do
    GenServer.call(__MODULE__, :sync_all_to_disk, 60_000)
  end

  @doc """
  Discovers all existing entities from disk.
  """
  @spec discover_entities() :: {:ok, map()} | {:error, term()}
  def discover_entities do
    GenServer.call(__MODULE__, :discover_entities, 5_000)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    state = %{
      active_stores: MapSet.new(),
      store_stats: %{},
      last_cleanup: DateTime.utc_now(),
      total_entities: 0,
      total_versions: 0
    }

    # Schedule periodic tasks
    schedule_statistics_update()
    schedule_cleanup_check()

    Logger.info("VersionedStore.Coordinator started")
    {:ok, state}
  end

  @impl true
  def handle_call({:get_entity, entity_id}, _from, state) do
    case VersionedStore.get_current(entity_id) do
      {:ok, entity_data} ->
        new_state = track_store_access(state, entity_id)
        {:reply, {:ok, entity_data}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:put_entity, entity_id, entity_data}, _from, state) do
    case VersionedStore.put_version(entity_id, entity_data) do
      {:ok, version_id} ->
        new_state = track_store_access(state, entity_id)
        {:reply, {:ok, version_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:update_entity, entity_id, updates}, _from, state) do
    case VersionedStore.update_entity(entity_id, updates) do
      {:ok, {version_id, entity_data}} ->
        new_state = track_store_access(state, entity_id)
        {:reply, {:ok, {version_id, entity_data}}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:list_entities_by_type, entity_type}, _from, state) do
    case FileLayout.list_entities(entity_type) do
      {:ok, entity_ids} ->
        {:reply, {:ok, entity_ids}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:get_statistics, _from, state) do
    stats = calculate_comprehensive_statistics(state)
    {:reply, {:ok, stats}, state}
  end

  def handle_call(:cleanup_idle_stores, _from, state) do
    new_state = perform_cleanup(state)
    {:reply, :ok, new_state}
  end

  def handle_call({:batch_get_entities, entity_ids}, _from, state) do
    case perform_batch_get(entity_ids) do
      {:ok, results} ->
        new_state = track_batch_access(state, entity_ids)
        {:reply, {:ok, results}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:batch_put_entities, entities_map}, _from, state) do
    case perform_batch_put(entities_map) do
      {:ok, results} ->
        entity_ids = Map.keys(entities_map)
        new_state = track_batch_access(state, entity_ids)
        {:reply, {:ok, results}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:sync_all_to_disk, _from, state) do
    sync_all_active_stores()
    {:reply, :ok, state}
  end

  def handle_call(:discover_entities, _from, state) do
    case discover_all_entities() do
      {:ok, discovery_results} ->
        {:reply, {:ok, discovery_results}, state}
    end
  end

  @impl true
  def handle_info(:update_statistics, state) do
    new_state = update_statistics(state)
    schedule_statistics_update()
    {:noreply, new_state}
  end

  def handle_info(:cleanup_check, state) do
    new_state = check_and_cleanup_if_needed(state)
    schedule_cleanup_check()
    {:noreply, new_state}
  end

  # Private helper functions

  defp track_store_access(state, entity_id) do
    %{
      state
      | active_stores: MapSet.put(state.active_stores, entity_id),
        store_stats: update_store_access_stats(state.store_stats, entity_id)
    }
  end

  defp track_batch_access(state, entity_ids) do
    Enum.reduce(entity_ids, state, fn entity_id, acc ->
      track_store_access(acc, entity_id)
    end)
  end

  defp update_store_access_stats(store_stats, entity_id) do
    current_stats = Map.get(store_stats, entity_id, %{access_count: 0, last_access: nil})

    updated_stats = %{
      access_count: current_stats.access_count + 1,
      last_access: DateTime.utc_now()
    }

    Map.put(store_stats, entity_id, updated_stats)
  end

  defp perform_batch_get(entity_ids) do
    tasks =
      entity_ids
      |> Enum.map(fn entity_id ->
        Task.async(fn ->
          {entity_id, VersionedStore.get_current(entity_id)}
        end)
      end)

    results =
      tasks
      |> Task.yield_many(15_000)
      |> Enum.map(fn
        {_task, {:ok, {entity_id, result}}} ->
          {entity_id, result}

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          {nil, {:error, :timeout}}
      end)

    # Separate successes from failures
    {successes, failures} =
      results
      |> Enum.split_with(fn
        {_entity_id, {:ok, _}} -> true
        {_entity_id, {:error, _}} -> false
      end)

    success_map =
      successes
      |> Enum.into(%{}, fn {entity_id, {:ok, data}} ->
        {entity_id, data}
      end)

    if failures != [] do
      {:error, {:batch_partial_failure, success_map, failures}}
    else
      {:ok, success_map}
    end
  end

  defp perform_batch_put(entities_map) do
    tasks =
      entities_map
      |> Enum.map(fn {entity_id, entity_data} ->
        Task.async(fn ->
          {entity_id, VersionedStore.put_version(entity_id, entity_data)}
        end)
      end)

    results =
      tasks
      |> Task.yield_many(30_000)
      |> Enum.map(fn
        {_task, {:ok, {entity_id, result}}} ->
          {entity_id, result}

        {task, nil} ->
          Task.shutdown(task, :brutal_kill)
          {nil, {:error, :timeout}}
      end)

    # Separate successes from failures
    {successes, failures} =
      results
      |> Enum.split_with(fn
        {_entity_id, {:ok, _}} -> true
        {_entity_id, {:error, _}} -> false
      end)

    success_map =
      successes
      |> Enum.into(%{}, fn {entity_id, {:ok, version_id}} ->
        {entity_id, version_id}
      end)

    if failures != [] do
      {:error, {:batch_partial_failure, success_map, failures}}
    else
      {:ok, success_map}
    end
  end

  defp sync_all_active_stores do
    active_entity_ids =
      Registry.select(PrismaticPowerGraph.Registry, [{{:"$1", :"$2", :"$3"}, [], [:"$1"]}])

    tasks =
      active_entity_ids
      |> Enum.map(fn entity_id ->
        Task.async(fn ->
          VersionedStore.sync_to_disk(entity_id)
        end)
      end)

    Task.yield_many(tasks, 30_000)
    |> Enum.each(fn
      {_task, {:ok, :ok}} ->
        :ok

      {_task, {:ok, {:error, reason}}} ->
        Logger.warning("Failed to sync store to disk: #{inspect(reason)}")

      {task, nil} ->
        Task.shutdown(task, :brutal_kill)
        Logger.warning("Store sync timed out")
    end)
  end

  defp discover_all_entities do
    entity_types = [
      :jurisdiction,
      :person,
      :company,
      :organization,
      :political_party,
      :government_body,
      :eu_institution,
      :parliament_member,
      :senator,
      :minister
    ]

    discovery_results =
      entity_types
      |> Enum.map(fn entity_type ->
        case FileLayout.list_entities(entity_type) do
          {:ok, entity_ids} ->
            {entity_type, {:ok, entity_ids}}

          {:error, reason} ->
            {entity_type, {:error, reason}}
        end
      end)
      |> Enum.into(%{})

    total_entities =
      discovery_results
      |> Enum.reduce(0, fn
        {_type, {:ok, entity_ids}}, acc -> acc + length(entity_ids)
        {_type, {:error, _}}, acc -> acc
      end)

    {:ok,
     %{
       by_type: discovery_results,
       total_entities: total_entities,
       discovered_at: DateTime.utc_now()
     }}
  end

  defp calculate_comprehensive_statistics(state) do
    {:ok, file_stats} = FileLayout.get_statistics()

    active_stores_count = MapSet.size(state.active_stores)
    registry_count = Registry.count(PrismaticPowerGraph.Registry)

    %{
      coordinator: %{
        active_stores: active_stores_count,
        registry_processes: registry_count,
        tracked_entities: map_size(state.store_stats),
        last_cleanup: DateTime.to_iso8601(state.last_cleanup)
      },
      storage: file_stats,
      memory: %{
        total_processes: registry_count,
        coordinator_size: :erlang.process_info(self(), :memory) |> elem(1)
      },
      calculated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp perform_cleanup(state) do
    # Get list of all currently running stores
    _active_pids =
      Registry.select(PrismaticPowerGraph.Registry, [{{:"$1", :"$2", :"$3"}, [], [:"$2"]}])

    # Check which stores are idle and can be cleaned up
    idle_threshold = Application.get_env(:prismatic_power_graph, :idle_threshold_minutes, 30)
    cutoff_time = DateTime.add(DateTime.utc_now(), -idle_threshold * 60, :second)

    idle_stores =
      state.store_stats
      |> Enum.filter(fn {_entity_id, stats} ->
        case stats.last_access do
          nil -> true
          last_access -> DateTime.compare(last_access, cutoff_time) == :lt
        end
      end)
      |> Enum.map(fn {entity_id, _stats} -> entity_id end)

    # Terminate idle stores
    Enum.each(idle_stores, fn entity_id ->
      case Registry.lookup(PrismaticPowerGraph.Registry, entity_id) do
        [{pid, _}] ->
          DynamicSupervisor.terminate_child(PrismaticPowerGraph.StoreSupervisor, pid)
          Logger.debug("Terminated idle store for entity #{entity_id}")

        [] ->
          :ok
      end
    end)

    # Update state
    new_store_stats =
      state.store_stats
      |> Map.drop(idle_stores)

    new_active_stores =
      state.active_stores
      |> MapSet.difference(MapSet.new(idle_stores))

    %{
      state
      | store_stats: new_store_stats,
        active_stores: new_active_stores,
        last_cleanup: DateTime.utc_now()
    }
  end

  defp update_statistics(state) do
    case FileLayout.get_statistics() do
      {:ok, stats} ->
        %{
          state
          | total_entities: stats.entities.total_entities,
            total_versions: stats.entities.total_versions
        }

      {:error, _reason} ->
        state
    end
  end

  defp check_and_cleanup_if_needed(state) do
    cleanup_interval = Application.get_env(:prismatic_power_graph, :cleanup_interval_minutes, 60)
    cutoff_time = DateTime.add(DateTime.utc_now(), -cleanup_interval * 60, :second)

    if DateTime.compare(state.last_cleanup, cutoff_time) == :lt do
      perform_cleanup(state)
    else
      state
    end
  end

  defp schedule_statistics_update do
    # 1 minute
    interval_ms =
      Application.get_env(:prismatic_power_graph, :statistics_update_interval_ms, 60_000)

    Process.send_after(self(), :update_statistics, interval_ms)
  end

  defp schedule_cleanup_check do
    # 5 minutes
    interval_ms = Application.get_env(:prismatic_power_graph, :cleanup_check_interval_ms, 300_000)
    Process.send_after(self(), :cleanup_check, interval_ms)
  end
end

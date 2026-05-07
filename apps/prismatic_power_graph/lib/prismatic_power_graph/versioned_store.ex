defmodule PrismaticPowerGraph.VersionedStore do
  @moduledoc """
  GenServer for managing versioned storage of a single entity.

  Each entity gets its own VersionedStore process that handles:
  - Version history management
  - Current state tracking
  - Atomic version writes
  - Version querying and navigation
  - Change detection and notifications

  The store maintains an in-memory cache of recent versions and metadata
  while persisting all data to disk using atomic file operations.
  """

  use GenServer
  require Logger

  alias PrismaticPowerGraph.{Entity, FileLayout, AtomicWriter}

  # Client API

  @type entity_id :: Entity.entity_id()
  @type version_id :: String.t()
  @type entity_data :: Entity.entity()

  @type store_state :: %{
          entity_id: entity_id(),
          entity_type: Entity.entity_type(),
          current_version: version_id() | nil,
          current_data: entity_data() | nil,
          version_cache: %{version_id() => entity_data()},
          metadata: map(),
          last_accessed: DateTime.t(),
          dirty: boolean()
        }

  @doc """
  Starts a VersionedStore for an entity.
  """
  @spec start_link(entity_id()) :: GenServer.on_start()
  def start_link(entity_id) do
    GenServer.start_link(__MODULE__, entity_id, name: via_tuple(entity_id))
  end

  @doc """
  Gets the current version of an entity.
  """
  @spec get_current(entity_id()) :: {:ok, entity_data()} | {:error, term()}
  def get_current(entity_id) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, :get_current, 5_000)
      error -> error
    end
  end

  @doc """
  Gets a specific version of an entity.
  """
  @spec get_version(entity_id(), version_id()) :: {:ok, entity_data()} | {:error, term()}
  def get_version(entity_id, version_id) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, {:get_version, version_id}, 5_000)
      error -> error
    end
  end

  @doc """
  Stores a new version of an entity, making it the current version.
  """
  @spec put_version(entity_id(), entity_data()) :: {:ok, version_id()} | {:error, term()}
  def put_version(entity_id, entity_data) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, {:put_version, entity_data}, 5_000)
      error -> error
    end
  end

  @doc """
  Updates the current entity with changes, creating a new version.
  """
  @spec update_entity(entity_id(), keyword()) ::
          {:ok, {version_id(), entity_data()}} | {:error, term()}
  def update_entity(entity_id, updates) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, {:update_entity, updates}, 5_000)
      error -> error
    end
  end

  @doc """
  Lists all versions for an entity.
  """
  @spec list_versions(entity_id()) :: {:ok, [version_id()]} | {:error, term()}
  def list_versions(entity_id) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, :list_versions, 5_000)
      error -> error
    end
  end

  @doc """
  Gets metadata about the entity and its version history.
  """
  @spec get_metadata(entity_id()) :: {:ok, map()} | {:error, term()}
  def get_metadata(entity_id) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, :get_metadata, 5_000)
      error -> error
    end
  end

  @doc """
  Compares two versions and returns the differences.
  """
  @spec compare_versions(entity_id(), version_id(), version_id()) ::
          {:ok, map()} | {:error, term()}
  def compare_versions(entity_id, version1, version2) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, {:compare_versions, version1, version2}, 5_000)
      error -> error
    end
  end

  @doc """
  Forces a sync to disk and updates metadata.
  """
  @spec sync_to_disk(entity_id()) :: :ok | {:error, term()}
  def sync_to_disk(entity_id) do
    case ensure_started(entity_id) do
      {:ok, pid} -> GenServer.call(pid, :sync_to_disk, 5_000)
      error -> error
    end
  end

  @doc """
  Checks if an entity store is running.
  """
  @spec running?(entity_id()) :: boolean()
  def running?(entity_id) do
    case Registry.lookup(PrismaticPowerGraph.Registry, entity_id) do
      [{_pid, _}] -> true
      [] -> false
    end
  end

  # GenServer callbacks

  @impl true
  def init(entity_id) do
    state = %{
      entity_id: entity_id,
      entity_type: extract_entity_type(entity_id),
      current_version: nil,
      current_data: nil,
      version_cache: %{},
      metadata: %{},
      last_accessed: DateTime.utc_now(),
      dirty: false
    }

    {:ok, state, {:continue, :load_from_disk}}
  end

  @impl true
  def handle_continue(:load_from_disk, state) do
    case load_entity_from_disk(state.entity_id) do
      {:ok, loaded_state} ->
        new_state = Map.merge(state, loaded_state)
        Logger.debug("VersionedStore loaded for entity #{state.entity_id}")

        # Set up periodic cleanup
        schedule_cleanup()

        {:noreply, new_state}

      {:error, :not_found} ->
        Logger.debug("VersionedStore initialized for new entity #{state.entity_id}")
        {:noreply, state}

      {:error, reason} ->
        Logger.error("Failed to load entity #{state.entity_id}: #{inspect(reason)}")
        {:stop, reason, state}
    end
  end

  @impl true
  def handle_call(:get_current, _from, state) do
    updated_state = update_access_time(state)

    case state.current_data do
      nil -> {:reply, {:error, :no_current_version}, updated_state}
      data -> {:reply, {:ok, data}, updated_state}
    end
  end

  def handle_call({:get_version, version_id}, _from, state) do
    updated_state = update_access_time(state)

    case get_version_from_cache_or_disk(version_id, updated_state) do
      {:ok, data} ->
        {:reply, {:ok, data}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, updated_state}
    end
  end

  def handle_call({:put_version, entity_data}, _from, state) do
    updated_state = update_access_time(state)

    with :ok <- Entity.validate_entity(entity_data),
         version_id <- FileLayout.generate_version_id(),
         :ok <- persist_version_to_disk(state.entity_id, version_id, entity_data),
         :ok <- update_current_pointer(state.entity_id, version_id, entity_data) do
      new_state = %{
        updated_state
        | current_version: version_id,
          current_data: entity_data,
          version_cache: Map.put(updated_state.version_cache, version_id, entity_data),
          metadata:
            update_metadata_for_new_version(updated_state.metadata, version_id, entity_data),
          dirty: true
      }

      broadcast_version_created(state.entity_id, version_id, entity_data)

      :telemetry.execute(
        [:prismatic_power_graph, :version, :created],
        %{
          version_count: map_size(new_state.version_cache)
        },
        %{
          entity_id: state.entity_id,
          entity_type: state.entity_type,
          version_id: version_id
        }
      )

      {:reply, {:ok, version_id}, new_state}
    else
      {:error, reason} ->
        {:reply, {:error, reason}, updated_state}

      other ->
        Logger.warning("VersionedStore put_version unexpected result: #{inspect(other)}")
        {:reply, {:error, {:unexpected, other}}, updated_state}
    end
  end

  def handle_call({:update_entity, updates}, _from, state) do
    updated_state = update_access_time(state)

    case updated_state.current_data do
      nil ->
        {:reply, {:error, :no_current_version}, updated_state}

      current_data ->
        case Entity.update(current_data, updates) do
          {:ok, updated_data} ->
            case handle_call({:put_version, updated_data}, self(), updated_state) do
              {:reply, {:ok, version_id}, new_state} ->
                {:reply, {:ok, {version_id, updated_data}}, new_state}

              {:reply, error, new_state} ->
                {:reply, error, new_state}
            end

          {:error, reason} ->
            {:reply, {:error, reason}, updated_state}
        end
    end
  end

  def handle_call(:list_versions, _from, state) do
    updated_state = update_access_time(state)

    case FileLayout.list_entity_versions(state.entity_id) do
      {:ok, versions} ->
        {:reply, {:ok, versions}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, updated_state}
    end
  end

  def handle_call(:get_metadata, _from, state) do
    updated_state = update_access_time(state)
    metadata = build_full_metadata(updated_state)
    {:reply, {:ok, metadata}, updated_state}
  end

  def handle_call({:compare_versions, version1, version2}, _from, state) do
    updated_state = update_access_time(state)

    with {:ok, data1} <- get_version_from_cache_or_disk(version1, updated_state),
         {:ok, data2} <- get_version_from_cache_or_disk(version2, updated_state) do
      diff = calculate_version_diff(data1, data2)
      {:reply, {:ok, diff}, updated_state}
    else
      {:error, reason} ->
        {:reply, {:error, reason}, updated_state}
    end
  end

  def handle_call(:sync_to_disk, _from, state) do
    case sync_metadata_to_disk(state) do
      :ok ->
        new_state = %{state | dirty: false}
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_version_cache(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    if state.dirty do
      sync_metadata_to_disk(state)
    end
  end

  # Private helper functions

  defp via_tuple(entity_id) do
    {:via, Registry, {PrismaticPowerGraph.Registry, entity_id}}
  end

  defp ensure_started(entity_id) do
    case Registry.lookup(PrismaticPowerGraph.Registry, entity_id) do
      [{pid, _}] ->
        {:ok, pid}

      [] ->
        case DynamicSupervisor.start_child(
               PrismaticPowerGraph.StoreSupervisor,
               {__MODULE__, entity_id}
             ) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          error -> error
        end
    end
  end

  defp extract_entity_type(entity_id) do
    case String.split(entity_id, "-", parts: 2) do
      [type_str, _] ->
        try do
          String.to_existing_atom(type_str)
        rescue
          ArgumentError -> :unknown
        end

      _ ->
        :unknown
    end
  end

  defp load_entity_from_disk(entity_id) do
    with {:ok, current_path} <- FileLayout.entity_path(entity_id, :current),
         {:ok, metadata_path} <- FileLayout.entity_path(entity_id, :metadata),
         {:ok, current_data} <- AtomicWriter.read_json_file(current_path),
         {:ok, metadata} <- AtomicWriter.read_json_file(metadata_path) do
      current_version = metadata["current_version"]

      state = %{
        current_version: current_version,
        current_data: current_data,
        metadata: metadata,
        version_cache: %{current_version => current_data}
      }

      {:ok, state}
    else
      {:error, :file_not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp persist_version_to_disk(entity_id, version_id, entity_data) do
    with :ok <- FileLayout.ensure_entity_directory(entity_id),
         {:ok, version_path} <- FileLayout.entity_path(entity_id, {:version, version_id}),
         :ok <- AtomicWriter.write_json_file(version_path, entity_data, backup: false) do
      :ok
    end
  end

  defp update_current_pointer(entity_id, _version_id, entity_data) do
    with {:ok, current_path} <- FileLayout.entity_path(entity_id, :current),
         :ok <- AtomicWriter.write_json_file(current_path, entity_data, backup: true) do
      :ok
    end
  end

  defp get_version_from_cache_or_disk(version_id, state) do
    case Map.get(state.version_cache, version_id) do
      nil ->
        load_version_from_disk(state.entity_id, version_id)

      data ->
        {:ok, data}
    end
  end

  defp load_version_from_disk(entity_id, version_id) do
    with {:ok, version_path} <- FileLayout.entity_path(entity_id, {:version, version_id}),
         {:ok, data} <- AtomicWriter.read_json_file(version_path) do
      {:ok, data}
    end
  end

  defp update_access_time(state) do
    %{state | last_accessed: DateTime.utc_now()}
  end

  defp update_metadata_for_new_version(metadata, version_id, _entity_data) do
    now = DateTime.utc_now()

    Map.merge(metadata, %{
      "current_version" => version_id,
      "last_updated" => DateTime.to_iso8601(now),
      "version_count" => Map.get(metadata, "version_count", 0) + 1,
      "last_version_created" => version_id
    })
  end

  defp sync_metadata_to_disk(state) do
    with {:ok, metadata_path} <- FileLayout.entity_path(state.entity_id, :metadata),
         metadata <- build_full_metadata(state),
         :ok <- AtomicWriter.write_json_file(metadata_path, metadata) do
      :ok
    end
  end

  defp build_full_metadata(state) do
    Map.merge(state.metadata, %{
      "entity_id" => state.entity_id,
      "entity_type" => Atom.to_string(state.entity_type),
      "current_version" => state.current_version,
      "last_accessed" => DateTime.to_iso8601(state.last_accessed),
      "cache_size" => map_size(state.version_cache),
      "dirty" => state.dirty
    })
  end

  defp calculate_version_diff(data1, data2) do
    %{
      added: find_added_fields(data1, data2),
      removed: find_removed_fields(data1, data2),
      changed: find_changed_fields(data1, data2),
      summary: %{
        # Will be calculated
        total_changes: 0,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
    |> add_change_count()
  end

  defp find_added_fields(old_data, new_data) do
    new_keys = Map.keys(new_data) |> MapSet.new()
    old_keys = Map.keys(old_data) |> MapSet.new()

    MapSet.difference(new_keys, old_keys)
    |> MapSet.to_list()
    |> Enum.map(fn key -> {key, Map.get(new_data, key)} end)
    |> Map.new()
  end

  defp find_removed_fields(old_data, new_data) do
    old_keys = Map.keys(old_data) |> MapSet.new()
    new_keys = Map.keys(new_data) |> MapSet.new()

    MapSet.difference(old_keys, new_keys)
    |> MapSet.to_list()
    |> Enum.map(fn key -> {key, Map.get(old_data, key)} end)
    |> Map.new()
  end

  defp find_changed_fields(old_data, new_data) do
    common_keys =
      Map.keys(old_data)
      |> MapSet.new()
      |> MapSet.intersection(MapSet.new(Map.keys(new_data)))
      |> MapSet.to_list()

    common_keys
    |> Enum.filter(fn key ->
      Map.get(old_data, key) != Map.get(new_data, key)
    end)
    |> Enum.map(fn key ->
      {key, %{old: Map.get(old_data, key), new: Map.get(new_data, key)}}
    end)
    |> Map.new()
  end

  defp add_change_count(diff) do
    total_changes = map_size(diff.added) + map_size(diff.removed) + map_size(diff.changed)
    put_in(diff, [:summary, :total_changes], total_changes)
  end

  defp cleanup_version_cache(state) do
    cache_size = map_size(state.version_cache)
    max_cache_size = Application.get_env(:prismatic_power_graph, :max_version_cache_size, 50)

    if cache_size > max_cache_size do
      # Keep current version and most recently accessed versions
      versions_to_keep =
        state.version_cache
        |> Enum.reject(fn {version_id, _data} -> version_id == state.current_version end)
        |> Enum.take(max_cache_size - 1)
        |> Enum.into(%{})

      # Always keep current version
      final_cache =
        if state.current_version do
          Map.put(versions_to_keep, state.current_version, state.current_data)
        else
          versions_to_keep
        end

      %{state | version_cache: final_cache}
    else
      state
    end
  end

  defp schedule_cleanup do
    # 5 minutes
    cleanup_interval = Application.get_env(:prismatic_power_graph, :cleanup_interval_ms, 300_000)
    Process.send_after(self(), :cleanup, cleanup_interval)
  end

  defp broadcast_version_created(entity_id, version_id, entity_data) do
    Phoenix.PubSub.broadcast(
      PrismaticPowerGraph.PubSub,
      "entity:#{entity_id}",
      {:version_created, entity_id, version_id, entity_data}
    )

    Phoenix.PubSub.broadcast(
      PrismaticPowerGraph.PubSub,
      "power_graph_updates",
      {:entity_updated, entity_id, version_id}
    )
  rescue
    ArgumentError ->
      # PubSub not started (e.g., in test environment)
      :ok
  end
end

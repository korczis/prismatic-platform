defmodule PrismaticPowerGraph.FileLayout do
  @moduledoc """
  Manages the file system layout for versioned entity and relationship storage.

  Provides a structured directory tree for organizing entities and their version
  history, ensuring efficient access patterns and safe atomic operations.

  Directory structure:
  ```
  priv/power_graph/
  ├── entities/
  │   ├── {type}/
  │   │   └── {id}/
  │   │       ├── current.json          # Latest version
  │   │       ├── metadata.json         # Entity metadata
  │   │       └── versions/
  │   │           ├── v001_{timestamp}.json
  │   │           ├── v002_{timestamp}.json
  │   │           └── ...
  │   └── index/
  │       ├── by_type.json
  │       ├── by_created_at.json
  │       └── by_updated_at.json
  ├── relationships/
  │   └── {from_type}-{to_type}/
  │       └── {relationship_id}/
  │           ├── current.json
  │           └── versions/
  └── metadata/
      ├── schema_version.json
      ├── statistics.json
      └── sync_status.json
  ```
  """

  use GenServer
  require Logger

  alias PrismaticPowerGraph.Entity
  alias PrismaticPowerGraph.Relationship

  @type file_path :: String.t()
  @type entity_path_result :: {:ok, file_path()} | {:error, term()}
  @type relationship_path_result :: {:ok, file_path()} | {:error, term()}

  # Configuration
  @base_path "priv/power_graph"
  @current_schema_version "1.0.0"

  # GenServer API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    base_path = Application.get_env(:prismatic_power_graph, :storage_path, @base_path)

    state = %{
      base_path: base_path,
      schema_version: @current_schema_version,
      initialized: false
    }

    {:ok, state, {:continue, :initialize}}
  end

  @impl true
  def handle_continue(:initialize, state) do
    case initialize_directory_structure(state.base_path) do
      :ok ->
        Logger.info("FileLayout initialized at #{state.base_path}")
        {:noreply, %{state | initialized: true}}

      {:error, reason} ->
        Logger.error("Failed to initialize FileLayout: #{inspect(reason)}")
        {:stop, reason, state}
    end
  end

  @impl true
  def handle_call({:entity_path, entity_id, :current}, _from, state) do
    path =
      Path.join([
        state.base_path,
        "entities",
        extract_type_from_id(entity_id),
        entity_id,
        "current.json"
      ])

    {:reply, {:ok, path}, state}
  end

  def handle_call({:entity_path, entity_id, :metadata}, _from, state) do
    path =
      Path.join([
        state.base_path,
        "entities",
        extract_type_from_id(entity_id),
        entity_id,
        "metadata.json"
      ])

    {:reply, {:ok, path}, state}
  end

  def handle_call({:entity_path, entity_id, :versions_dir}, _from, state) do
    path =
      Path.join([
        state.base_path,
        "entities",
        extract_type_from_id(entity_id),
        entity_id,
        "versions"
      ])

    {:reply, {:ok, path}, state}
  end

  def handle_call({:entity_path, entity_id, {:version, version_id}}, _from, state) do
    versions_dir =
      Path.join([
        state.base_path,
        "entities",
        extract_type_from_id(entity_id),
        entity_id,
        "versions"
      ])

    path = Path.join([versions_dir, "#{version_id}.json"])
    {:reply, {:ok, path}, state}
  end

  def handle_call({:relationship_path, relationship_id, :current}, _from, state) do
    type_dir = extract_relationship_type_dir(relationship_id)

    path =
      Path.join([state.base_path, "relationships", type_dir, relationship_id, "current.json"])

    {:reply, {:ok, path}, state}
  end

  def handle_call({:relationship_path, relationship_id, :versions_dir}, _from, state) do
    type_dir = extract_relationship_type_dir(relationship_id)
    path = Path.join([state.base_path, "relationships", type_dir, relationship_id, "versions"])
    {:reply, {:ok, path}, state}
  end

  def handle_call({:ensure_entity_directory, entity_id}, _from, state) do
    entity_type = extract_type_from_id(entity_id)
    entity_dir = Path.join([state.base_path, "entities", entity_type, entity_id])

    with :ok <- File.mkdir_p(entity_dir),
         :ok <- File.mkdir_p(Path.join([entity_dir, "versions"])) do
      {:reply, :ok, state}
    else
      {:error, reason} ->
        {:reply, {:error, {:directory_creation_failed, reason}}, state}
    end
  end

  def handle_call({:ensure_relationship_directory, relationship_id}, _from, state) do
    type_dir = extract_relationship_type_dir(relationship_id)
    rel_dir = Path.join([state.base_path, "relationships", type_dir, relationship_id])

    with :ok <- File.mkdir_p(rel_dir),
         :ok <- File.mkdir_p(Path.join([rel_dir, "versions"])) do
      {:reply, :ok, state}
    else
      {:error, reason} ->
        {:reply, {:error, {:directory_creation_failed, reason}}, state}
    end
  end

  def handle_call({:list_entities, entity_type}, _from, state) do
    entities_dir = Path.join([state.base_path, "entities", Atom.to_string(entity_type)])

    case File.ls(entities_dir) do
      {:ok, files} ->
        # Filter out non-directories and system files
        entity_ids =
          Enum.filter(files, fn file ->
            path = Path.join([entities_dir, file])
            File.dir?(path) and not String.starts_with?(file, ".")
          end)

        {:reply, {:ok, entity_ids}, state}

      {:error, :enoent} ->
        {:reply, {:ok, []}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:list_entity_versions, entity_id}, _from, state) do
    {:ok, versions_dir} = entity_path(entity_id, :versions_dir)

    case File.ls(versions_dir) do
      {:ok, files} ->
        versions =
          files
          |> Enum.filter(&String.ends_with?(&1, ".json"))
          |> Enum.map(&Path.rootname/1)
          |> Enum.sort()

        {:reply, {:ok, versions}, state}

      {:error, :enoent} ->
        {:reply, {:ok, []}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:get_statistics, _from, state) do
    stats = calculate_storage_statistics(state.base_path)
    {:reply, {:ok, stats}, state}
  end

  # Public API

  @doc """
  Gets the file path for an entity.
  """
  @spec entity_path(
          Entity.entity_id(),
          :current | :metadata | :versions_dir | {:version, String.t()}
        ) ::
          entity_path_result()
  def entity_path(entity_id, type) do
    GenServer.call(__MODULE__, {:entity_path, entity_id, type}, 5_000)
  end

  @doc """
  Gets the file path for a relationship.
  """
  @spec relationship_path(
          Relationship.relationship_id(),
          :current | :versions_dir | {:version, String.t()}
        ) ::
          relationship_path_result()
  def relationship_path(relationship_id, type) do
    GenServer.call(__MODULE__, {:relationship_path, relationship_id, type}, 5_000)
  end

  @doc """
  Ensures the directory structure exists for an entity.
  """
  @spec ensure_entity_directory(Entity.entity_id()) :: :ok | {:error, term()}
  def ensure_entity_directory(entity_id) do
    GenServer.call(__MODULE__, {:ensure_entity_directory, entity_id}, 5_000)
  end

  @doc """
  Ensures the directory structure exists for a relationship.
  """
  @spec ensure_relationship_directory(Relationship.relationship_id()) :: :ok | {:error, term()}
  def ensure_relationship_directory(relationship_id) do
    GenServer.call(__MODULE__, {:ensure_relationship_directory, relationship_id}, 5_000)
  end

  @doc """
  Lists all entity IDs of a specific type.
  """
  @spec list_entities(Entity.entity_type()) :: {:ok, [Entity.entity_id()]} | {:error, term()}
  def list_entities(entity_type) do
    GenServer.call(__MODULE__, {:list_entities, entity_type}, 5_000)
  end

  @doc """
  Lists all version files for an entity.
  """
  @spec list_entity_versions(Entity.entity_id()) :: {:ok, [String.t()]} | {:error, term()}
  def list_entity_versions(entity_id) do
    GenServer.call(__MODULE__, {:list_entity_versions, entity_id}, 5_000)
  end

  @doc """
  Gets storage statistics.
  """
  @spec get_statistics() :: {:ok, map()} | {:error, term()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 5_000)
  end

  @doc """
  Generates a new version ID with timestamp.
  """
  @spec generate_version_id() :: String.t()
  def generate_version_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:microsecond)
    counter = :persistent_term.get({__MODULE__, :version_counter}, 0)
    :persistent_term.put({__MODULE__, :version_counter}, counter + 1)

    "v#{String.pad_leading(to_string(counter + 1), 3, "0")}_#{timestamp}"
  end

  # Private helpers

  defp initialize_directory_structure(base_path) do
    directories = [
      base_path,
      Path.join([base_path, "entities"]),
      Path.join([base_path, "entities", "index"]),
      Path.join([base_path, "relationships"]),
      Path.join([base_path, "metadata"])
    ]

    # Create entity type directories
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

    entity_directories =
      Enum.map(entity_types, fn type ->
        Path.join([base_path, "entities", Atom.to_string(type)])
      end)

    all_directories = directories ++ entity_directories

    Enum.reduce_while(all_directories, :ok, fn dir, :ok ->
      case File.mkdir_p(dir) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, {:mkdir_failed, dir, reason}}}
      end
    end)
    |> case do
      :ok -> initialize_metadata_files(base_path)
      error -> error
    end
  end

  defp initialize_metadata_files(base_path) do
    schema_file = Path.join([base_path, "metadata", "schema_version.json"])
    stats_file = Path.join([base_path, "metadata", "statistics.json"])

    schema_data = %{
      version: @current_schema_version,
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      description: "Prismatic Power Graph storage schema"
    }

    stats_data = %{
      entities: %{},
      relationships: %{},
      last_updated: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    with :ok <- write_json_file(schema_file, schema_data),
         :ok <- write_json_file(stats_file, stats_data) do
      :ok
    end
  end

  defp write_json_file(path, data) do
    case Jason.encode(data, pretty: true) do
      {:ok, json} ->
        File.write(path, json)

      {:error, reason} ->
        {:error, {:json_encode_failed, reason}}
    end
  end

  defp extract_type_from_id(entity_id) do
    case String.split(entity_id, "-", parts: 2) do
      [type, _] -> type
      _ -> "unknown"
    end
  end

  defp extract_relationship_type_dir(relationship_id) do
    # Extract relationship type information from ID
    # Expected format: "rel-{type}-{hash}"
    case String.split(relationship_id, "-", parts: 3) do
      ["rel", type, _hash] -> type
      _ -> "unknown"
    end
  end

  defp calculate_storage_statistics(base_path) do
    entities_dir = Path.join([base_path, "entities"])
    relationships_dir = Path.join([base_path, "relationships"])

    entity_stats = calculate_entity_statistics(entities_dir)
    relationship_stats = calculate_relationship_statistics(relationships_dir)

    %{
      entities: entity_stats,
      relationships: relationship_stats,
      total_size_bytes: entity_stats.total_size_bytes + relationship_stats.total_size_bytes,
      last_calculated: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp calculate_entity_statistics(entities_dir) do
    case File.ls(entities_dir) do
      {:ok, type_dirs} ->
        type_dirs
        |> Enum.filter(fn dir ->
          path = Path.join([entities_dir, dir])
          File.dir?(path) and dir != "index"
        end)
        |> Enum.reduce(
          %{total_entities: 0, total_versions: 0, total_size_bytes: 0, by_type: %{}},
          fn type_dir, acc ->
            type_path = Path.join([entities_dir, type_dir])
            type_stats = calculate_type_statistics(type_path)

            %{
              total_entities: acc.total_entities + type_stats.entity_count,
              total_versions: acc.total_versions + type_stats.version_count,
              total_size_bytes: acc.total_size_bytes + type_stats.size_bytes,
              by_type: Map.put(acc.by_type, type_dir, type_stats)
            }
          end
        )

      {:error, _} ->
        %{total_entities: 0, total_versions: 0, total_size_bytes: 0, by_type: %{}}
    end
  end

  defp calculate_relationship_statistics(relationships_dir) do
    case File.ls(relationships_dir) do
      {:ok, type_dirs} ->
        type_dirs
        |> Enum.filter(fn dir ->
          path = Path.join([relationships_dir, dir])
          File.dir?(path)
        end)
        |> Enum.reduce(%{total_relationships: 0, total_size_bytes: 0, by_type: %{}}, fn type_dir,
                                                                                        acc ->
          type_path = Path.join([relationships_dir, type_dir])
          {:ok, entities} = File.ls(type_path)
          count = length(entities)

          size = calculate_directory_size(type_path)

          %{
            total_relationships: acc.total_relationships + count,
            total_size_bytes: acc.total_size_bytes + size,
            by_type: Map.put(acc.by_type, type_dir, %{count: count, size_bytes: size})
          }
        end)

      {:error, _} ->
        %{total_relationships: 0, total_size_bytes: 0, by_type: %{}}
    end
  end

  defp calculate_type_statistics(type_path) do
    case File.ls(type_path) do
      {:ok, entity_dirs} ->
        entity_count = length(entity_dirs)

        version_count =
          entity_dirs
          |> Enum.reduce(0, fn entity_dir, acc ->
            versions_path = Path.join([type_path, entity_dir, "versions"])

            case File.ls(versions_path) do
              {:ok, versions} -> acc + length(versions)
              {:error, _} -> acc
            end
          end)

        size_bytes = calculate_directory_size(type_path)

        %{entity_count: entity_count, version_count: version_count, size_bytes: size_bytes}

      {:error, _} ->
        %{entity_count: 0, version_count: 0, size_bytes: 0}
    end
  end

  defp calculate_directory_size(dir_path) do
    case File.ls(dir_path) do
      {:ok, files} ->
        files
        |> Enum.reduce(0, fn file, acc ->
          file_path = Path.join([dir_path, file])

          case File.stat(file_path) do
            {:ok, %File.Stat{size: size}} -> acc + size
            {:error, _} -> acc
          end
        end)

      {:error, _} ->
        0
    end
  end
end

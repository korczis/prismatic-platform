defmodule PrismaticAgents.Versioning.SpecLineage do
  @moduledoc """
  Lineage tracking for agent specifications.

  Maintains a complete evolution history of agent specifications,
  tracking version changes, ancestry, and evolution metadata.

  ## Lineage File Structure

  The lineage is stored in `.aiad/agent-lineage.json` with the following structure:

      {
        "agents": {
          "archer-supreme": {
            "current_version": "2.1.0",
            "created_at": "2025-01-01T00:00:00Z",
            "versions": [
              {
                "version": "1.0.0",
                "created_at": "2025-01-01T00:00:00Z",
                "checksum": "sha256:...",
                "reason": "Initial creation"
              },
              {
                "version": "2.0.0",
                "parent": "1.0.0",
                "created_at": "2025-06-01T00:00:00Z",
                "checksum": "sha256:...",
                "reason": "Major capability upgrade",
                "breaking_changes": ["Removed legacy tool support"]
              }
            ]
          }
        },
        "metadata": {
          "last_updated": "2025-12-28T12:00:00Z",
          "total_agents": 370,
          "total_versions": 892
        }
      }

  ## Usage

      # Record a version evolution
      :ok = SpecLineage.record_evolution("archer-supreme", "1.0.0", "2.0.0", %{
        reason: "Major upgrade",
        breaking_changes: ["Changed API"]
      })

      # Get lineage for an agent
      {:ok, history} = SpecLineage.get_lineage("archer-supreme")

      # Get descendants of a version
      {:ok, descendants} = SpecLineage.get_descendants("archer-supreme", "1.0.0")

      # Get ancestors of a version
      {:ok, ancestors} = SpecLineage.get_ancestors("archer-supreme", "2.0.0")

  """

  require Logger

  @lineage_file ".aiad/agent-lineage.json"

  @type agent_id :: String.t()
  @type version :: String.t()
  @type evolution_metadata :: %{
          optional(:reason) => String.t(),
          optional(:breaking_changes) => [String.t()],
          optional(:bump_type) => :major | :minor | :patch,
          optional(:rollback_from) => version(),
          optional(:rollback_to) => version()
        }

  @type version_entry :: %{
          version: version(),
          created_at: String.t(),
          checksum: String.t(),
          reason: String.t(),
          parent: version() | nil,
          breaking_changes: [String.t()]
        }

  @type agent_lineage :: %{
          current_version: version(),
          created_at: String.t(),
          versions: [version_entry()]
        }

  @doc """
  Records an evolution event for an agent specification.

  Creates an entry in the lineage tracking the transition from one version
  to another, along with metadata about the change.

  ## Parameters

  - `agent_id` - The agent identifier
  - `from_version` - The previous version
  - `to_version` - The new version
  - `metadata` - Evolution metadata (reason, breaking_changes, etc.)

  ## Returns

  - `:ok` - Successfully recorded
  - `{:error, reason}` - Error with reason

  """
  @spec record_evolution(agent_id(), version(), version(), evolution_metadata()) ::
          :ok | {:error, term()}
  def record_evolution(agent_id, from_version, to_version, metadata \\ %{}) do
    with {:ok, lineage} <- load_lineage(),
         {:ok, updated} <- add_evolution_entry(lineage, agent_id, from_version, to_version, metadata),
         :ok <- save_lineage(updated) do
      Logger.debug("Recorded evolution: #{agent_id} #{from_version} -> #{to_version}")
      :ok
    end
  end

  @doc """
  Records a snapshot creation for an agent.

  This is called when a snapshot is created to track the checksum
  and timestamp of the immutable copy.

  ## Parameters

  - `agent_id` - The agent identifier
  - `version` - The version being snapshotted
  - `checksum` - SHA256 checksum of the content

  ## Returns

  - `:ok` - Successfully recorded
  - `{:error, reason}` - Error with reason

  """
  @spec record_snapshot(agent_id(), version(), String.t()) :: :ok | {:error, term()}
  def record_snapshot(agent_id, version, checksum) do
    with {:ok, lineage} <- load_lineage(),
         {:ok, updated} <- update_version_checksum(lineage, agent_id, version, checksum),
         :ok <- save_lineage(updated) do
      :ok
    end
  end

  @doc """
  Gets the complete lineage for an agent.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, versions}` - List of version entries sorted by creation time
  - `{:error, reason}` - Error with reason

  """
  @spec get_lineage(agent_id()) :: {:ok, [version_entry()]} | {:error, term()}
  def get_lineage(agent_id) do
    with {:ok, lineage} <- load_lineage() do
      case get_in(lineage, ["agents", agent_id, "versions"]) do
        nil -> {:ok, []}
        versions -> {:ok, versions}
      end
    end
  end

  @doc """
  Gets all descendants of a specific version.

  Returns all versions that evolved from the specified version,
  either directly or through a chain of evolutions.

  ## Parameters

  - `agent_id` - The agent identifier
  - `version` - The ancestor version

  ## Returns

  - `{:ok, descendants}` - List of descendant versions
  - `{:error, reason}` - Error with reason

  """
  @spec get_descendants(agent_id(), version()) :: {:ok, [version()]} | {:error, term()}
  def get_descendants(agent_id, version) do
    with {:ok, versions} <- get_lineage(agent_id) do
      descendants = find_descendants(versions, version, [])
      {:ok, descendants}
    end
  end

  @doc """
  Gets all ancestors of a specific version.

  Returns the chain of versions leading to the specified version,
  tracing back through the parent relationships.

  ## Parameters

  - `agent_id` - The agent identifier
  - `version` - The descendant version

  ## Returns

  - `{:ok, ancestors}` - List of ancestor versions (oldest first)
  - `{:error, reason}` - Error with reason

  """
  @spec get_ancestors(agent_id(), version()) :: {:ok, [version()]} | {:error, term()}
  def get_ancestors(agent_id, version) do
    with {:ok, versions} <- get_lineage(agent_id) do
      ancestors = find_ancestors(versions, version, [])
      {:ok, Enum.reverse(ancestors)}
    end
  end

  @doc """
  Gets the current version of an agent from lineage.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, version}` - Current version string
  - `{:error, :not_found}` - Agent not in lineage

  """
  @spec get_current_version(agent_id()) :: {:ok, version()} | {:error, :not_found}
  def get_current_version(agent_id) do
    with {:ok, lineage} <- load_lineage() do
      case get_in(lineage, ["agents", agent_id, "current_version"]) do
        nil -> {:error, :not_found}
        version -> {:ok, version}
      end
    end
  end

  @doc """
  Gets a specific version entry from lineage.

  ## Parameters

  - `agent_id` - The agent identifier
  - `version` - The version to retrieve

  ## Returns

  - `{:ok, entry}` - Version entry map
  - `{:error, :not_found}` - Version not found

  """
  @spec get_version_entry(agent_id(), version()) :: {:ok, version_entry()} | {:error, :not_found}
  def get_version_entry(agent_id, version) do
    with {:ok, versions} <- get_lineage(agent_id) do
      case Enum.find(versions, &(&1["version"] == version)) do
        nil -> {:error, :not_found}
        entry -> {:ok, entry}
      end
    end
  end

  @doc """
  Lists all agents in the lineage.

  ## Returns

  - `{:ok, agent_ids}` - List of agent identifiers
  - `{:error, reason}` - Error with reason

  """
  @spec list_agents() :: {:ok, [agent_id()]} | {:error, term()}
  def list_agents do
    with {:ok, lineage} <- load_lineage() do
      agents = Map.keys(lineage["agents"] || %{})
      {:ok, agents}
    end
  end

  @doc """
  Gets lineage statistics.

  ## Returns

  - `{:ok, stats}` - Map with lineage statistics
  - `{:error, reason}` - Error with reason

  """
  @spec get_statistics() :: {:ok, map()} | {:error, term()}
  def get_statistics do
    with {:ok, lineage} <- load_lineage() do
      agents = lineage["agents"] || %{}

      total_versions =
        agents
        |> Enum.map(fn {_id, data} -> length(data["versions"] || []) end)
        |> Enum.sum()

      stats = %{
        total_agents: map_size(agents),
        total_versions: total_versions,
        last_updated: lineage["metadata"]["last_updated"],
        agents_with_multiple_versions:
          Enum.count(agents, fn {_id, data} -> length(data["versions"] || []) > 1 end)
      }

      {:ok, stats}
    end
  end

  @doc """
  Initializes the lineage file if it doesn't exist.

  ## Returns

  - `:ok` - Successfully initialized
  - `{:error, reason}` - Error with reason

  """
  @spec initialize() :: :ok | {:error, term()}
  def initialize do
    if File.exists?(@lineage_file) do
      :ok
    else
      initial_lineage = %{
        "agents" => %{},
        "metadata" => %{
          "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "last_updated" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "version" => "1.0.0",
          "total_agents" => 0,
          "total_versions" => 0
        }
      }

      # Ensure directory exists
      :ok = File.mkdir_p(Path.dirname(@lineage_file))
      save_lineage(initial_lineage)
    end
  end

  # Private Functions

  defp load_lineage do
    case File.read(@lineage_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> {:ok, data}
          {:error, _} -> {:error, :invalid_json}
        end

      {:error, :enoent} ->
        # Initialize if doesn't exist
        :ok = initialize()
        load_lineage()

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp save_lineage(lineage) do
    # Update metadata
    updated =
      put_in(lineage, ["metadata", "last_updated"], DateTime.utc_now() |> DateTime.to_iso8601())

    agents = updated["agents"] || %{}

    total_versions =
      agents
      |> Enum.map(fn {_id, data} -> length(data["versions"] || []) end)
      |> Enum.sum()

    updated =
      updated
      |> put_in(["metadata", "total_agents"], map_size(agents))
      |> put_in(["metadata", "total_versions"], total_versions)

    case Jason.encode(updated, pretty: true) do
      {:ok, json} ->
        :ok = File.mkdir_p(Path.dirname(@lineage_file))
        File.write(@lineage_file, json)

      {:error, reason} ->
        {:error, {:encode_failed, reason}}
    end
  end

  defp add_evolution_entry(lineage, agent_id, from_version, to_version, metadata) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    new_entry = %{
      "version" => to_version,
      "parent" => from_version,
      "created_at" => timestamp,
      "checksum" => nil,
      "reason" => metadata[:reason] || "Version evolution",
      "breaking_changes" => metadata[:breaking_changes] || [],
      "bump_type" => to_string(Map.get(metadata, :bump_type, :unknown))
    }

    # Add rollback info if present
    new_entry =
      if Map.get(metadata, :rollback_from) do
        Map.merge(new_entry, %{
          "rollback_from" => Map.get(metadata, :rollback_from),
          "rollback_to" => Map.get(metadata, :rollback_to)
        })
      else
        new_entry
      end

    # Get or create agent entry
    agent_data =
      get_in(lineage, ["agents", agent_id]) ||
        %{
          "current_version" => from_version,
          "created_at" => timestamp,
          "versions" => []
        }

    # Check if we need to add initial version entry
    versions = agent_data["versions"] || []

    versions =
      if Enum.empty?(versions) and from_version != nil do
        [
          %{
            "version" => from_version,
            "parent" => nil,
            "created_at" => agent_data["created_at"],
            "checksum" => nil,
            "reason" => "Initial version",
            "breaking_changes" => []
          }
        ]
      else
        versions
      end

    # Add new entry
    updated_versions = versions ++ [new_entry]

    updated_agent = %{
      agent_data
      | "current_version" => to_version,
        "versions" => updated_versions
    }

    updated_lineage = put_in(lineage, ["agents", agent_id], updated_agent)

    {:ok, updated_lineage}
  end

  defp update_version_checksum(lineage, agent_id, version, checksum) do
    case get_in(lineage, ["agents", agent_id, "versions"]) do
      nil ->
        # Create initial entry if it doesn't exist
        timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

        initial_entry = %{
          "version" => version,
          "parent" => nil,
          "created_at" => timestamp,
          "checksum" => checksum,
          "reason" => "Initial snapshot",
          "breaking_changes" => []
        }

        agent_data = %{
          "current_version" => version,
          "created_at" => timestamp,
          "versions" => [initial_entry]
        }

        {:ok, put_in(lineage, ["agents", agent_id], agent_data)}

      versions ->
        # Update existing entry
        updated_versions =
          Enum.map(versions, fn entry ->
            if entry["version"] == version do
              Map.put(entry, "checksum", checksum)
            else
              entry
            end
          end)

        # If version not found, add it
        updated_versions =
          if Enum.any?(updated_versions, &(&1["version"] == version)) do
            updated_versions
          else
            timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

            new_entry = %{
              "version" => version,
              "parent" => nil,
              "created_at" => timestamp,
              "checksum" => checksum,
              "reason" => "Snapshot created",
              "breaking_changes" => []
            }

            updated_versions ++ [new_entry]
          end

        {:ok, put_in(lineage, ["agents", agent_id, "versions"], updated_versions)}
    end
  end

  defp find_descendants(versions, parent_version, acc) do
    direct_children =
      versions
      |> Enum.filter(&(&1["parent"] == parent_version))
      |> Enum.map(& &1["version"])

    if Enum.empty?(direct_children) do
      acc
    else
      # Recursively find descendants of each child
      Enum.reduce(direct_children, acc ++ direct_children, fn child, acc2 ->
        find_descendants(versions, child, acc2)
      end)
    end
  end

  defp find_ancestors(versions, version, acc) do
    case Enum.find(versions, &(&1["version"] == version)) do
      nil ->
        acc

      entry ->
        parent = entry["parent"]

        if parent do
          find_ancestors(versions, parent, [parent | acc])
        else
          acc
        end
    end
  end
end

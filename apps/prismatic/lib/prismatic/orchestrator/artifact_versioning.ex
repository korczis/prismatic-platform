defmodule Prismatic.Orchestrator.ArtifactVersioning do
  @moduledoc """
  Version control and history management for artifacts.

  Provides semantic versioning, version history tracking, diff generation,
  and rollback capabilities for orchestrator artifacts.

  ## Features

  - **Semantic Versioning**: Standard semver format (MAJOR.MINOR.PATCH)
  - **Version History**: Complete lineage tracking with parent relationships
  - **Diff Generation**: Automatic diffing between versions
  - **Rollback**: Safe rollback to previous versions
  - **Version Metadata**: Track who/when/why for each version

  ## Versioning Rules

  1. **MAJOR** - Breaking changes to data structure
  2. **MINOR** - New fields added (backward compatible)
  3. **PATCH** - Data corrections or metadata updates

  ## Usage Examples

      # Create new version
      {:ok, v2} = ArtifactVersioning.create_version(artifact_v1, :minor, %{
        reason: "Added analysis confidence score",
        changed_by: "IR.Engine"
      })

      # Get version history
      {:ok, history} = ArtifactVersioning.get_history(artifact_id)

      # Generate diff
      {:ok, diff} = ArtifactVersioning.diff(artifact_v1, artifact_v2)

      # Rollback to previous version
      {:ok, rolled_back} = ArtifactVersioning.rollback(artifact_v2)
  """

  require Logger

  alias Prismatic.Orchestrator.Artifact
  alias Prismatic.Orchestrator.ArtifactStore

  @type version :: String.t()
  @type version_bump :: :major | :minor | :patch
  @type version_metadata :: %{
          reason: String.t(),
          changed_by: String.t(),
          timestamp: DateTime.t()
        }

  @doc """
  Create new version of artifact with bumped version number.

  ## Parameters

  - `artifact` - Current artifact
  - `bump` - Version bump type (:major, :minor, :patch)
  - `metadata` - Version change metadata

  ## Returns

  - `{:ok, new_artifact}` - New version created
  - `{:error, reason}` - Version creation failed

  ## Examples

      iex> artifact = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})
      iex> {:ok, v2} = ArtifactVersioning.create_version(artifact, :patch, %{
      ...>   reason: "Fixed typo",
      ...>   changed_by: "admin"
      ...> })
      iex> v2.version
      "1.0.1"
      iex> v2.parent_id == artifact.id
      true
  """
  @spec create_version(Artifact.t(), version_bump(), map()) ::
          {:ok, Artifact.t()} | {:error, term()}
  def create_version(artifact, bump, change_metadata)
      when bump in [:major, :minor, :patch] do
    new_version = bump_version(artifact.version, bump)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Create new artifact with incremented version
    new_artifact = %{
      artifact
      | version: new_version,
        parent_id: artifact.id,
        # Create new ID for the new version (different seq for uniqueness)
        id: generate_version_id(artifact),
        created_at: now,
        metadata:
          Map.merge(artifact.metadata, %{
            version_history: %{
              previous_version: artifact.version,
              bump_type: bump,
              reason: Map.get(change_metadata, :reason, "No reason provided"),
              changed_by: Map.get(change_metadata, :changed_by, "system"),
              timestamp: DateTime.to_iso8601(now)
            }
          })
    }

    {:ok, new_artifact}
  rescue
    error ->
      Logger.error("Failed to create artifact version",
        artifact_id: artifact.id,
        error: inspect(error)
      )

      {:error, {:version_creation_failed, error}}
  end

  @doc """
  Bump semantic version number.

  ## Examples

      iex> ArtifactVersioning.bump_version("1.0.0", :major)
      "2.0.0"

      iex> ArtifactVersioning.bump_version("1.0.0", :minor)
      "1.1.0"

      iex> ArtifactVersioning.bump_version("1.0.0", :patch)
      "1.0.1"

      iex> ArtifactVersioning.bump_version("1.2.3", :major)
      "2.0.0"
  """
  @spec bump_version(version(), version_bump()) :: version()
  def bump_version(version, bump) do
    [major, minor, patch] =
      version
      |> String.split(".")
      |> Enum.map(&String.to_integer/1)

    case bump do
      :major -> "#{major + 1}.0.0"
      :minor -> "#{major}.#{minor + 1}.0"
      :patch -> "#{major}.#{minor}.#{patch + 1}"
    end
  end

  @doc """
  Get version history for artifact.

  Traverses parent relationships to build complete version lineage.

  ## Parameters

  - `artifact_id` - Artifact ID to get history for

  ## Returns

  - `{:ok, history}` - List of artifacts in version order (oldest first)
  - `{:error, :not_found}` - Artifact not found

  ## Examples

      iex> {:ok, history} = ArtifactVersioning.get_history("artifact-123")
      iex> Enum.map(history, & &1.version)
      ["1.0.0", "1.0.1", "1.1.0"]
  """
  @spec get_history(String.t()) :: {:ok, [Artifact.t()]} | {:error, :not_found}
  def get_history(artifact_id) do
    case ArtifactStore.get(artifact_id) do
      {:ok, artifact} ->
        history = build_history_chain(artifact, [])
        {:ok, Enum.reverse(history)}

      {:error, :not_found} = error ->
        error
    end
  end

  @doc """
  Generate diff between two artifact versions.

  Produces structured diff showing added, removed, and changed fields.

  ## Parameters

  - `old_artifact` - Previous version
  - `new_artifact` - Current version

  ## Returns

  - `{:ok, diff}` - Diff structure
  - `{:error, :incompatible_artifacts}` - Artifacts not comparable

  ## Diff Structure

      %{
        version_change: {old_version, new_version},
        data_changes: %{
          added: [...],
          removed: [...],
          modified: [...]
        },
        metadata_changes: %{...}
      }

  ## Examples

      iex> {:ok, diff} = ArtifactVersioning.diff(artifact_v1, artifact_v2)
      iex> diff.version_change
      {"1.0.0", "1.0.1"}
  """
  @spec diff(Artifact.t(), Artifact.t()) :: {:ok, map()} | {:error, :incompatible_artifacts}
  def diff(old_artifact, new_artifact) do
    # Verify artifacts are related
    if old_artifact.job_id != new_artifact.job_id do
      {:error, :incompatible_artifacts}
    else
      diff_result = %{
        version_change: {old_artifact.version, new_artifact.version},
        data_changes: compute_data_diff(old_artifact.data, new_artifact.data),
        metadata_changes: compute_metadata_diff(old_artifact.metadata, new_artifact.metadata),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, diff_result}
    end
  end

  @doc """
  Rollback to previous version.

  Creates new artifact based on parent version with incremented version.

  ## Parameters

  - `artifact` - Current artifact to rollback

  ## Returns

  - `{:ok, rolled_back_artifact}` - Rollback successful
  - `{:error, :no_parent}` - No parent version to rollback to

  ## Examples

      iex> {:ok, rolled_back} = ArtifactVersioning.rollback(artifact_v2)
      iex> rolled_back.data == artifact_v1.data
      true
  """
  @spec rollback(Artifact.t()) :: {:ok, Artifact.t()} | {:error, :no_parent}
  def rollback(artifact) do
    case artifact.parent_id do
      nil ->
        {:error, :no_parent}

      parent_id ->
        case ArtifactStore.get(parent_id) do
          {:ok, parent_artifact} ->
            # Create new version based on parent data
            rolled_back = %{
              artifact
              | data: parent_artifact.data,
                version: bump_version(artifact.version, :patch),
                metadata:
                  Map.merge(artifact.metadata, %{
                    rollback: %{
                      from_version: artifact.version,
                      to_version: parent_artifact.version,
                      timestamp:
                        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
                    }
                  })
            }

            {:ok, rolled_back}

          {:error, :not_found} ->
            {:error, :parent_not_found}
        end
    end
  end

  @doc """
  Compare two versions to determine order.

  ## Examples

      iex> ArtifactVersioning.compare_versions("1.0.0", "2.0.0")
      :lt

      iex> ArtifactVersioning.compare_versions("2.0.0", "1.0.0")
      :gt

      iex> ArtifactVersioning.compare_versions("1.0.0", "1.0.0")
      :eq
  """
  @spec compare_versions(version(), version()) :: :lt | :eq | :gt
  def compare_versions(v1, v2) do
    [major1, minor1, patch1] = parse_version(v1)
    [major2, minor2, patch2] = parse_version(v2)

    cond do
      major1 < major2 -> :lt
      major1 > major2 -> :gt
      minor1 < minor2 -> :lt
      minor1 > minor2 -> :gt
      patch1 < patch2 -> :lt
      patch1 > patch2 -> :gt
      true -> :eq
    end
  end

  # === Private Functions ===

  @spec generate_version_id(Artifact.t()) :: String.t()
  defp generate_version_id(artifact) do
    # Generate unique ID for version by appending version suffix
    "#{artifact.id}-v#{String.replace(artifact.version, ".", "-")}"
  end

  @spec build_history_chain(Artifact.t(), [Artifact.t()]) :: [Artifact.t()]
  defp build_history_chain(artifact, acc) do
    acc = [artifact | acc]

    case artifact.parent_id do
      nil ->
        acc

      parent_id ->
        case ArtifactStore.get(parent_id) do
          {:ok, parent} -> build_history_chain(parent, acc)
          {:error, :not_found} -> acc
        end
    end
  end

  @spec compute_data_diff(map(), map()) :: map()
  defp compute_data_diff(old_data, new_data) when is_map(old_data) and is_map(new_data) do
    old_keys = MapSet.new(Map.keys(old_data))
    new_keys = MapSet.new(Map.keys(new_data))

    added_keys = MapSet.difference(new_keys, old_keys) |> MapSet.to_list()
    removed_keys = MapSet.difference(old_keys, new_keys) |> MapSet.to_list()
    common_keys = MapSet.intersection(old_keys, new_keys) |> MapSet.to_list()

    modified_keys =
      Enum.filter(common_keys, fn key ->
        Map.get(old_data, key) != Map.get(new_data, key)
      end)

    %{
      added: Enum.map(added_keys, fn key -> {key, Map.get(new_data, key)} end),
      removed: Enum.map(removed_keys, fn key -> {key, Map.get(old_data, key)} end),
      modified:
        Enum.map(modified_keys, fn key ->
          {key, %{old: Map.get(old_data, key), new: Map.get(new_data, key)}}
        end)
    }
  end

  defp compute_data_diff(old_data, new_data) do
    # For non-map data, just show full old/new
    %{
      added: [],
      removed: [],
      modified: [
        {:data,
         %{
           old: old_data,
           new: new_data
         }}
      ]
    }
  end

  @spec compute_metadata_diff(map(), map()) :: map()
  defp compute_metadata_diff(old_meta, new_meta) do
    compute_data_diff(old_meta, new_meta)
  end

  @spec parse_version(version()) :: [integer()]
  defp parse_version(version) do
    version
    |> String.split(".")
    |> Enum.map(&String.to_integer/1)
  end
end

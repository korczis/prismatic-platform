defmodule PrismaticAgents.Versioning.SpecVersioner do
  @moduledoc """
  Core versioning logic for agent specifications.

  Provides immutable snapshots, semantic versioning, and version comparison
  capabilities for agent specifications. This module ensures that agent specs
  are versioned properly with complete audit trails.

  ## Architecture

  The versioning system uses:
  - Semantic versioning (MAJOR.MINOR.PATCH)
  - Immutable snapshots stored in `.aiad/agent-snapshots/`
  - SHA256 checksums for integrity verification
  - JSON lineage tracking for evolution history

  ## Usage

      # Bump agent version
      {:ok, new_version} = SpecVersioner.bump_version("archer-supreme", :minor)

      # Create snapshot
      {:ok, snapshot_path} = SpecVersioner.create_snapshot("archer-supreme")

      # Get version history
      {:ok, history} = SpecVersioner.get_history("archer-supreme")

      # Compare versions
      {:ok, diff} = SpecVersioner.diff_versions("archer-supreme", "1.0.0", "2.0.0")

      # Rollback to previous version
      {:ok, _} = SpecVersioner.rollback("archer-supreme", "1.0.0")

  """

  require Logger

  alias PrismaticAgents.Versioning.SpecLineage

  @agents_dir ".aiad/agents"
  @snapshots_dir ".aiad/agent-snapshots"
  @version_pattern ~r/^(\d+)\.(\d+)\.(\d+)$/

  @type version :: String.t()
  @type agent_id :: String.t()
  @type bump_type :: :major | :minor | :patch
  @type version_info :: %{
          version: version(),
          created_at: DateTime.t(),
          checksum: String.t(),
          reason: String.t(),
          parent: version() | nil,
          breaking_changes: [String.t()]
        }

  @doc """
  Bumps the version of an agent specification.

  ## Parameters

  - `agent_id` - The agent identifier (e.g., "archer-supreme")
  - `bump_type` - The type of version bump (:major, :minor, :patch)
  - `opts` - Optional parameters:
    - `:reason` - Reason for the version change
    - `:breaking_changes` - List of breaking changes (for major bumps)

  ## Returns

  - `{:ok, new_version}` - The new version string
  - `{:error, reason}` - Error with reason

  ## Examples

      iex> SpecVersioner.bump_version("archer-supreme", :minor, reason: "Added new capability")
      {:ok, "2.1.0"}

  """
  @spec bump_version(agent_id(), bump_type(), keyword()) :: {:ok, version()} | {:error, term()}
  def bump_version(agent_id, bump_type, opts \\ []) do
    with {:ok, agent_path} <- find_agent_spec(agent_id),
         {:ok, content} <- File.read(agent_path),
         {:ok, current_version} <- extract_version(content),
         {:ok, new_version} <- calculate_new_version(current_version, bump_type),
         {:ok, _} <- create_snapshot(agent_id),
         {:ok, updated_content} <- update_version_in_content(content, current_version, new_version),
         :ok <- File.write(agent_path, updated_content),
         :ok <-
           SpecLineage.record_evolution(agent_id, current_version, new_version, %{
             reason: Keyword.get(opts, :reason, "Version bump: #{bump_type}"),
             breaking_changes: Keyword.get(opts, :breaking_changes, []),
             bump_type: bump_type
           }) do
      Logger.info("Bumped #{agent_id} from #{current_version} to #{new_version}")
      {:ok, new_version}
    end
  end

  @doc """
  Creates an immutable snapshot of an agent specification.

  The snapshot is stored in `.aiad/agent-snapshots/{agent_id}/v{version}.agent.md`
  with a SHA256 checksum for integrity verification.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, snapshot_path}` - Path to the created snapshot
  - `{:error, reason}` - Error with reason

  """
  @spec create_snapshot(agent_id()) :: {:ok, String.t()} | {:error, term()}
  def create_snapshot(agent_id) do
    with {:ok, agent_path} <- find_agent_spec(agent_id),
         {:ok, content} <- File.read(agent_path),
         {:ok, version} <- extract_version(content),
         {:ok, snapshot_path} <- write_snapshot(agent_id, version, content) do
      Logger.info("Created snapshot for #{agent_id} v#{version} at #{snapshot_path}")
      {:ok, snapshot_path}
    end
  end

  @doc """
  Creates snapshots for all agents in the registry.

  ## Returns

  - `{:ok, count}` - Number of snapshots created
  - `{:error, reason}` - Error with reason

  """
  @spec create_all_snapshots() :: {:ok, non_neg_integer()} | {:error, term()}
  def create_all_snapshots do
    {:ok, agents} = list_all_agents()

    results =
      Enum.map(agents, fn agent_id ->
        case create_snapshot(agent_id) do
          {:ok, _path} -> {:ok, agent_id}
          {:error, reason} -> {:error, {agent_id, reason}}
        end
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(failed) do
      {:ok, successful}
    else
      Logger.warning("Some snapshots failed: #{inspect(failed)}")
      {:ok, successful}
    end
  end

  @doc """
  Gets the version history for an agent.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, history}` - List of version info maps
  - `{:error, reason}` - Error with reason

  """
  @spec get_history(agent_id()) :: {:ok, [version_info()]} | {:error, term()}
  def get_history(agent_id) do
    SpecLineage.get_lineage(agent_id)
  end

  @doc """
  Compares two versions of an agent specification.

  Returns a semantic diff showing what changed between versions.

  ## Parameters

  - `agent_id` - The agent identifier
  - `v1` - First version string
  - `v2` - Second version string

  ## Returns

  - `{:ok, diff}` - Map containing diff information
  - `{:error, reason}` - Error with reason

  """
  @spec diff_versions(agent_id(), version(), version()) :: {:ok, map()} | {:error, term()}
  def diff_versions(agent_id, v1, v2) do
    with {:ok, content1} <- read_snapshot(agent_id, v1),
         {:ok, content2} <- read_snapshot(agent_id, v2) do
      diff = compute_diff(content1, content2, v1, v2)
      {:ok, diff}
    end
  end

  @doc """
  Rolls back an agent specification to a previous version.

  This creates a new snapshot of the current state before rolling back,
  then restores the content from the specified version.

  ## Parameters

  - `agent_id` - The agent identifier
  - `target_version` - The version to roll back to
  - `opts` - Optional parameters:
    - `:reason` - Reason for the rollback

  ## Returns

  - `{:ok, new_version}` - The new version after rollback (incremented patch)
  - `{:error, reason}` - Error with reason

  """
  @spec rollback(agent_id(), version(), keyword()) :: {:ok, version()} | {:error, term()}
  def rollback(agent_id, target_version, opts \\ []) do
    reason = Keyword.get(opts, :reason, "Rollback to v#{target_version}")

    with {:ok, agent_path} <- find_agent_spec(agent_id),
         {:ok, current_content} <- File.read(agent_path),
         {:ok, current_version} <- extract_version(current_content),
         {:ok, _} <- create_snapshot(agent_id),
         {:ok, target_content} <- read_snapshot(agent_id, target_version),
         {:ok, new_version} <- calculate_new_version(current_version, :patch),
         {:ok, updated_content} <-
           update_version_in_content(target_content, target_version, new_version),
         :ok <- File.write(agent_path, updated_content),
         :ok <-
           SpecLineage.record_evolution(agent_id, current_version, new_version, %{
             reason: reason,
             rollback_from: current_version,
             rollback_to: target_version,
             breaking_changes: []
           }) do
      Logger.info("Rolled back #{agent_id} to v#{target_version} as v#{new_version}")
      {:ok, new_version}
    end
  end

  @doc """
  Gets the current version of an agent specification.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, version}` - Current version string
  - `{:error, reason}` - Error with reason

  """
  @spec get_current_version(agent_id()) :: {:ok, version()} | {:error, term()}
  def get_current_version(agent_id) do
    with {:ok, agent_path} <- find_agent_spec(agent_id),
         {:ok, content} <- File.read(agent_path) do
      extract_version(content)
    end
  end

  @doc """
  Validates that a version string follows semantic versioning.

  ## Parameters

  - `version` - Version string to validate

  ## Returns

  - `{:ok, version}` - If valid
  - `{:error, :invalid_version}` - If invalid

  """
  @spec validate_version(version()) :: {:ok, version()} | {:error, :invalid_version}
  def validate_version(version) do
    if Regex.match?(@version_pattern, version) do
      {:ok, version}
    else
      {:error, :invalid_version}
    end
  end

  @doc """
  Compares two semantic versions.

  ## Returns

  - `:gt` if v1 > v2
  - `:lt` if v1 < v2
  - `:eq` if v1 == v2

  """
  @spec compare_versions(version(), version()) :: :gt | :lt | :eq | {:error, term()}
  def compare_versions(v1, v2) do
    with {:ok, {maj1, min1, patch1}} <- parse_version(v1),
         {:ok, {maj2, min2, patch2}} <- parse_version(v2) do
      cond do
        maj1 > maj2 -> :gt
        maj1 < maj2 -> :lt
        min1 > min2 -> :gt
        min1 < min2 -> :lt
        patch1 > patch2 -> :gt
        patch1 < patch2 -> :lt
        true -> :eq
      end
    end
  end

  @doc """
  Checks if an agent has any snapshots.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `true` if snapshots exist
  - `false` otherwise

  """
  @spec has_snapshots?(agent_id()) :: boolean()
  def has_snapshots?(agent_id) do
    snapshot_dir = Path.join([@snapshots_dir, agent_id])

    case File.ls(snapshot_dir) do
      {:ok, files} -> Enum.any?(files, &String.ends_with?(&1, ".agent.md"))
      {:error, _} -> false
    end
  end

  @doc """
  Lists all available snapshots for an agent.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, versions}` - List of version strings
  - `{:error, reason}` - Error with reason

  """
  @spec list_snapshots(agent_id()) :: {:ok, [version()]} | {:error, term()}
  def list_snapshots(agent_id) do
    snapshot_dir = Path.join([@snapshots_dir, agent_id])

    case File.ls(snapshot_dir) do
      {:ok, files} ->
        versions =
          files
          |> Enum.filter(&String.ends_with?(&1, ".agent.md"))
          |> Enum.map(&extract_version_from_filename/1)
          |> Enum.reject(&is_nil/1)
          |> Enum.sort(&(compare_versions(&1, &2) == :gt))

        {:ok, versions}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Detects if an agent spec has changed since its last snapshot.

  ## Parameters

  - `agent_id` - The agent identifier

  ## Returns

  - `{:ok, :changed}` - If content has changed
  - `{:ok, :unchanged}` - If content is unchanged
  - `{:ok, :no_snapshot}` - If no snapshot exists
  - `{:error, reason}` - Error with reason

  """
  @spec detect_changes(agent_id()) :: {:ok, :changed | :unchanged | :no_snapshot} | {:error, term()}
  def detect_changes(agent_id) do
    with {:ok, agent_path} <- find_agent_spec(agent_id),
         {:ok, current_content} <- File.read(agent_path),
         {:ok, current_version} <- extract_version(current_content) do
      case read_snapshot(agent_id, current_version) do
        {:ok, snapshot_content} ->
          current_checksum = compute_checksum(current_content)
          snapshot_checksum = compute_checksum(snapshot_content)

          if current_checksum == snapshot_checksum do
            {:ok, :unchanged}
          else
            {:ok, :changed}
          end

        {:error, :snapshot_not_found} ->
          {:ok, :no_snapshot}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # Private Functions

  defp find_agent_spec(agent_id) do
    # Search in multiple locations
    search_paths = [
      Path.join([@agents_dir, "#{agent_id}.agent.md"]),
      Path.join([@agents_dir, "**", "#{agent_id}.agent.md"])
    ]

    # Agent files are searched across multiple umbrella app locations
    # credo:disable-for-lines:4 Credo.Check.Warning.ExpensivePathWildcard
    found =
      search_paths
      |> Enum.flat_map(&Path.wildcard/1)
      |> Enum.find(&File.exists?/1)

    case found do
      nil -> {:error, {:agent_not_found, agent_id}}
      path -> {:ok, path}
    end
  end

  defp extract_version(content) do
    # Try multiple patterns for version extraction
    patterns = [
      # YAML frontmatter: version: "1.0.0" or version: 1.0.0
      ~r/(?:^|\n)\s*version:\s*["']?(\d+\.\d+\.\d+)["']?/,
      # agent-spec yaml block
      ~r/version:\s*["']?(\d+\.\d+\.\d+)["']?/,
      # **Version**: header style
      ~r/\*\*Version\*\*:\s*(\d+\.\d+\.\d+)/
    ]

    result =
      Enum.find_value(patterns, fn pattern ->
        case Regex.run(pattern, content) do
          [_, version] -> version
          _ -> nil
        end
      end)

    case result do
      nil -> {:error, :version_not_found}
      version -> {:ok, version}
    end
  end

  defp calculate_new_version(current_version, bump_type) do
    with {:ok, {major, minor, patch}} <- parse_version(current_version) do
      new_version =
        case bump_type do
          :major -> "#{major + 1}.0.0"
          :minor -> "#{major}.#{minor + 1}.0"
          :patch -> "#{major}.#{minor}.#{patch + 1}"
        end

      {:ok, new_version}
    end
  end

  defp parse_version(version) do
    case Regex.run(@version_pattern, version) do
      [_, major, minor, patch] ->
        {:ok, {String.to_integer(major), String.to_integer(minor), String.to_integer(patch)}}

      _ ->
        {:error, {:invalid_version, version}}
    end
  end

  defp update_version_in_content(content, old_version, new_version) do
    # Replace version in multiple possible formats
    updated =
      content
      |> String.replace(~r/(version:\s*["']?)#{Regex.escape(old_version)}(["']?)/, "\\g{1}#{new_version}\\g{2}")
      |> String.replace(~r/(\*\*Version\*\*:\s*)#{Regex.escape(old_version)}/, "\\g{1}#{new_version}")

    {:ok, updated}
  end

  defp write_snapshot(agent_id, version, content) do
    snapshot_dir = Path.join([@snapshots_dir, agent_id])
    snapshot_path = Path.join(snapshot_dir, "v#{version}.agent.md")

    # Create directory if it doesn't exist
    :ok = File.mkdir_p(snapshot_dir)

    # Check if snapshot already exists
    if File.exists?(snapshot_path) do
      {:ok, snapshot_path}
    else
      # Write snapshot with checksum header
      checksum = compute_checksum(content)
      timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

      snapshot_content = """
      <!-- SNAPSHOT METADATA
      version: #{version}
      created_at: #{timestamp}
      checksum: #{checksum}
      -->

      #{content}
      """

      case File.write(snapshot_path, snapshot_content) do
        :ok ->
          # Also update lineage
          SpecLineage.record_snapshot(agent_id, version, checksum)
          {:ok, snapshot_path}

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end
    end
  end

  defp read_snapshot(agent_id, version) do
    snapshot_path = Path.join([@snapshots_dir, agent_id, "v#{version}.agent.md"])

    case File.read(snapshot_path) do
      {:ok, content} ->
        # Strip snapshot metadata header
        cleaned = Regex.replace(~r/<!-- SNAPSHOT METADATA.*?-->\s*/s, content, "")
        {:ok, cleaned}

      {:error, :enoent} ->
        {:error, :snapshot_not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp compute_checksum(content) do
    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
  end

  defp compute_diff(content1, content2, v1, v2) do
    lines1 = String.split(content1, "\n")
    lines2 = String.split(content2, "\n")

    added = lines2 -- lines1
    removed = lines1 -- lines2

    %{
      from_version: v1,
      to_version: v2,
      lines_added: length(added),
      lines_removed: length(removed),
      added_lines: Enum.take(added, 50),
      removed_lines: Enum.take(removed, 50),
      total_changes: length(added) + length(removed),
      content_changed: content1 != content2
    }
  end

  defp extract_version_from_filename(filename) do
    case Regex.run(~r/v(\d+\.\d+\.\d+)\.agent\.md$/, filename) do
      [_, version] -> version
      _ -> nil
    end
  end

  defp list_all_agents do
    # credo:disable-for-next-line Credo.Check.Warning.ExpensivePathWildcard
    # AIAD agent files are dynamic configuration, not git-tracked source
    agent_files = Path.wildcard(Path.join(@agents_dir, "**/*.agent.md"))

    agents =
      agent_files
      |> Enum.map(&extract_agent_id_from_path/1)
      |> Enum.reject(&is_nil/1)

    {:ok, agents}
  end

  defp extract_agent_id_from_path(path) do
    path
    |> Path.basename()
    |> String.replace(".agent.md", "")
  end
end

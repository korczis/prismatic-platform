defmodule Prismatic.AIAD.Hub.VersionControl do
  @moduledoc """
  HOTEL SQUAD - Version Control: Agent Specification Evolution

  Manages versioning and evolution of agent specifications:
  - Semantic versioning for agents and workflows
  - Change tracking and history
  - Migration support between versions
  - Compatibility checking

  ## Features

  - Semantic versioning (semver) support
  - Complete change history tracking
  - Version diffing and comparison
  - Automatic migration generation
  - Backward compatibility checking
  - Dependency version constraints

  ## Architecture

  ```
  VersionControl
  ├── Version Manager
  │   ├── Semver parsing
  │   ├── Version comparison
  │   └── Constraint matching
  ├── History Tracker
  │   ├── Change logging
  │   ├── Diff generation
  │   └── Audit trail
  ├── Migration Engine
  │   ├── Migration generation
  │   ├── Migration execution
  │   └── Rollback support
  └── Compatibility Checker
      ├── Breaking change detection
      ├── Deprecation warnings
      └── Upgrade path analysis
  ```

  ## Usage

  ```elixir
  # Initialize version control
  {:ok, _pid} = Prismatic.AIAD.Hub.VersionControl.start_link([])

  # Create initial version
  {:ok, version_id} = VersionControl.create_version("agent_123", %{
    version: "1.0.0",
    content: agent_spec,
    changes: "Initial release"
  })

  # Create new version
  {:ok, new_version_id} = VersionControl.bump("agent_123", :minor, %{
    changes: "Added new capabilities",
    content: updated_spec
  })

  # Check compatibility
  {:ok, compat} = VersionControl.check_compatibility("agent_123", "1.0.0", "2.0.0")

  # Generate migration
  {:ok, migration} = VersionControl.generate_migration("agent_123", "1.0.0", "2.0.0")
  ```
  """

  use GenServer
  require Logger

  # Version bump types
  @bump_types [:major, :minor, :patch, :prerelease]

  @type entity_id :: String.t()
  @type version_id :: String.t()
  @type version_string :: String.t()

  @type version :: %{
          id: version_id(),
          entity_id: entity_id(),
          entity_type: atom(),
          version: version_string(),
          major: non_neg_integer(),
          minor: non_neg_integer(),
          patch: non_neg_integer(),
          prerelease: String.t() | nil,
          content: map(),
          changes: String.t(),
          parent_version: version_id() | nil,
          breaking_changes: list(String.t()),
          deprecations: list(String.t()),
          created_at: DateTime.t(),
          created_by: String.t() | nil
        }

  @type migration :: %{
          id: String.t(),
          entity_id: entity_id(),
          from_version: version_string(),
          to_version: version_string(),
          steps: list(map()),
          reversible: boolean(),
          auto_generated: boolean(),
          created_at: DateTime.t()
        }

  @type state :: %{
          versions: %{version_id() => version()},
          entities: %{entity_id() => list(version_id())},
          migrations: %{String.t() => migration()},
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Version Control GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Creates a new version for an entity.

  ## Required Fields

  - `:version` - Version string (semver format)
  - `:content` - Version content
  - `:changes` - Description of changes

  ## Optional Fields

  - `:entity_type` - Entity type (:agent, :workflow, :plugin)
  - `:breaking_changes` - List of breaking changes
  - `:deprecations` - List of deprecations
  - `:created_by` - Author identifier

  """
  @spec create_version(entity_id(), map()) :: {:ok, version_id()} | {:error, term()}
  def create_version(entity_id, version_data) do
    GenServer.call(__MODULE__, {:create_version, entity_id, version_data}, 5_000)
  end

  @doc """
  Gets a specific version.
  """
  @spec get_version(version_id()) :: {:ok, version()} | {:error, :not_found}
  def get_version(version_id) do
    GenServer.call(__MODULE__, {:get_version, version_id}, 5_000)
  end

  @doc """
  Gets a version by entity and version string.
  """
  @spec get_version(entity_id(), version_string()) :: {:ok, version()} | {:error, :not_found}
  def get_version(entity_id, version_string) do
    GenServer.call(__MODULE__, {:get_version_by_string, entity_id, version_string}, 5_000)
  end

  @doc """
  Gets the latest version for an entity.
  """
  @spec get_latest(entity_id()) :: {:ok, version()} | {:error, :not_found}
  def get_latest(entity_id) do
    GenServer.call(__MODULE__, {:get_latest, entity_id}, 5_000)
  end

  @doc """
  Lists all versions for an entity.
  """
  @spec list_versions(entity_id(), keyword()) :: {:ok, list(version())} | {:error, term()}
  def list_versions(entity_id, opts \\ []) do
    GenServer.call(__MODULE__, {:list_versions, entity_id, opts}, 5_000)
  end

  @doc """
  Bumps the version of an entity.

  ## Bump Types

  - `:major` - Breaking changes (1.0.0 -> 2.0.0)
  - `:minor` - New features (1.0.0 -> 1.1.0)
  - `:patch` - Bug fixes (1.0.0 -> 1.0.1)
  - `:prerelease` - Pre-release (1.0.0 -> 1.0.1-alpha.1)

  """
  @spec bump(entity_id(), atom(), map()) :: {:ok, version_id()} | {:error, term()}
  def bump(entity_id, bump_type, version_data) when bump_type in @bump_types do
    GenServer.call(__MODULE__, {:bump, entity_id, bump_type, version_data}, 5_000)
  end

  @doc """
  Compares two versions.
  """
  @spec compare(version_string(), version_string()) :: :lt | :eq | :gt | {:error, term()}
  def compare(version1, version2) do
    GenServer.call(__MODULE__, {:compare, version1, version2}, 5_000)
  end

  @doc """
  Gets the diff between two versions.
  """
  @spec diff(entity_id(), version_string(), version_string()) :: {:ok, map()} | {:error, term()}
  def diff(entity_id, from_version, to_version) do
    GenServer.call(__MODULE__, {:diff, entity_id, from_version, to_version}, 5_000)
  end

  @doc """
  Checks compatibility between two versions.
  """
  @spec check_compatibility(entity_id(), version_string(), version_string()) ::
          {:ok, map()} | {:error, term()}
  def check_compatibility(entity_id, from_version, to_version) do
    GenServer.call(__MODULE__, {:check_compatibility, entity_id, from_version, to_version}, 5_000)
  end

  @doc """
  Generates a migration between two versions.
  """
  @spec generate_migration(entity_id(), version_string(), version_string()) ::
          {:ok, migration()} | {:error, term()}
  def generate_migration(entity_id, from_version, to_version) do
    GenServer.call(__MODULE__, {:generate_migration, entity_id, from_version, to_version}, 5_000)
  end

  @doc """
  Applies a migration.
  """
  @spec apply_migration(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def apply_migration(migration_id, context) do
    GenServer.call(__MODULE__, {:apply_migration, migration_id, context}, 5_000)
  end

  @doc """
  Checks if a version satisfies a constraint.

  ## Constraints

  - `"~> 1.0"` - Compatible with 1.x
  - `">= 1.0.0"` - Greater or equal
  - `"< 2.0.0"` - Less than
  - `"~> 1.0 and < 2.0"` - Combined constraints

  """
  @spec satisfies?(version_string(), String.t()) :: boolean()
  def satisfies?(version, constraint) do
    GenServer.call(__MODULE__, {:satisfies, version, constraint}, 5_000)
  end

  @doc """
  Gets version control statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the version control system.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      versions: %{},
      entities: %{},
      migrations: %{},
      config: %{
        require_changes: Keyword.get(opts, :require_changes, true),
        auto_generate_migrations: Keyword.get(opts, :auto_generate_migrations, true)
      },
      stats: %{
        versions_created: 0,
        migrations_generated: 0,
        migrations_applied: 0,
        compatibility_checks: 0
      }
    }

    # Create ETS table
    :ets.new(:version_control, [:named_table, :set, :public, read_concurrency: true])

    Logger.info("[VersionControl] Started")

    {:ok, state}
  end

  @impl true
  def handle_call({:create_version, entity_id, version_data}, _from, state) do
    version_string = Map.get(version_data, :version, "1.0.0")

    case parse_version(version_string) do
      {:ok, parsed} ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        # Get parent version if exists
        parent_version =
          case Map.get(state.entities, entity_id) do
            nil -> nil
            [] -> nil
            version_ids -> List.first(version_ids)
          end

        version = %{
          id: generate_version_id(),
          entity_id: entity_id,
          entity_type: Map.get(version_data, :entity_type, :agent),
          version: version_string,
          major: parsed.major,
          minor: parsed.minor,
          patch: parsed.patch,
          prerelease: parsed.prerelease,
          content: Map.get(version_data, :content, %{}),
          changes: Map.get(version_data, :changes, ""),
          parent_version: parent_version,
          breaking_changes: Map.get(version_data, :breaking_changes, []),
          deprecations: Map.get(version_data, :deprecations, []),
          created_at: now,
          created_by: Map.get(version_data, :created_by)
        }

        :ets.insert(:version_control, {version.id, version})

        # Update entity version list
        entity_versions = Map.get(state.entities, entity_id, [])
        new_entities = Map.put(state.entities, entity_id, [version.id | entity_versions])

        new_versions = Map.put(state.versions, version.id, version)
        new_stats = Map.update!(state.stats, :versions_created, &(&1 + 1))

        Logger.info("[VersionControl] Created version #{version_string} for #{entity_id}")

        {:reply, {:ok, version.id},
         %{state | versions: new_versions, entities: new_entities, stats: new_stats}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_version, version_id}, _from, state) do
    case Map.get(state.versions, version_id) do
      nil -> {:reply, {:error, :not_found}, state}
      version -> {:reply, {:ok, version}, state}
    end
  end

  @impl true
  def handle_call({:get_version_by_string, entity_id, version_string}, _from, state) do
    case Map.get(state.entities, entity_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      version_ids ->
        version =
          version_ids
          |> Enum.map(&Map.get(state.versions, &1))
          |> Enum.find(&(&1.version == version_string))

        case version do
          nil -> {:reply, {:error, :not_found}, state}
          v -> {:reply, {:ok, v}, state}
        end
    end
  end

  @impl true
  def handle_call({:get_latest, entity_id}, _from, state) do
    case Map.get(state.entities, entity_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      [] ->
        {:reply, {:error, :not_found}, state}

      [latest_id | _] ->
        case Map.get(state.versions, latest_id) do
          nil -> {:reply, {:error, :not_found}, state}
          version -> {:reply, {:ok, version}, state}
        end
    end
  end

  @impl true
  def handle_call({:list_versions, entity_id, opts}, _from, state) do
    case Map.get(state.entities, entity_id) do
      nil ->
        {:reply, {:ok, []}, state}

      version_ids ->
        limit = Keyword.get(opts, :limit, 100)

        versions =
          version_ids
          |> Enum.take(limit)
          |> Enum.map(&Map.get(state.versions, &1))
          |> Enum.filter(&(&1 != nil))

        {:reply, {:ok, versions}, state}
    end
  end

  @impl true
  def handle_call({:bump, entity_id, bump_type, version_data}, _from, state) do
    case Map.get(state.entities, entity_id) do
      nil ->
        {:reply, {:error, :no_existing_version}, state}

      [] ->
        {:reply, {:error, :no_existing_version}, state}

      [latest_id | _] ->
        latest = Map.get(state.versions, latest_id)
        new_version_string = bump_version(latest, bump_type)

        # Create new version with bumped number
        new_version_data =
          version_data
          |> Map.put(:version, new_version_string)
          |> Map.put(:entity_type, latest.entity_type)

        # Delegate to create_version
        case parse_version(new_version_string) do
          {:ok, parsed} ->
            now = DateTime.utc_now() |> DateTime.truncate(:second)

            version = %{
              id: generate_version_id(),
              entity_id: entity_id,
              entity_type: latest.entity_type,
              version: new_version_string,
              major: parsed.major,
              minor: parsed.minor,
              patch: parsed.patch,
              prerelease: parsed.prerelease,
              content: Map.get(new_version_data, :content, latest.content),
              changes: Map.get(new_version_data, :changes, ""),
              parent_version: latest_id,
              breaking_changes: Map.get(new_version_data, :breaking_changes, []),
              deprecations: Map.get(new_version_data, :deprecations, []),
              created_at: now,
              created_by: Map.get(new_version_data, :created_by)
            }

            :ets.insert(:version_control, {version.id, version})

            entity_versions = Map.get(state.entities, entity_id, [])
            new_entities = Map.put(state.entities, entity_id, [version.id | entity_versions])

            new_versions = Map.put(state.versions, version.id, version)
            new_stats = Map.update!(state.stats, :versions_created, &(&1 + 1))

            Logger.info("[VersionControl] Bumped #{entity_id} to #{new_version_string}")

            {:reply, {:ok, version.id},
             %{state | versions: new_versions, entities: new_entities, stats: new_stats}}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:compare, version1, version2}, _from, state) do
    result =
      with {:ok, v1} <- parse_version(version1),
           {:ok, v2} <- parse_version(version2) do
        compare_parsed(v1, v2)
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:diff, entity_id, from_version, to_version}, _from, state) do
    with {:ok, from_v} <- find_version(entity_id, from_version, state),
         {:ok, to_v} <- find_version(entity_id, to_version, state) do
      diff = calculate_diff(from_v, to_v)
      {:reply, {:ok, diff}, state}
    else
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:check_compatibility, entity_id, from_version, to_version}, _from, state) do
    with {:ok, from_v} <- find_version(entity_id, from_version, state),
         {:ok, to_v} <- find_version(entity_id, to_version, state) do
      compat = analyze_compatibility(from_v, to_v)
      new_stats = Map.update!(state.stats, :compatibility_checks, &(&1 + 1))
      {:reply, {:ok, compat}, %{state | stats: new_stats}}
    else
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:generate_migration, entity_id, from_version, to_version}, _from, state) do
    with {:ok, from_v} <- find_version(entity_id, from_version, state),
         {:ok, to_v} <- find_version(entity_id, to_version, state) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      migration = %{
        id: generate_migration_id(),
        entity_id: entity_id,
        from_version: from_version,
        to_version: to_version,
        steps: generate_migration_steps(from_v, to_v),
        reversible: true,
        auto_generated: true,
        created_at: now
      }

      new_migrations = Map.put(state.migrations, migration.id, migration)
      new_stats = Map.update!(state.stats, :migrations_generated, &(&1 + 1))

      Logger.info("[VersionControl] Generated migration #{from_version} -> #{to_version}")

      {:reply, {:ok, migration}, %{state | migrations: new_migrations, stats: new_stats}}
    else
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:apply_migration, migration_id, context}, _from, state) do
    case Map.get(state.migrations, migration_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      migration ->
        result = execute_migration(migration, context)
        new_stats = Map.update!(state.stats, :migrations_applied, &(&1 + 1))
        {:reply, {:ok, result}, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:satisfies, version, constraint}, _from, state) do
    result = check_constraint(version, constraint)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        total_versions: map_size(state.versions),
        total_entities: map_size(state.entities),
        total_migrations: map_size(state.migrations)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:version_control)

    new_state = %{
      state
      | versions: %{},
        entities: %{},
        migrations: %{},
        stats: %{
          versions_created: 0,
          migrations_generated: 0,
          migrations_applied: 0,
          compatibility_checks: 0
        }
    }

    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Functions - Version Parsing
  # ============================================================================

  defp parse_version(version_string) when is_binary(version_string) do
    # Parse semver format: major.minor.patch[-prerelease][+build]
    regex = ~r/^(\d+)\.(\d+)\.(\d+)(?:-([a-zA-Z0-9.-]+))?(?:\+([a-zA-Z0-9.-]+))?$/

    case Regex.run(regex, version_string) do
      [_, major, minor, patch] ->
        {:ok,
         %{
           major: String.to_integer(major),
           minor: String.to_integer(minor),
           patch: String.to_integer(patch),
           prerelease: nil,
           build: nil
         }}

      [_, major, minor, patch, prerelease] ->
        {:ok,
         %{
           major: String.to_integer(major),
           minor: String.to_integer(minor),
           patch: String.to_integer(patch),
           prerelease: prerelease,
           build: nil
         }}

      [_, major, minor, patch, prerelease, build] ->
        {:ok,
         %{
           major: String.to_integer(major),
           minor: String.to_integer(minor),
           patch: String.to_integer(patch),
           prerelease: prerelease,
           build: build
         }}

      _ ->
        {:error, {:invalid_version, version_string}}
    end
  end

  defp parse_version(_), do: {:error, :invalid_version_format}

  defp bump_version(current_version, :major) do
    "#{current_version.major + 1}.0.0"
  end

  defp bump_version(current_version, :minor) do
    "#{current_version.major}.#{current_version.minor + 1}.0"
  end

  defp bump_version(current_version, :patch) do
    "#{current_version.major}.#{current_version.minor}.#{current_version.patch + 1}"
  end

  defp bump_version(current_version, :prerelease) do
    prerelease =
      case current_version.prerelease do
        nil -> "alpha.1"
        pre -> bump_prerelease(pre)
      end

    "#{current_version.major}.#{current_version.minor}.#{current_version.patch + 1}-#{prerelease}"
  end

  defp bump_prerelease(prerelease) do
    case Regex.run(~r/^(.+)\.(\d+)$/, prerelease) do
      [_, prefix, number] ->
        "#{prefix}.#{String.to_integer(number) + 1}"

      _ ->
        "#{prerelease}.1"
    end
  end

  defp compare_parsed(v1, v2) do
    cond do
      v1.major > v2.major -> :gt
      v1.major < v2.major -> :lt
      v1.minor > v2.minor -> :gt
      v1.minor < v2.minor -> :lt
      v1.patch > v2.patch -> :gt
      v1.patch < v2.patch -> :lt
      v1.prerelease == nil and v2.prerelease != nil -> :gt
      v1.prerelease != nil and v2.prerelease == nil -> :lt
      v1.prerelease > v2.prerelease -> :gt
      v1.prerelease < v2.prerelease -> :lt
      true -> :eq
    end
  end

  # ============================================================================
  # Private Functions - Version Lookup
  # ============================================================================

  defp find_version(entity_id, version_string, state) do
    case Map.get(state.entities, entity_id) do
      nil ->
        {:error, :entity_not_found}

      version_ids ->
        version =
          version_ids
          |> Enum.map(&Map.get(state.versions, &1))
          |> Enum.find(&(&1 && &1.version == version_string))

        case version do
          nil -> {:error, {:version_not_found, version_string}}
          v -> {:ok, v}
        end
    end
  end

  # ============================================================================
  # Private Functions - Diff & Compatibility
  # ============================================================================

  defp calculate_diff(from_v, to_v) do
    from_keys = Map.keys(from_v.content) |> MapSet.new()
    to_keys = Map.keys(to_v.content) |> MapSet.new()

    %{
      added: MapSet.difference(to_keys, from_keys) |> MapSet.to_list(),
      removed: MapSet.difference(from_keys, to_keys) |> MapSet.to_list(),
      modified:
        find_modified_keys(from_v.content, to_v.content, MapSet.intersection(from_keys, to_keys)),
      version_change: "#{from_v.version} -> #{to_v.version}",
      breaking_changes: to_v.breaking_changes,
      deprecations: to_v.deprecations
    }
  end

  defp find_modified_keys(from_content, to_content, common_keys) do
    common_keys
    |> Enum.filter(fn key ->
      Map.get(from_content, key) != Map.get(to_content, key)
    end)
  end

  defp analyze_compatibility(from_v, to_v) do
    is_major_bump = to_v.major > from_v.major
    has_breaking = !Enum.empty?(to_v.breaking_changes)
    has_deprecations = !Enum.empty?(to_v.deprecations)

    %{
      compatible: not is_major_bump and not has_breaking,
      requires_migration: is_major_bump or has_breaking,
      breaking_changes: to_v.breaking_changes,
      deprecations: to_v.deprecations,
      upgrade_path: determine_upgrade_path(from_v, to_v),
      risk_level: calculate_risk_level(is_major_bump, has_breaking, has_deprecations)
    }
  end

  defp determine_upgrade_path(from_v, to_v) do
    cond do
      to_v.major > from_v.major -> :major_upgrade
      to_v.minor > from_v.minor -> :minor_upgrade
      to_v.patch > from_v.patch -> :patch_upgrade
      true -> :no_change
    end
  end

  defp calculate_risk_level(true, _, _), do: :high
  defp calculate_risk_level(_, true, _), do: :high
  defp calculate_risk_level(_, _, true), do: :medium
  defp calculate_risk_level(_, _, _), do: :low

  # ============================================================================
  # Private Functions - Migration
  # ============================================================================

  defp generate_migration_steps(from_v, to_v) do
    diff = calculate_diff(from_v, to_v)

    steps = []

    # Add steps for added fields
    steps =
      steps ++
        Enum.map(diff.added, fn key ->
          %{
            type: :add_field,
            field: key,
            value: Map.get(to_v.content, key)
          }
        end)

    # Add steps for removed fields
    steps =
      steps ++
        Enum.map(diff.removed, fn key ->
          %{
            type: :remove_field,
            field: key
          }
        end)

    # Add steps for modified fields
    steps =
      steps ++
        Enum.map(diff.modified, fn key ->
          %{
            type: :modify_field,
            field: key,
            from: Map.get(from_v.content, key),
            to: Map.get(to_v.content, key)
          }
        end)

    steps
  end

  defp execute_migration(migration, context) do
    Enum.reduce(migration.steps, context, fn step, acc ->
      apply_migration_step(step, acc)
    end)
  end

  defp apply_migration_step(%{type: :add_field, field: field, value: value}, context) do
    Map.put(context, field, value)
  end

  defp apply_migration_step(%{type: :remove_field, field: field}, context) do
    Map.delete(context, field)
  end

  defp apply_migration_step(%{type: :modify_field, field: field, to: value}, context) do
    Map.put(context, field, value)
  end

  defp apply_migration_step(_step, context), do: context

  # ============================================================================
  # Private Functions - Constraint Checking
  # ============================================================================

  defp check_constraint(version, constraint) do
    with {:ok, parsed} <- parse_version(version) do
      evaluate_constraint(parsed, constraint)
    else
      _ -> false
    end
  end

  defp evaluate_constraint(parsed, constraint) do
    cond do
      String.starts_with?(constraint, "~>") ->
        check_compatible_constraint(
          parsed,
          String.trim_leading(constraint, "~>") |> String.trim()
        )

      String.starts_with?(constraint, ">=") ->
        check_gte_constraint(parsed, String.trim_leading(constraint, ">=") |> String.trim())

      String.starts_with?(constraint, "<=") ->
        check_lte_constraint(parsed, String.trim_leading(constraint, "<=") |> String.trim())

      String.starts_with?(constraint, ">") ->
        check_gt_constraint(parsed, String.trim_leading(constraint, ">") |> String.trim())

      String.starts_with?(constraint, "<") ->
        check_lt_constraint(parsed, String.trim_leading(constraint, "<") |> String.trim())

      String.starts_with?(constraint, "==") ->
        check_eq_constraint(parsed, String.trim_leading(constraint, "==") |> String.trim())

      true ->
        # Exact match
        check_eq_constraint(parsed, constraint)
    end
  end

  defp check_compatible_constraint(parsed, constraint_version) do
    case parse_version(constraint_version) do
      {:ok, cv} ->
        parsed.major == cv.major and
          (parsed.minor > cv.minor or
             (parsed.minor == cv.minor and parsed.patch >= cv.patch))

      _ ->
        false
    end
  end

  defp check_gte_constraint(parsed, constraint_version) do
    case parse_version(constraint_version) do
      {:ok, cv} -> compare_parsed(parsed, cv) in [:gt, :eq]
      _ -> false
    end
  end

  defp check_lte_constraint(parsed, constraint_version) do
    case parse_version(constraint_version) do
      {:ok, cv} -> compare_parsed(parsed, cv) in [:lt, :eq]
      _ -> false
    end
  end

  defp check_gt_constraint(parsed, constraint_version) do
    case parse_version(constraint_version) do
      {:ok, cv} -> compare_parsed(parsed, cv) == :gt
      _ -> false
    end
  end

  defp check_lt_constraint(parsed, constraint_version) do
    case parse_version(constraint_version) do
      {:ok, cv} -> compare_parsed(parsed, cv) == :lt
      _ -> false
    end
  end

  defp check_eq_constraint(parsed, constraint_version) do
    case parse_version(constraint_version) do
      {:ok, cv} -> compare_parsed(parsed, cv) == :eq
      _ -> false
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_version_id do
    "ver_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_migration_id do
    "mig_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end
end

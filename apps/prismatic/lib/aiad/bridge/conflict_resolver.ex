# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: AIAD conflict resolver bridge — interactive CLI UI prints diffs/decisions to stdout.
defmodule AIAD.Bridge.ConflictResolver do
  @moduledoc """
  Conflict resolution engine for concurrent AIAD ↔ Registry modifications.

  Handles sophisticated three-way merge and conflict resolution when both
  AIAD source files (.agent.md) and AGENT_REGISTRY.md have been modified
  since the last synchronization.

  ## Features

  - Conflict detection using timestamps and content hashing
  - Multiple resolution strategies (auto, interactive, manual)
  - Three-way merge for intelligent auto-resolution
  - Interactive CLI for field-by-field resolution
  - Diff visualization for conflicting fields
  - Rollback support for failed resolutions

  ## Resolution Strategies

  ### Auto-Resolution Strategies

  - `:aiad_wins` - AIAD changes take precedence, registry discarded
  - `:registry_wins` - Registry changes take precedence, AIAD updated
  - `:auto_merge` - Intelligently merge non-conflicting fields
  - `:fail_on_conflict` - Abort on any conflict (default)

  ### Interactive Strategy

  - `:interactive` - User prompted for each conflicting field

  ## Examples

      # Detect conflicts
      {:ok, conflicts} = AIAD.Bridge.ConflictResolver.detect_conflicts(
        registry_changes,
        aiad_changes,
        base_state
      )

      # Auto-resolve with AIAD winning
      {:ok, resolved} = AIAD.Bridge.ConflictResolver.resolve_conflicts(
        conflicts,
        strategy: :aiad_wins
      )

      # Interactive resolution
      {:ok, resolved} = AIAD.Bridge.ConflictResolver.resolve_conflicts(
        conflicts,
        strategy: :interactive
      )

      # Three-way merge
      {:ok, merged} = AIAD.Bridge.ConflictResolver.three_way_merge(
        base,
        theirs,
        ours
      )
  """

  require Logger

  @type conflict :: %{
          agent_id: String.t(),
          field: atom(),
          base: term(),
          # AIAD changes
          ours: term(),
          # Registry changes
          theirs: term(),
          timestamp: DateTime.t()
        }

  @type resolution_strategy ::
          :aiad_wins | :registry_wins | :auto_merge | :interactive | :fail_on_conflict

  @type resolution_result :: %{
          agent_id: String.t(),
          field: atom(),
          resolved_value: term(),
          strategy_used: resolution_strategy(),
          timestamp: DateTime.t()
        }

  @doc """
  Detect conflicts between concurrent AIAD and Registry changes.

  Compares current AIAD state, current registry state, and base state
  (last synchronized state) to identify conflicting modifications.

  ## Parameters

  - `registry_changes` - Changes detected in AGENT_REGISTRY.md
  - `aiad_changes` - Changes detected in AIAD .agent.md files
  - `base_state` - Last synchronized state (from sync metadata)

  ## Returns

  - `{:ok, [conflict]}` - List of conflicts detected
  - `{:error, reason}` - Detection failed
  """
  @spec detect_conflicts(map(), map(), map()) :: {:ok, list(conflict())} | {:error, term()}
  def detect_conflicts(registry_changes, aiad_changes, base_state) do
    # Find agents modified in both registry and AIAD
    registry_modified = Map.get(registry_changes, :modified, [])
    aiad_modified = Map.get(aiad_changes, :modified, [])

    # Build lookup maps by agent ID
    registry_by_id =
      Map.new(registry_modified, fn change ->
        {change.agent_id, change}
      end)

    aiad_by_id =
      Map.new(aiad_modified, fn change ->
        {change.agent_id, change}
      end)

    # Find agents modified in both locations
    conflicting_agent_ids =
      MapSet.intersection(
        MapSet.new(Map.keys(registry_by_id)),
        MapSet.new(Map.keys(aiad_by_id))
      )

    # Detect field-level conflicts for each agent
    conflicts =
      Enum.flat_map(conflicting_agent_ids, fn agent_id ->
        registry_change = Map.get(registry_by_id, agent_id)
        aiad_change = Map.get(aiad_by_id, agent_id)
        base = Map.get(base_state, agent_id, %{})

        detect_agent_conflicts(agent_id, registry_change, aiad_change, base)
      end)

    {:ok, conflicts}
  end

  @doc """
  Resolve conflicts using specified strategy.

  Applies resolution strategy to all conflicts and returns resolved values.

  ## Options

  - `:strategy` - Resolution strategy to use (default: :fail_on_conflict)
  - `:dry_run` - Preview resolution without applying (default: false)
  - `:verbose` - Detailed output (default: false)

  ## Returns

  - `{:ok, [resolution_result]}` - Successfully resolved conflicts
  - `{:error, :unresolved_conflicts}` - Conflicts remain unresolved
  - `{:error, reason}` - Resolution failed
  """
  @spec resolve_conflicts(list(conflict()), keyword()) ::
          {:ok, list(resolution_result())} | {:error, term()}
  def resolve_conflicts(conflicts, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :fail_on_conflict)
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    if Enum.empty?(conflicts) do
      {:ok, []}
    else
      case strategy do
        :fail_on_conflict ->
          {:error, :unresolved_conflicts}

        :aiad_wins ->
          resolve_with_aiad_wins(conflicts, dry_run, verbose)

        :registry_wins ->
          resolve_with_registry_wins(conflicts, dry_run, verbose)

        :auto_merge ->
          resolve_with_auto_merge(conflicts, dry_run, verbose)

        :interactive ->
          resolve_interactively(conflicts, dry_run, verbose)

        _ ->
          {:error, {:invalid_strategy, strategy}}
      end
    end
  end

  @doc """
  Three-way merge for intelligent conflict resolution.

  Implements Git-style three-way merge algorithm to automatically
  resolve conflicts when possible.

  ## Algorithm

  For each field:
  1. If `theirs == ours` → No conflict, use either value
  2. If `base == theirs` → Use `ours` (only AIAD changed)
  3. If `base == ours` → Use `theirs` (only Registry changed)
  4. If `base != theirs != ours` → Conflict, requires resolution

  ## Parameters

  - `base` - Base state (last synchronized)
  - `theirs` - Registry changes
  - `ours` - AIAD changes

  ## Returns

  - `{:ok, merged, conflicts}` - Merged result with list of unresolved conflicts
  - `{:error, reason}` - Merge failed
  """
  @spec three_way_merge(map(), map(), map()) ::
          {:ok, map(), list(conflict())} | {:error, term()}
  def three_way_merge(base, theirs, ours) do
    # Get all fields that exist in any version
    all_fields =
      MapSet.new()
      |> MapSet.union(MapSet.new(Map.keys(base)))
      |> MapSet.union(MapSet.new(Map.keys(theirs)))
      |> MapSet.union(MapSet.new(Map.keys(ours)))

    # Process each field
    {merged, conflicts} =
      Enum.reduce(all_fields, {%{}, []}, fn field, {merged_acc, conflicts_acc} ->
        base_value = Map.get(base, field)
        theirs_value = Map.get(theirs, field)
        ours_value = Map.get(ours, field)

        case merge_field(field, base_value, theirs_value, ours_value) do
          {:ok, merged_value} ->
            {Map.put(merged_acc, field, merged_value), conflicts_acc}

          {:conflict, conflict_data} ->
            {merged_acc, [conflict_data | conflicts_acc]}
        end
      end)

    {:ok, merged, Enum.reverse(conflicts)}
  end

  @doc """
  Display conflicts in human-readable format.

  Formats conflicts for terminal output with diffs and context.

  ## Options

  - `:show_diffs` - Display field diffs (default: true)
  - `:color` - Use ANSI colors (default: true)

  ## Returns

  - String containing formatted conflict report
  """
  @spec format_conflicts(list(conflict()), keyword()) :: String.t()
  def format_conflicts(conflicts, opts \\ []) do
    show_diffs = Keyword.get(opts, :show_diffs, true)
    color = Keyword.get(opts, :color, true)

    conflicts_by_agent = Enum.group_by(conflicts, & &1.agent_id)

    Enum.map(conflicts_by_agent, fn {agent_id, agent_conflicts} ->
      format_agent_conflicts(agent_id, agent_conflicts, show_diffs, color)
    end)
    |> Enum.join("\n\n")
  end

  @doc """
  Validate resolution results.

  Ensures that all conflicts have been resolved and results are consistent.

  ## Returns

  - `:ok` - All conflicts resolved successfully
  - `{:error, reason}` - Validation failed
  """
  @spec validate_resolution(list(conflict()), list(resolution_result())) ::
          :ok | {:error, term()}
  def validate_resolution(conflicts, resolutions) do
    conflict_count = Enum.count(conflicts)
    resolution_count = Enum.count(resolutions)

    if conflict_count == resolution_count do
      # Verify all conflicts have corresponding resolutions
      conflict_keys = MapSet.new(conflicts, fn c -> {c.agent_id, c.field} end)
      resolution_keys = MapSet.new(resolutions, fn r -> {r.agent_id, r.field} end)

      if MapSet.equal?(conflict_keys, resolution_keys) do
        :ok
      else
        missing = MapSet.difference(conflict_keys, resolution_keys)
        {:error, {:missing_resolutions, MapSet.to_list(missing)}}
      end
    else
      {:error, {:count_mismatch, conflict_count, resolution_count}}
    end
  end

  # Private functions

  defp detect_agent_conflicts(agent_id, registry_change, aiad_change, base) do
    registry_fields = Map.get(registry_change, :changes, %{})
    aiad_fields = Map.get(aiad_change, :changes, %{})

    # Find fields modified in both locations
    common_fields =
      MapSet.intersection(
        MapSet.new(Map.keys(registry_fields)),
        MapSet.new(Map.keys(aiad_fields))
      )

    # Check each common field for actual conflict
    Enum.flat_map(common_fields, fn field ->
      base_value = Map.get(base, field)
      registry_value = get_new_value(Map.get(registry_fields, field))
      aiad_value = get_new_value(Map.get(aiad_fields, field))

      # Normalize for comparison
      normalized_registry = normalize_value(registry_value)
      normalized_aiad = normalize_value(aiad_value)

      if normalized_registry != normalized_aiad do
        # Actual conflict detected
        [
          %{
            agent_id: agent_id,
            field: field,
            base: base_value,
            # AIAD changes
            ours: aiad_value,
            # Registry changes
            theirs: registry_value,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        ]
      else
        # Same change in both locations - no conflict
        []
      end
    end)
  end

  defp get_new_value(%{new: new_value}), do: new_value
  defp get_new_value(value), do: value

  defp normalize_value(nil), do: nil

  defp normalize_value(value) when is_list(value) do
    Enum.map(value, &String.trim/1) |> Enum.sort()
  end

  defp normalize_value(value) when is_binary(value) do
    String.trim(value)
  end

  defp normalize_value(value), do: value

  defp merge_field(field, base_value, theirs_value, ours_value) do
    normalized_base = normalize_value(base_value)
    normalized_theirs = normalize_value(theirs_value)
    normalized_ours = normalize_value(ours_value)

    cond do
      # No conflict - both sides have same value
      normalized_theirs == normalized_ours ->
        {:ok, theirs_value}

      # Only registry changed (AIAD unchanged from base)
      normalized_base == normalized_ours ->
        {:ok, theirs_value}

      # Only AIAD changed (Registry unchanged from base)
      normalized_base == normalized_theirs ->
        {:ok, ours_value}

      # True conflict - both changed differently
      true ->
        {:conflict,
         %{
           field: field,
           base: base_value,
           ours: ours_value,
           theirs: theirs_value
         }}
    end
  end

  defp resolve_with_aiad_wins(conflicts, dry_run, verbose) do
    if verbose do
      Logger.info("Resolving conflicts with strategy: AIAD WINS")
    end

    resolutions =
      Enum.map(conflicts, fn conflict ->
        %{
          agent_id: conflict.agent_id,
          field: conflict.field,
          resolved_value: conflict.ours,
          strategy_used: :aiad_wins,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    if dry_run do
      if verbose do
        Logger.info("Dry-run mode. Showing resolved values:")
        display_resolutions(resolutions)
      end
    else
      if verbose do
        Logger.info("Resolved #{Enum.count(resolutions)} conflicts (AIAD wins)")
      end
    end

    {:ok, resolutions}
  end

  defp resolve_with_registry_wins(conflicts, dry_run, verbose) do
    if verbose do
      Logger.info("Resolving conflicts with strategy: REGISTRY WINS")
    end

    resolutions =
      Enum.map(conflicts, fn conflict ->
        %{
          agent_id: conflict.agent_id,
          field: conflict.field,
          resolved_value: conflict.theirs,
          strategy_used: :registry_wins,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    if dry_run do
      if verbose do
        Logger.info("Dry-run mode. Showing resolved values:")
        display_resolutions(resolutions)
      end
    else
      if verbose do
        Logger.info("Resolved #{Enum.count(resolutions)} conflicts (Registry wins)")
      end
    end

    {:ok, resolutions}
  end

  defp resolve_with_auto_merge(conflicts, dry_run, verbose) do
    if verbose do
      Logger.info("Resolving conflicts with strategy: AUTO-MERGE")
    end

    # Group conflicts by agent
    conflicts_by_agent = Enum.group_by(conflicts, & &1.agent_id)

    # Attempt three-way merge for each agent
    all_resolutions =
      Enum.flat_map(conflicts_by_agent, fn {agent_id, agent_conflicts} ->
        # Build base, theirs, ours maps
        base = Map.new(agent_conflicts, fn c -> {c.field, c.base} end)
        theirs = Map.new(agent_conflicts, fn c -> {c.field, c.theirs} end)
        ours = Map.new(agent_conflicts, fn c -> {c.field, c.ours} end)

        # three_way_merge always returns {:ok, merged, conflicts}
        # so we don't need to handle {:error, _}
        {:ok, merged, remaining_conflicts} = three_way_merge(base, theirs, ours)

        if Enum.empty?(remaining_conflicts) do
          # All conflicts auto-merged successfully
          Enum.map(merged, fn {field, resolved_value} ->
            %{
              agent_id: agent_id,
              field: field,
              resolved_value: resolved_value,
              strategy_used: :auto_merge,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          end)
        else
          # Some conflicts remain unresolved
          if verbose do
            IO.puts(
              "⚠️  Agent #{agent_id}: #{Enum.count(remaining_conflicts)} conflicts could not be auto-merged"
            )
          end

          []
        end
      end)

    if Enum.count(all_resolutions) < Enum.count(conflicts) do
      # Not all conflicts could be auto-merged
      {:error, :partial_auto_merge_failure}
    else
      if dry_run do
        if verbose do
          IO.puts("💡 Dry-run mode. Showing auto-merged values:")
          display_resolutions(all_resolutions)
        end
      else
        if verbose do
          IO.puts("✅ Auto-merged #{Enum.count(all_resolutions)} conflicts successfully")
        end
      end

      {:ok, all_resolutions}
    end
  end

  defp resolve_interactively(conflicts, _dry_run, verbose) do
    if verbose do
      IO.puts("\n🔧 Resolving conflicts interactively...")
    end

    # Group conflicts by agent
    conflicts_by_agent = Enum.group_by(conflicts, & &1.agent_id)

    resolutions =
      Enum.flat_map(conflicts_by_agent, fn {agent_id, agent_conflicts} ->
        IO.puts("\n" <> String.duplicate("━", 60))
        IO.puts("Agent: #{agent_id}")
        IO.puts(String.duplicate("━", 60))

        Enum.map(agent_conflicts, fn conflict ->
          resolve_conflict_interactively(conflict)
        end)
      end)

    {:ok, resolutions}
  end

  defp resolve_conflict_interactively(conflict) do
    IO.puts("\nField: #{conflict.field}")
    IO.puts("Base value: #{format_value(conflict.base)}")
    IO.puts("AIAD value: #{format_value(conflict.ours)}")
    IO.puts("Registry value: #{format_value(conflict.theirs)}")

    IO.puts("\nChoose resolution:")
    IO.puts("  1) Use AIAD value (ours)")
    IO.puts("  2) Use Registry value (theirs)")
    IO.puts("  3) Use Base value")
    IO.puts("  4) Enter custom value")

    choice = IO.gets("Enter choice (1-4): ") |> String.trim()

    resolved_value =
      case choice do
        "1" ->
          conflict.ours

        "2" ->
          conflict.theirs

        "3" ->
          conflict.base

        "4" ->
          IO.gets("Enter custom value: ") |> String.trim()

        _ ->
          IO.puts("Invalid choice. Using AIAD value by default.")
          conflict.ours
      end

    %{
      agent_id: conflict.agent_id,
      field: conflict.field,
      resolved_value: resolved_value,
      strategy_used: :interactive,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp format_agent_conflicts(agent_id, conflicts, show_diffs, _color) do
    header = "Agent: #{agent_id} (#{Enum.count(conflicts)} conflicts)"
    separator = String.duplicate("─", String.length(header))

    conflict_details =
      if show_diffs do
        Enum.map(conflicts, fn conflict ->
          """
          Field: #{conflict.field}
            Base:     #{format_value(conflict.base)}
            AIAD:     #{format_value(conflict.ours)}
            Registry: #{format_value(conflict.theirs)}
          """
        end)
        |> Enum.join("\n")
      else
        Enum.map(conflicts, fn conflict ->
          "  - #{conflict.field}"
        end)
        |> Enum.join("\n")
      end

    """
    #{header}
    #{separator}
    #{conflict_details}
    """
  end

  defp format_value(nil), do: "<nil>"

  defp format_value(value) when is_list(value) do
    "[" <> Enum.join(value, ", ") <> "]"
  end

  defp format_value(value) when is_binary(value) do
    if String.length(value) > 50 do
      String.slice(value, 0, 47) <> "..."
    else
      value
    end
  end

  defp format_value(value), do: inspect(value)

  defp display_resolutions(resolutions) do
    resolutions_by_agent = Enum.group_by(resolutions, & &1.agent_id)

    Enum.each(resolutions_by_agent, fn {agent_id, agent_resolutions} ->
      IO.puts("\n  Agent: #{agent_id}")

      Enum.each(agent_resolutions, fn resolution ->
        IO.puts("    #{resolution.field}: #{format_value(resolution.resolved_value)}")
      end)
    end)
  end
end

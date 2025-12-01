defmodule PrismaticClaude.Diff.Strategies do
  @moduledoc """
  Batch DIFF merge strategies for society orchestration with conflict resolution.

  Handles bulk DIFF operations across multiple agents with different merge policies:
  - Map merging (prefer_proposed, prefer_existing, manual_resolve)
  - List merging (union_unique_by_key_path, append, prepend, manual_resolve)
  - Conflict detection and routing to resolver UI
  - Preview mode for safety validation
  - Rollback capability with snapshots

  Integration with societies orchestration allows preview/apply/resolve
  workflow directly from the orchestration UI.
  """

  alias PrismaticClaude.Storage
  alias PrismaticClaude.Societies.Audit

  require Logger

  @diff_storage_base "evolution/diffs"

  @type merge_strategy ::
          :prefer_proposed
          | :prefer_existing
          | :union_unique_by_key_path
          | :manual_resolve
          | :append
          | :prepend
  @type diff_entry :: %{
    agent_id: String.t(),
    file_path: String.t(),
    current_content: String.t(),
    proposed_content: String.t(),
    merge_strategy: merge_strategy(),
    conflict_detected: boolean()
  }

  @type batch_diff :: %{
    id: String.t(),
    society_id: String.t(),
    session_id: String.t(),
    created_at: DateTime.t(),
    entries: [diff_entry()],
    status: :pending | :previewing | :applying | :completed | :failed | :conflict_resolution,
    preview_results: map() | nil,
    applied_results: map() | nil,
    conflicts: [map()],
    rollback_data: map() | nil
  }

  @doc """
  Create a new batch DIFF for society orchestration.

  ## Examples

      iex> Strategies.create_batch_diff("lamas", "session_123", [
      ...>   %{
      ...>     agent_id: "agent_001",
      ...>     file_path: "config.yaml",
      ...>     current_content: "old: value",
      ...>     proposed_content: "new: value",
      ...>     merge_strategy: :prefer_proposed
      ...>   }
      ...> ])
      {:ok, "diff_batch_abc123"}
  """
  @spec create_batch_diff(String.t(), String.t(), [map()]) :: {:ok, String.t()} | {:error, term()}
  def create_batch_diff(society_id, session_id, diff_entries) do
    batch_id = generate_batch_id(society_id)

    processed_entries = Enum.map(diff_entries, &process_diff_entry/1)

    batch = %{
      id: batch_id,
      society_id: society_id,
      session_id: session_id,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      entries: processed_entries,
      status: :pending,
      preview_results: nil,
      applied_results: nil,
      conflicts: [],
      rollback_data: nil
    }

    case persist_batch_diff(batch) do
      :ok ->
        # Record audit event
        Audit.record_event(session_id, "society.diff.batch_created", %{
          batch_id: batch_id,
          entries_count: length(processed_entries),
          society: society_id
        })

        {:ok, batch_id}

      error ->
        error
    end
  end

  @doc """
  Preview a batch DIFF without applying changes.

  Generates preview showing:
  - Resolved merge results for each entry
  - Detected conflicts requiring manual resolution
  - Impact analysis (files changed, lines added/removed)
  - Safety warnings for critical files

  ## Examples

      iex> Strategies.preview_batch_diff("diff_batch_abc123")
      {:ok, %{
        batch_id: "diff_batch_abc123",
        total_entries: 5,
        resolvable_entries: 3,
        conflicts: 2,
        preview_results: %{...},
        impact_analysis: %{...}
      }}
  """
  @spec preview_batch_diff(String.t()) :: {:ok, map()} | {:error, term()}
  def preview_batch_diff(batch_id) do
    with {:ok, batch} <- load_batch_diff(batch_id) do
      # Process each entry and detect conflicts
      {resolved_entries, conflicts} = Enum.reduce(batch.entries, {[], []}, fn entry, {resolved, conflicts_acc} ->
        case resolve_diff_entry(entry, :preview) do
          {:ok, resolved_entry} ->
            {[resolved_entry | resolved], conflicts_acc}

          {:conflict, conflict_data} ->
            {resolved, [conflict_data | conflicts_acc]}

          {:error, reason} ->
            error_conflict = %{
              agent_id: entry.agent_id,
              file_path: entry.file_path,
              type: :resolution_error,
              reason: reason
            }
            {resolved, [error_conflict | conflicts_acc]}
        end
      end)

      # Calculate impact analysis
      impact_analysis = calculate_impact_analysis(resolved_entries)

      preview_results = %{
        batch_id: batch_id,
        total_entries: length(batch.entries),
        resolvable_entries: length(resolved_entries),
        conflicts_count: length(conflicts),
        resolved_entries: resolved_entries,
        conflicts: conflicts,
        impact_analysis: impact_analysis,
        safety_warnings: generate_safety_warnings(resolved_entries)
      }

      # Update batch with preview results
      updated_batch = %{batch |
        status: :previewing,
        preview_results: preview_results,
        conflicts: conflicts
      }

      persist_batch_diff(updated_batch)

      # Record audit event
      Audit.record_event(batch.session_id, "society.diff.batch_previewed", %{
        batch_id: batch_id,
        resolvable: length(resolved_entries),
        conflicts: length(conflicts)
      })

      {:ok, preview_results}
    end
  end

  @doc """
  Apply a batch DIFF with optional conflict resolution.

  ## Options

  - `:skip_conflicts` - Skip entries with conflicts (default: false)
  - `:create_snapshot` - Create rollback snapshot (default: true)
  - `:conflict_resolutions` - Map of conflict resolutions for manual conflicts

  ## Examples

      iex> Strategies.apply_batch_diff("diff_batch_abc123")
      {:ok, %{
        applied_entries: 3,
        skipped_conflicts: 2,
        rollback_id: "rollback_xyz789"
      }}

      iex> Strategies.apply_batch_diff("diff_batch_abc123",
      ...>   conflict_resolutions: %{
      ...>     "conflict_001" => %{resolution: :use_proposed},
      ...>     "conflict_002" => %{resolution: :use_existing}
      ...>   })
      {:ok, %{applied_entries: 5, skipped_conflicts: 0}}
  """
  @spec apply_batch_diff(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_batch_diff(batch_id, opts \\ []) do
    skip_conflicts = Keyword.get(opts, :skip_conflicts, false)
    create_snapshot = Keyword.get(opts, :create_snapshot, true)
    conflict_resolutions = Keyword.get(opts, :conflict_resolutions, %{})

    with {:ok, batch} <- load_batch_diff(batch_id) do
      # Create rollback snapshot if requested
      rollback_data =
        if create_snapshot do
          {:ok, rollback_id} = create_rollback_snapshot(batch)
          %{rollback_id: rollback_id}
        else
          nil
        end

      # Apply entries, handling conflicts based on options
      {applied_entries, skipped_entries, failed_entries} =
        apply_diff_entries(batch.entries, skip_conflicts, conflict_resolutions)

      # Update batch status
      final_status =
        cond do
          length(failed_entries) > 0 -> :failed
          length(skipped_entries) > 0 -> :completed_with_skips
          true -> :completed
        end

      applied_results = %{
        applied_entries: length(applied_entries),
        skipped_conflicts: length(skipped_entries),
        failed_entries: length(failed_entries),
        rollback_data: rollback_data
      }

      updated_batch = %{batch |
        status: final_status,
        applied_results: applied_results,
        rollback_data: rollback_data
      }

      persist_batch_diff(updated_batch)

      # Record audit events
      Audit.record_event(batch.session_id, "society.diff.batch_applied", %{
        batch_id: batch_id,
        applied: length(applied_entries),
        skipped: length(skipped_entries),
        failed: length(failed_entries)
      })

      # Emit telemetry
      :telemetry.execute([:society, :diff, :applied], %{
        count: length(applied_entries)
      }, %{
        society: batch.society_id,
        agent: "batch",
        paths: Enum.map(applied_entries, & &1.file_path)
      })

      {:ok, applied_results}
    end
  end

  @doc """
  Get conflict details for manual resolution.

  Returns detailed conflict information including:
  - Current and proposed content with diff visualization
  - Conflict type and recommended resolution strategies
  - Context information (file type, importance, dependencies)
  - Resolution options and their implications

  ## Examples

      iex> Strategies.get_conflict_details("diff_batch_abc123", "conflict_001")
      {:ok, %{
        conflict_id: "conflict_001",
        agent_id: "agent_001",
        file_path: "config.yaml",
        conflict_type: :content_merge,
        current_content: "...",
        proposed_content: "...",
        diff_visualization: "...",
        resolution_options: [...],
        recommendations: [...]
      }}
  """
  @spec get_conflict_details(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_conflict_details(batch_id, conflict_id) do
    with {:ok, batch} <- load_batch_diff(batch_id),
         {:ok, conflict} <- find_conflict(batch.conflicts, conflict_id) do

      # Generate detailed conflict analysis
      conflict_details = %{
        conflict_id: conflict_id,
        agent_id: conflict.agent_id,
        file_path: conflict.file_path,
        conflict_type: conflict.type,
        current_content: conflict.current_content,
        proposed_content: conflict.proposed_content,
        diff_visualization: generate_diff_visualization(conflict),
        resolution_options: generate_resolution_options(conflict),
        recommendations: generate_resolution_recommendations(conflict),
        context: analyze_file_context(conflict.file_path)
      }

      {:ok, conflict_details}
    end
  end

  @doc """
  Create a rollback snapshot and restore from it.

  ## Examples

      iex> Strategies.rollback_batch_diff("diff_batch_abc123")
      {:ok, %{
        restored_files: 3,
        rollback_completed_at: ~U[2023-10-31 12:00:00Z]
      }}
  """
  @spec rollback_batch_diff(String.t()) :: {:ok, map()} | {:error, term()}
  def rollback_batch_diff(batch_id) do
    with {:ok, batch} <- load_batch_diff(batch_id),
         {:ok, rollback_data} <- validate_rollback_data(batch.rollback_data) do

      # Restore files from rollback snapshot
      restore_results = restore_from_snapshot(rollback_data)

      # Record audit event
      Audit.record_event(batch.session_id, "society.diff.batch_rolled_back", %{
        batch_id: batch_id,
        restored_files: restore_results.restored_count
      })

      {:ok, restore_results}
    end
  end

  @doc """
  List pending DIFF batches for a society session.

  ## Examples

      iex> Strategies.list_pending_diffs("session_123")
      {:ok, [
        %{
          batch_id: "diff_batch_abc123",
          society_id: "lamas",
          status: :pending,
          entries_count: 5,
          conflicts_count: 2,
          created_at: ~U[2023-10-31 12:00:00Z]
        }
      ]}
  """
  @spec list_pending_diffs(String.t()) :: {:ok, [map()]} | {:error, term()}
  def list_pending_diffs(session_id) do
    # List all batch files from storage
    case Storage.list_keys(@diff_storage_base) do
      {:ok, batch_files} ->
        batches =
          batch_files
          |> Enum.filter(&String.ends_with?(&1, ".json"))
          |> Enum.map(&load_batch_from_file/1)
          |> Enum.reject(&is_nil/1)

        pending_batches = Enum.filter(batches, fn batch ->
          batch.session_id == session_id and batch.status in [:pending, :conflict_resolution]
        end)

        summaries = Enum.map(pending_batches, &batch_summary/1)

        {:ok, summaries}

      {:error, reason} ->
        Logger.warning("Failed to list batch diffs: #{inspect(reason)}")
        {:ok, []}
    end
  end

  # Private Implementation

  defp generate_batch_id(society_id) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "diff_batch_#{society_id}_#{timestamp}_#{random}"
  end

  defp process_diff_entry(entry) do
    %{
      agent_id: entry.agent_id,
      file_path: entry.file_path,
      current_content: entry.current_content,
      proposed_content: entry.proposed_content,
      merge_strategy: entry.merge_strategy || :prefer_proposed,
      conflict_detected: false
    }
  end

  defp persist_batch_diff(batch) do
    batch_json = Jason.encode!(batch)
    Storage.write(@diff_storage_base, "#{batch.id}.json", batch_json)
  end

  defp load_batch_diff(batch_id) do
    case Storage.read(@diff_storage_base, "#{batch_id}.json") do
      {:ok, batch_json} ->
        batch = Jason.decode!(batch_json, keys: :atoms)
        {:ok, batch}

      error ->
        error
    end
  end

  defp load_batch_from_file(filename) do
    batch_id = String.replace_suffix(filename, ".json", "")

    case load_batch_diff(batch_id) do
      {:ok, batch} -> batch
      {:error, _reason} -> nil
    end
  end

  defp resolve_diff_entry(entry, mode) do
    case detect_conflicts(entry) do
      [] ->
        # No conflicts, apply merge strategy
        resolved_content = apply_merge_strategy(entry)
        resolved_entry = %{entry | proposed_content: resolved_content}

        if mode == :preview do
          {:ok, resolved_entry}
        else
          # Actually write the file
          case write_resolved_content(entry.file_path, resolved_content) do
            :ok -> {:ok, resolved_entry}
            error -> {:error, error}
          end
        end

      conflicts ->
        conflict_data = %{
          id: generate_conflict_id(),
          agent_id: entry.agent_id,
          file_path: entry.file_path,
          type: :merge_conflict,
          conflicts: conflicts,
          current_content: entry.current_content,
          proposed_content: entry.proposed_content
        }

        {:conflict, conflict_data}
    end
  end

  defp detect_conflicts(entry) do
    # Implement conflict detection logic based on merge strategy
    case entry.merge_strategy do
      :manual_resolve ->
        [%{type: :manual_resolution_required, reason: "Manual resolution required by strategy"}]

      :prefer_proposed ->
        # No conflicts for prefer_proposed
        []

      :prefer_existing ->
        # No conflicts for prefer_existing
        []

      :union_unique_by_key_path ->
        detect_key_conflicts(entry.current_content, entry.proposed_content)

      _ ->
        []
    end
  end

  defp detect_key_conflicts(current, proposed) do
    # Try to parse as YAML or JSON
    with {:ok, current_data} <- parse_structured_content(current),
         {:ok, proposed_data} <- parse_structured_content(proposed) do
      detect_map_conflicts(current_data, proposed_data, [])
    else
      _ ->
        # If not structured data, no key-based conflicts possible
        []
    end
  end

  defp parse_structured_content(content) when is_binary(content) do
    # Try JSON first, then YAML
    case Jason.decode(content) do
      {:ok, data} ->
        {:ok, data}

      {:error, _} ->
        # Try YAML if available
        try_yaml_parse(content)
    end
  end

  defp parse_structured_content(_content), do: {:error, :not_structured}

  defp try_yaml_parse(_content) do
    # YAML parsing would require yamerl or similar
    # For now, return error if JSON fails
    # This can be enhanced with YAML support later
    {:error, :yaml_not_supported}
  rescue
    _ -> {:error, :parse_failed}
  end

  defp detect_map_conflicts(current, proposed, path) when is_map(current) and is_map(proposed) do
    current_keys = MapSet.new(Map.keys(current))
    proposed_keys = MapSet.new(Map.keys(proposed))
    common_keys = MapSet.intersection(current_keys, proposed_keys)

    # Check for value conflicts in common keys
    Enum.flat_map(common_keys, fn key ->
      current_value = Map.get(current, key)
      proposed_value = Map.get(proposed, key)
      key_path = path ++ [key]

      cond do
        # Both are maps, recurse
        is_map(current_value) and is_map(proposed_value) ->
          detect_map_conflicts(current_value, proposed_value, key_path)

        # Both are lists, check for conflicts
        is_list(current_value) and is_list(proposed_value) ->
          if current_value != proposed_value do
            [
              %{
                type: :list_conflict,
                path: key_path,
                current: current_value,
                proposed: proposed_value,
                reason: "Different list values at key path"
              }
            ]
          else
            []
          end

        # Different values
        current_value != proposed_value ->
          [
            %{
              type: :value_conflict,
              path: key_path,
              current: current_value,
              proposed: proposed_value,
              reason: "Different values for same key"
            }
          ]

        # Same values, no conflict
        true ->
          []
      end
    end)
  end

  defp detect_map_conflicts(_current, _proposed, _path), do: []

  defp apply_merge_strategy(entry) do
    case entry.merge_strategy do
      :prefer_proposed -> entry.proposed_content
      :prefer_existing -> entry.current_content
      :union_unique_by_key_path -> merge_by_unique_keys(entry.current_content, entry.proposed_content)
      :append -> entry.current_content <> "\n" <> entry.proposed_content
      :prepend -> entry.proposed_content <> "\n" <> entry.current_content
      _ -> entry.proposed_content
    end
  end

  defp merge_by_unique_keys(current, proposed) do
    # Try to parse as structured data
    with {:ok, current_data} <- parse_structured_content(current),
         {:ok, proposed_data} <- parse_structured_content(proposed) do
      # Deep merge maps, keeping unique keys from both
      merged_data = deep_merge_maps(current_data, proposed_data)

      # Re-encode as same format (JSON for now, YAML support can be added)
      case Jason.encode(merged_data, pretty: true) do
        {:ok, json} -> json
        {:error, _} -> proposed
      end
    else
      _ ->
        # Fall back to proposed content if not structured
        proposed
    end
  end

  defp deep_merge_maps(map1, map2) when is_map(map1) and is_map(map2) do
    Map.merge(map1, map2, fn _key, val1, val2 ->
      cond do
        # Both are maps, recurse
        is_map(val1) and is_map(val2) ->
          deep_merge_maps(val1, val2)

        # Both are lists, union them
        is_list(val1) and is_list(val2) ->
          Enum.uniq(val1 ++ val2)

        # Otherwise prefer proposed (val2)
        true ->
          val2
      end
    end)
  end

  defp deep_merge_maps(_map1, map2), do: map2

  defp write_resolved_content(file_path, content) do
    # Determine storage scope from file path
    # Convention: first part of path is scope
    scope_and_key = parse_file_path_for_storage(file_path)

    case scope_and_key do
      {:ok, {scope, key}} ->
        Storage.write(scope, key, content)

      {:error, reason} ->
        Logger.error("Failed to parse file path for storage: #{file_path} - #{inspect(reason)}")
        {:error, {:invalid_path, reason}}
    end
  end

  defp parse_file_path_for_storage(file_path) do
    # Split path into components
    parts = String.split(file_path, "/", trim: true)

    case parts do
      [] ->
        {:error, :empty_path}

      [single] ->
        # Single component, use "evolution" as default scope
        {:ok, {"evolution", single}}

      [scope | rest] ->
        # Multi-component path, first is scope
        key = Enum.join(rest, "/")
        {:ok, {scope, key}}
    end
  end

  defp generate_conflict_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp calculate_impact_analysis(resolved_entries) do
    total_size_change =
      Enum.reduce(resolved_entries, 0, fn entry, acc ->
        current_size = byte_size(entry.current_content || "")
        proposed_size = byte_size(entry.proposed_content || "")
        acc + (proposed_size - current_size)
      end)

    %{
      files_changed: length(resolved_entries),
      total_size_change: total_size_change,
      critical_files_affected: count_critical_files(resolved_entries),
      estimated_risk_level: assess_risk_level(resolved_entries)
    }
  end

  defp count_critical_files(entries) do
    critical_patterns = [".yaml", "config", "prompt"]

    Enum.count(entries, fn entry ->
      Enum.any?(critical_patterns, fn pattern ->
        String.contains?(entry.file_path, pattern)
      end)
    end)
  end

  defp assess_risk_level(entries) do
    cond do
      length(entries) > 10 -> :high
      count_critical_files(entries) > 2 -> :medium
      true -> :low
    end
  end

  defp generate_safety_warnings(entries) do
    warnings = []

    # Check for critical file modifications
    critical_warnings = Enum.flat_map(entries, fn entry ->
      if String.contains?(entry.file_path, "config") do
        ["Configuration file modification detected: #{entry.file_path}"]
      else
        []
      end
    end)

    warnings ++ critical_warnings
  end

  defp apply_diff_entries(entries, skip_conflicts, conflict_resolutions) do
    Enum.reduce(entries, {[], [], []}, fn entry, {applied, skipped, failed} ->
      case resolve_diff_entry(entry, :apply) do
        {:ok, resolved_entry} ->
          {[resolved_entry | applied], skipped, failed}

        {:conflict, conflict_data} ->
          if skip_conflicts do
            {applied, [entry | skipped], failed}
          else
            # Check if resolution provided
            case Map.get(conflict_resolutions, conflict_data.id) do
              nil ->
                {applied, [entry | skipped], failed}

              resolution ->
                case apply_conflict_resolution(entry, resolution) do
                  {:ok, resolved_entry} -> {[resolved_entry | applied], skipped, failed}
                  {:error, _} -> {applied, skipped, [entry | failed]}
                end
            end
          end

        {:error, _reason} ->
          {applied, skipped, [entry | failed]}
      end
    end)
  end

  defp apply_conflict_resolution(entry, resolution) do
    case resolution.resolution do
      :use_proposed ->
        resolved_entry = %{entry | current_content: entry.proposed_content}
        write_resolved_content(entry.file_path, entry.proposed_content)
        {:ok, resolved_entry}

      :use_existing ->
        {:ok, entry}

      :use_custom ->
        write_resolved_content(entry.file_path, resolution.custom_content)
        resolved_entry = %{entry | current_content: resolution.custom_content}
        {:ok, resolved_entry}

      _ ->
        {:error, :invalid_resolution}
    end
  end

  defp create_rollback_snapshot(batch) do
    rollback_id = "rollback_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))

    # Capture current content for all files in the batch
    snapshot_entries =
      Enum.map(batch.entries, fn entry ->
        %{
          file_path: entry.file_path,
          content: entry.current_content,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    snapshot_data = %{
      rollback_id: rollback_id,
      batch_id: batch.id,
      society_id: batch.society_id,
      session_id: batch.session_id,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      entries: snapshot_entries
    }

    # Persist snapshot to storage
    case persist_rollback_snapshot(rollback_id, snapshot_data) do
      :ok ->
        Logger.info("Created rollback snapshot #{rollback_id} for batch #{batch.id}")

        # Emit telemetry
        :telemetry.execute([:society, :diff, :snapshot_created], %{
          entries_count: length(snapshot_entries)
        }, %{
          rollback_id: rollback_id,
          batch_id: batch.id
        })

        {:ok, rollback_id}

      {:error, reason} = error ->
        Logger.error("Failed to create rollback snapshot: #{inspect(reason)}")
        error
    end
  end

  defp persist_rollback_snapshot(rollback_id, snapshot_data) do
    scope = "evolution/rollbacks"
    key = "#{rollback_id}.json"

    case Jason.encode(snapshot_data) do
      {:ok, json} ->
        Storage.write(scope, key, json)

      {:error, reason} ->
        {:error, {:encode_error, reason}}
    end
  end

  defp find_conflict(conflicts, conflict_id) do
    case Enum.find(conflicts, fn c -> c.id == conflict_id end) do
      nil -> {:error, :not_found}
      conflict -> {:ok, conflict}
    end
  end

  defp generate_diff_visualization(conflict) do
    current_lines = String.split(conflict.current_content || "", "\n")
    proposed_lines = String.split(conflict.proposed_content || "", "\n")

    # Generate unified diff format
    diff_lines = generate_unified_diff(current_lines, proposed_lines)

    # Format as unified diff
    header = [
      "--- current/#{conflict.file_path}",
      "+++ proposed/#{conflict.file_path}"
    ]

    (header ++ diff_lines)
    |> Enum.join("\n")
  end

  defp generate_unified_diff(current_lines, proposed_lines) do
    # Simple line-by-line diff (can be enhanced with LCS algorithm for better diffs)
    max_len = max(length(current_lines), length(proposed_lines))

    {diff_lines, _} =
      Enum.reduce(0..(max_len - 1), {[], {0, 0}}, fn idx, {acc, {curr_line, prop_line}} ->
        current = Enum.at(current_lines, idx)
        proposed = Enum.at(proposed_lines, idx)

        case {current, proposed} do
          {nil, nil} ->
            {acc, {curr_line, prop_line}}

          {nil, prop} ->
            # Addition
            {acc ++ ["@@ -#{curr_line},0 +#{prop_line + 1},1 @@", "+#{prop}"], {curr_line, prop_line + 1}}

          {curr, nil} ->
            # Deletion
            {acc ++ ["@@ -#{curr_line + 1},1 +#{prop_line},0 @@", "-#{curr}"], {curr_line + 1, prop_line}}

          {same, same} ->
            # No change
            {acc ++ [" #{same}"], {curr_line + 1, prop_line + 1}}

          {curr, prop} ->
            # Modification
            {acc ++ ["@@ -#{curr_line + 1},1 +#{prop_line + 1},1 @@", "-#{curr}", "+#{prop}"], {curr_line + 1, prop_line + 1}}
        end
      end)

    diff_lines
  end

  defp generate_resolution_options(conflict) do
    base_options = [
      %{id: :use_proposed, label: "Use Proposed", description: "Accept the proposed changes"},
      %{id: :use_existing, label: "Keep Existing", description: "Keep the current content"},
      %{id: :manual_edit, label: "Manual Edit", description: "Manually edit the content"}
    ]

    case conflict.type do
      :merge_conflict ->
        base_options ++ [
          %{id: :merge_sections, label: "Merge Sections", description: "Intelligently merge both versions"}
        ]

      _ ->
        base_options
    end
  end

  defp generate_resolution_recommendations(conflict) do
    case conflict.type do
      :merge_conflict ->
        ["Consider using 'Merge Sections' for configuration files", "Review dependencies before applying"]

      :manual_resolution_required ->
        ["Manual review recommended for this file type", "Validate changes in dry-run mode first"]

      _ ->
        ["Review changes carefully before applying"]
    end
  end

  defp analyze_file_context(file_path) do
    %{
      file_type: determine_file_type(file_path),
      importance: assess_file_importance(file_path),
      dependencies: analyze_file_dependencies(file_path)
    }
  end

  defp analyze_file_dependencies(file_path) do
    # Analyze file dependencies based on file type and content
    file_type = determine_file_type(file_path)

    case file_type do
      :yaml ->
        # YAML config files may depend on other config files
        analyze_yaml_dependencies(file_path)

      :json ->
        # JSON files may reference other files
        analyze_json_dependencies(file_path)

      :config ->
        # Config files may include or reference other configs
        analyze_config_dependencies(file_path)

      _ ->
        # Generic file dependency detection
        []
    end
  end

  defp analyze_yaml_dependencies(file_path) do
    # Common patterns in YAML that indicate dependencies:
    # - include: other_file.yaml
    # - import: path/to/file
    # - extends: base_config
    path_parts = String.split(file_path, "/")
    base_dir = Enum.drop(path_parts, -1) |> Enum.join("/")

    potential_deps = [
      # Same directory files
      "#{base_dir}/base.yaml",
      "#{base_dir}/common.yaml",
      # Parent directory common configs
      "config/common.yaml",
      "config/defaults.yaml"
    ]

    Enum.filter(potential_deps, fn dep ->
      # Would check if file exists in actual implementation
      String.length(dep) > 0
    end)
  end

  defp analyze_json_dependencies(file_path) do
    # JSON dependencies often in package.json or config files
    if String.ends_with?(file_path, "package.json") do
      # Package dependencies would be in the JSON content
      ["package-lock.json", "node_modules"]
    else
      []
    end
  end

  defp analyze_config_dependencies(file_path) do
    # Config files may reference other configs
    path_parts = String.split(file_path, "/")
    base_name = List.last(path_parts)

    cond do
      String.contains?(base_name, "dev") ->
        ["config/base.config", "config/common.config"]

      String.contains?(base_name, "prod") ->
        ["config/base.config", "config/common.config"]

      true ->
        []
    end
  end

  defp determine_file_type(file_path) do
    cond do
      String.ends_with?(file_path, ".yaml") -> :yaml
      String.ends_with?(file_path, ".json") -> :json
      String.ends_with?(file_path, ".md") -> :markdown
      String.contains?(file_path, "config") -> :config
      true -> :unknown
    end
  end

  defp assess_file_importance(file_path) do
    cond do
      String.contains?(file_path, "config") -> :critical
      String.contains?(file_path, "prompt") -> :high
      String.ends_with?(file_path, ".yaml") -> :medium
      true -> :low
    end
  end

  defp validate_rollback_data(nil), do: {:error, :no_rollback_data}
  defp validate_rollback_data(rollback_data), do: {:ok, rollback_data}

  defp restore_from_snapshot(rollback_data) do
    rollback_id = rollback_data.rollback_id

    # Load snapshot from storage
    case load_rollback_snapshot(rollback_id) do
      {:ok, snapshot} ->
        # Restore each file from snapshot
        {restored, failed} =
          Enum.reduce(snapshot.entries, {[], []}, fn entry, {restored_acc, failed_acc} ->
            case write_resolved_content(entry.file_path, entry.content) do
              :ok ->
                {[entry.file_path | restored_acc], failed_acc}

              {:error, reason} ->
                Logger.error("Failed to restore #{entry.file_path}: #{inspect(reason)}")
                {restored_acc, [{entry.file_path, reason} | failed_acc]}
            end
          end)

        # Emit telemetry
        :telemetry.execute([:society, :diff, :rollback_completed], %{
          restored_count: length(restored),
          failed_count: length(failed)
        }, %{
          rollback_id: rollback_id,
          batch_id: snapshot.batch_id
        })

        result = %{
          restored_count: length(restored),
          failed_count: length(failed),
          restored_files: restored,
          failed_files: failed,
          rollback_completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        if length(failed) > 0 do
          Logger.warning("Rollback partially completed: #{length(restored)} restored, #{length(failed)} failed")
        else
          Logger.info("Rollback completed successfully: #{length(restored)} files restored")
        end

        result

      {:error, reason} ->
        Logger.error("Failed to load rollback snapshot #{rollback_id}: #{inspect(reason)}")

        %{
          restored_count: 0,
          failed_count: 0,
          error: reason,
          rollback_completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  defp load_rollback_snapshot(rollback_id) do
    scope = "evolution/rollbacks"
    key = "#{rollback_id}.json"

    case Storage.read(scope, key) do
      {:ok, json} ->
        case Jason.decode(json, keys: :atoms) do
          {:ok, snapshot} -> {:ok, snapshot}
          {:error, reason} -> {:error, {:decode_error, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp batch_summary(batch) do
    %{
      batch_id: batch.id,
      society_id: batch.society_id,
      status: batch.status,
      entries_count: length(batch.entries),
      conflicts_count: length(batch.conflicts),
      created_at: batch.created_at
    }
  end
end

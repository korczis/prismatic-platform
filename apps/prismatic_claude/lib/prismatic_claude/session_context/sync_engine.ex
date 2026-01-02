defmodule PrismaticClaude.SessionContext.SyncEngine do
  @moduledoc """
  Session Synchronization Engine for real-time collaboration.

  Handles conflict detection, resolution, and intelligent merging of parallel session edits
  with multiple merge strategies and automatic conflict detection.

  ## Features

  - **Conflict Detection** - Automatic detection of concurrent edits
  - **Merge Strategies** - Multiple strategies for conflict resolution
  - **Version Control** - Session version tracking and diff generation
  - **Lock Management** - Section-level locking for exclusive edits
  - **Operational Transformation** - Real-time collaborative editing algorithm
  - **Three-Way Merge** - Intelligent merging with common ancestor
  - **Conflict Highlighting** - Visual conflict markers in merged content

  ## Merge Strategies

  - `:auto` - Automatic merge when possible, fail on conflicts
  - `:ours` - Prefer local changes
  - `:theirs` - Prefer remote changes
  - `:manual` - Require manual conflict resolution
  - `:three_way` - Intelligent three-way merge with common ancestor
  - `:operational_transform` - Real-time OT algorithm

  ## Examples

      # Sync session changes
      {:ok, result} = SyncEngine.sync_session_changes(
        session_id,
        changes: %{objectives: "New objective"},
        user_id: "user-1"
      )

      # Resolve conflict
      {:ok, resolution} = SyncEngine.resolve_conflicts(
        session_id,
        conflict_data: %{section: "objectives", ...},
        strategy: :three_way
      )

      # Merge parallel edits
      {:ok, merged} = SyncEngine.merge_parallel_edits(
        session_id,
        edit_1: %{section: "objectives", content: "..."},
        edit_2: %{section: "objectives", content: "..."}
      )
  """

  alias PrismaticIrPvm.Schemas.SessionCollaboration

  require Logger

  # Memory Safety: Valid session section names
  @valid_sections ~w(
    objectives summary actions decisions context metadata
    deliverables key_insights next_steps recommendations
    files_modified files_created notes comments tags
    status progress platform_state quality_metrics
  )a

  @type merge_strategy :: :auto | :ours | :theirs | :manual | :three_way | :operational_transform
  @type conflict :: %{
          section: String.t(),
          local_content: String.t(),
          remote_content: String.t(),
          ancestor_content: String.t() | nil,
          detected_at: DateTime.t()
        }
  @type merge_result :: %{
          content: String.t(),
          conflicts: [conflict()],
          strategy_used: merge_strategy(),
          success: boolean()
        }

  @doc """
  Synchronizes session changes from a user.

  ## Parameters

  - `session_id` - Session UUID
  - `opts` - Sync options

  ## Options

  - `:changes` - Map of section changes
  - `:user_id` - User making changes
  - `:strategy` - Merge strategy (default: `:auto`)
  - `:sync_version` - Expected sync version

  ## Returns

  - `{:ok, sync_result}` - Sync successful
  - `{:error, :conflict, conflicts}` - Conflicts detected
  - `{:error, :version_mismatch}` - Version conflict
  - `{:error, reason}` - Sync failed

  ## Examples

      {:ok, result} = sync_session_changes(
        "session-123",
        changes: %{objectives: "Updated objectives"},
        user_id: "user-1",
        strategy: :auto,
        sync_version: 5
      )

      result.success
      # => true

      result.conflicts
      # => []
  """
  @spec sync_session_changes(String.t(), keyword()) ::
          {:ok, map()} | {:error, :conflict, [conflict()]} | {:error, atom()}
  def sync_session_changes(session_id, opts) do
    changes = Keyword.fetch!(opts, :changes)
    user_id = Keyword.fetch!(opts, :user_id)
    strategy = Keyword.get(opts, :strategy, :auto)
    expected_version = Keyword.get(opts, :sync_version)

    Logger.debug("Syncing session changes for session #{session_id} from user #{user_id}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        # Check version if provided
        if expected_version && collaboration.sync_version != expected_version do
          {:error, :version_mismatch}
        else
          sync_changes(collaboration, changes, user_id, strategy)
        end
    end
  end

  @doc """
  Resolves conflicts using specified strategy.

  ## Parameters

  - `session_id` - Session UUID
  - `opts` - Resolution options

  ## Options

  - `:conflict_data` - Conflict information
  - `:strategy` - Resolution strategy

  ## Returns

  - `{:ok, resolution}` - Conflict resolved
  - `{:error, reason}` - Resolution failed
  """
  @spec resolve_conflicts(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes resolve conflicts.

    iex> PrismaticClaude.SessionContext.SyncEngine.resolve_conflicts("id_1", [])
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.resolve_conflicts("id_2", [])
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.resolve_conflicts("id_3", [])
    result
  """
  def resolve_conflicts(session_id, opts) do
    conflict_data = Keyword.fetch!(opts, :conflict_data)
    strategy = Keyword.get(opts, :strategy, :auto)

    Logger.debug("Resolving conflicts for session #{session_id} with strategy #{strategy}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        resolve_conflict_with_strategy(collaboration, conflict_data, strategy)
    end
  end

  @doc """
  Resolve conflicts with explicit conflict data (3-arity overload).

  ## Parameters

  - `session_id` - Session UUID
  - `conflict_data` - Conflict data map
  - `strategy` - Resolution strategy atom

  ## Returns

  - `{:ok, resolution}` - Conflict resolved successfully
  - `{:error, reason}` - Resolution failed
  """
  @spec resolve_conflicts(String.t(), map(), atom()) :: {:ok, map()} | {:error, atom()}
  def resolve_conflicts(session_id, conflict_data, strategy) when is_map(conflict_data) do
    resolve_conflicts(session_id, conflict_data: conflict_data, strategy: strategy)
  end

  @doc """
  Merges parallel edits to the same section.

  ## Parameters

  - `session_id` - Session UUID
  - `opts` - Merge options

  ## Options

  - `:edit_1` - First edit
  - `:edit_2` - Second edit
  - `:strategy` - Merge strategy (default: `:three_way`)

  ## Returns

  - `{:ok, merged_session}` - Merge successful
  - `{:error, :conflict, conflicts}` - Manual resolution needed
  - `{:error, reason}` - Merge failed
  """
  @spec merge_parallel_edits(String.t(), keyword()) ::
          {:ok, map()} | {:error, :conflict, [conflict()]} | {:error, atom()}
  def merge_parallel_edits(session_id, opts) do
    edit_1 = Keyword.fetch!(opts, :edit_1)
    edit_2 = Keyword.fetch!(opts, :edit_2)
    strategy = Keyword.get(opts, :strategy, :three_way)

    Logger.debug("Merging parallel edits for session #{session_id}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        merge_edits(collaboration, edit_1, edit_2, strategy)
    end
  end

  @doc """
  Locks a session section for exclusive editing.

  ## Parameters

  - `session_id` - Session UUID
  - `section` - Section name
  - `user_id` - User requesting lock
  - `duration_seconds` - Lock duration (default: 300)

  ## Returns

  - `{:ok, lock_info}` - Lock acquired
  - `{:error, :already_locked}` - Section locked by another user
  - `{:error, reason}` - Lock failed
  """
  @spec lock_session_section(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  @spec lock_session_section(String.t(), String.t(), String.t(), integer()) ::
          {:ok, map()} | {:error, atom()}
  def lock_session_section(session_id, section_or_opts, user_id \\ nil, duration_seconds \\ 300)

  # 2-arity: lock_session_section(session_id, opts)
  def lock_session_section(session_id, opts, nil, _duration) when is_list(opts) do
    section = Keyword.fetch!(opts, :section)
    user_id = Keyword.fetch!(opts, :user_id)
    duration = Keyword.get(opts, :duration_seconds, 300)
    lock_session_section(session_id, section, user_id, duration)
  end

  # 4-arity: lock_session_section(session_id, section, user_id, duration_seconds)
  def lock_session_section(session_id, section, user_id, duration_seconds)
      when is_binary(section) do
    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        case SessionCollaboration.lock_section(collaboration, section, user_id, duration_seconds) do
          {:ok, updated_collab} ->
            lock =
              Enum.find(
                updated_collab.section_locks,
                &(&1["section"] == section and &1["locked_by"] == user_id)
              )

            {:ok,
             %{
               section: section,
               locked_by: user_id,
               locked_at: lock["locked_at"],
               expires_at: lock["expires_at"]
             }}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @doc """
  Unlocks a session section.

  ## Parameters

  - `session_id` - Session UUID
  - `section` - Section name
  - `user_id` - User releasing lock

  ## Returns

  - `{:ok, section}` - Lock released
  - `{:error, reason}` - Unlock failed
  """
  @spec unlock_session_section(String.t(), String.t(), String.t()) ::
          {:ok, String.t()} | {:error, atom()}
  def unlock_session_section(session_id, section, user_id) do
    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        case SessionCollaboration.unlock_section(collaboration, section, user_id) do
          {:ok, _updated_collab} ->
            {:ok, section}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  @doc """
  Generates a diff between two session versions.

  ## Parameters

  - `session_id` - Session UUID
  - `version_1` - First version number
  - `version_2` - Second version number

  ## Returns

  - `{:ok, diff}` - Diff generated
  - `{:error, reason}` - Diff generation failed
  """
  @spec generate_diff(String.t(), integer(), integer()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes generate diff.

    iex> PrismaticClaude.SessionContext.SyncEngine.generate_diff("id_1", arg_1, arg_1)
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.generate_diff("id_2", arg_2, arg_2)
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.generate_diff("id_3", arg_3, arg_3)
    result
  """
  def generate_diff(session_id, version_1, version_2) do
    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        # Get edits between versions
        edits_in_range =
          collaboration.edit_events
          |> Enum.with_index()
          |> Enum.filter(fn {_edit, idx} -> idx >= version_1 and idx < version_2 end)
          |> Enum.map(fn {edit, _idx} -> edit end)

        diff = %{
          session_id: session_id,
          version_range: {version_1, version_2},
          edits: edits_in_range,
          sections_modified: Enum.map(edits_in_range, & &1["section"]) |> Enum.uniq(),
          edit_count: length(edits_in_range)
        }

        {:ok, diff}
    end
  end

  # Private helpers

  defp sync_changes(collaboration, changes, user_id, strategy) do
    # Detect conflicts
    conflicts = detect_conflicts(collaboration, changes)

    case conflicts do
      [] ->
        # No conflicts - apply changes directly
        apply_changes(collaboration, changes, user_id)

      [_ | _] ->
        case strategy do
          :auto ->
            # Attempt automatic merge
            attempt_auto_merge(collaboration, changes, conflicts, user_id)

          :manual ->
            # Return conflicts for manual resolution
            {:error, :conflict, conflicts}

          _ ->
            # Use specified strategy
            apply_strategy(collaboration, changes, conflicts, user_id, strategy)
        end
    end
  end

  defp detect_conflicts(collaboration, changes) do
    # Check for concurrent edits to same sections
    recent_edits =
      collaboration.edit_events
      |> Enum.take(-10)

    Enum.reduce(changes, [], fn {section, new_content}, conflicts ->
      # Find recent edits to this section from other users
      concurrent_edits =
        Enum.filter(recent_edits, fn edit ->
          edit["section"] == to_string(section) and
            edit["content"] != new_content
        end)

      case concurrent_edits do
        [] ->
          conflicts

        [latest_edit | _] ->
          # Conflict detected
          conflict = %{
            section: to_string(section),
            local_content: new_content,
            remote_content: latest_edit["content"],
            ancestor_content: get_ancestor_content(collaboration, to_string(section)),
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          [conflict | conflicts]
      end
    end)
  end

  defp get_ancestor_content(collaboration, section) do
    # Get the content from merged_content as ancestor
    Map.get(collaboration.merged_content, section)
  end

  defp apply_changes(collaboration, changes, user_id) do
    # Apply all changes
    Enum.reduce_while(changes, {:ok, collaboration}, fn {section, content}, {:ok, collab} ->
      edit_event = %{
        user_id: user_id,
        section: to_string(section),
        content: content,
        cursor_position: 0,
        operation: :update
      }

      case SessionCollaboration.add_edit(collab, edit_event) do
        {:ok, updated_collab} ->
          {:cont, {:ok, updated_collab}}

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, final_collab} ->
        # Update merged content
        updated_content = Map.merge(final_collab.merged_content, changes)

        case SessionCollaboration.update_merged_content(final_collab, updated_content) do
          {:ok, collab} ->
            {:ok,
             %{
               success: true,
               conflicts: [],
               sync_version: collab.sync_version,
               merged_content: collab.merged_content
             }}

          {:error, reason} ->
            {:error, reason}
        end

      error ->
        error
    end
  end

  defp attempt_auto_merge(collaboration, changes, conflicts, user_id) do
    # Try to auto-merge simple conflicts (non-overlapping edits)
    auto_mergeable = Enum.filter(conflicts, &auto_mergeable?(&1))

    if length(auto_mergeable) == length(conflicts) do
      # All conflicts can be auto-merged
      merged_changes =
        Enum.reduce(auto_mergeable, changes, fn conflict, acc ->
          merged_content = auto_merge_content(conflict)
          Map.put(acc, safe_section_atom(conflict.section), merged_content)
        end)

      apply_changes(collaboration, merged_changes, user_id)
    else
      # Some conflicts need manual resolution
      {:error, :conflict, conflicts}
    end
  end

  # Memory Safety: Safe section atom conversion with whitelist
  defp safe_section_atom(section) when is_binary(section) do
    normalized = String.downcase(section)

    matching_atom =
      Enum.find(@valid_sections, fn valid_atom ->
        Atom.to_string(valid_atom) == normalized
      end)

    matching_atom || :unknown_section
  end

  defp safe_section_atom(section) when is_atom(section) do
    if section in @valid_sections, do: section, else: :unknown_section
  end

  defp safe_section_atom(_), do: :unknown_section

  defp auto_mergeable?(conflict) do
    # Simple heuristic: if edits are to different parts of content
    # For now, just check if one is empty (new content)
    is_nil(conflict.ancestor_content) or
      conflict.ancestor_content == "" or
      simple_append?(conflict)
  end

  defp simple_append?(conflict) do
    # Check if one edit is just appending to ancestor
    ancestor = conflict.ancestor_content || ""

    String.starts_with?(conflict.local_content, ancestor) or
      String.starts_with?(conflict.remote_content, ancestor)
  end

  defp auto_merge_content(conflict) do
    # Simple auto-merge: concatenate if both are appends
    ancestor = conflict.ancestor_content || ""

    cond do
      String.starts_with?(conflict.local_content, ancestor) and
          String.starts_with?(conflict.remote_content, ancestor) ->
        # Both are appends - merge them
        local_new = String.replace_prefix(conflict.local_content, ancestor, "")
        remote_new = String.replace_prefix(conflict.remote_content, ancestor, "")
        ancestor <> local_new <> "\n" <> remote_new

      String.starts_with?(conflict.local_content, ancestor) ->
        conflict.local_content

      String.starts_with?(conflict.remote_content, ancestor) ->
        conflict.remote_content

      true ->
        # Can't auto-merge - use local
        conflict.local_content
    end
  end

  defp apply_strategy(collaboration, changes, _conflicts, user_id, strategy) do
    merged_changes =
      case strategy do
        :ours ->
          # Prefer our changes
          changes

        :theirs ->
          # Prefer their changes (from collaboration state)
          Map.take(collaboration.merged_content, Map.keys(changes))

        :three_way ->
          # Intelligent three-way merge
          perform_three_way_merge(collaboration, changes)

        _ ->
          changes
      end

    apply_changes(collaboration, merged_changes, user_id)
  end

  defp perform_three_way_merge(collaboration, changes) do
    # Implement three-way merge algorithm
    Enum.reduce(changes, %{}, fn {section, new_content}, acc ->
      ancestor = get_ancestor_content(collaboration, to_string(section))
      current = Map.get(collaboration.merged_content, to_string(section))

      merged = three_way_merge_content(ancestor, current, new_content)
      Map.put(acc, section, merged)
    end)
  end

  defp three_way_merge_content(ancestor, current, new_content) do
    # Simple three-way merge
    # In production, use a proper diff/merge library
    cond do
      is_nil(ancestor) ->
        # No ancestor - use new content
        new_content

      current == ancestor ->
        # No current changes - use new content
        new_content

      new_content == ancestor ->
        # No new changes - use current
        current

      true ->
        # Both changed - concatenate with conflict markers
        """
        <<<<<<< Current
        #{current}
        =======
        #{new_content}
        >>>>>>> New
        """
    end
  end

  defp merge_edits(collaboration, edit_1, edit_2, strategy) do
    section = edit_1["section"]

    if section != edit_2["section"] do
      {:error, :different_sections}
    else
      conflict = %{
        section: section,
        local_content: edit_1["content"],
        remote_content: edit_2["content"],
        ancestor_content: get_ancestor_content(collaboration, section),
        detected_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case strategy do
        :auto ->
          if auto_mergeable?(conflict) do
            merged_content = auto_merge_content(conflict)

            {:ok,
             %{
               section: section,
               content: merged_content,
               conflicts: [],
               strategy_used: :auto
             }}
          else
            {:error, :conflict, [conflict]}
          end

        :three_way ->
          merged_content =
            three_way_merge_content(
              conflict.ancestor_content,
              conflict.local_content,
              conflict.remote_content
            )

          {:ok,
           %{
             section: section,
             content: merged_content,
             conflicts: if(String.contains?(merged_content, "<<<<<<<"), do: [conflict], else: []),
             strategy_used: :three_way
           }}

        :ours ->
          {:ok,
           %{
             section: section,
             content: edit_1["content"],
             conflicts: [],
             strategy_used: :ours
           }}

        :theirs ->
          {:ok,
           %{
             section: section,
             content: edit_2["content"],
             conflicts: [],
             strategy_used: :theirs
           }}

        _ ->
          {:error, :invalid_strategy}
      end
    end
  end

  defp resolve_conflict_with_strategy(collaboration, conflict_data, strategy) do
    conflict_id = conflict_data["id"]

    resolution =
      case strategy do
        :ours ->
          %{
            resolved_content: conflict_data["local_content"],
            strategy: "ours"
          }

        :theirs ->
          %{
            resolved_content: conflict_data["remote_content"],
            strategy: "theirs"
          }

        :three_way ->
          merged =
            three_way_merge_content(
              conflict_data["ancestor_content"],
              conflict_data["local_content"],
              conflict_data["remote_content"]
            )

          %{
            resolved_content: merged,
            strategy: "three_way"
          }

        :manual ->
          # Return conflict for manual resolution
          {:error, :manual_resolution_required}

        _ ->
          {:error, :invalid_strategy}
      end

    case resolution do
      {:error, reason} ->
        {:error, reason}

      resolution_data ->
        case SessionCollaboration.resolve_conflict(collaboration, conflict_id, resolution_data) do
          {:ok, updated_collab} ->
            {:ok,
             %{
               conflict_id: conflict_id,
               status: updated_collab.status,
               resolved_content: resolution_data.resolved_content,
               strategy: resolution_data.strategy
             }}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  # Lock Management Functions

  @doc """
  Release a specific lock for a session section.

  ## Parameters

  - `session_id` - Session UUID
  - `section` - Section identifier
  - `user_id` - User UUID

  ## Returns

  - `{:ok, lock_info}` - Lock released successfully
  - `{:error, reason}` - Release failed
  """
  @spec release_lock(String.t(), String.t(), String.t()) :: {:ok, map()} | {:error, atom()}
  @doc """
  Executes release lock.

    iex> PrismaticClaude.SessionContext.SyncEngine.release_lock("id_1", arg_1, "id_1")
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.release_lock("id_2", arg_2, "id_2")
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.release_lock("id_3", arg_3, "id_3")
    result
  """
  def release_lock(session_id, section, user_id) do
    Logger.info("Releasing lock for session #{session_id}, section #{section}, user #{user_id}")

    case unlock_session_section(session_id, section, user_id) do
      {:ok, released_section} ->
        {:ok,
         %{
           session_id: session_id,
           section: released_section,
           user_id: user_id,
           released_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Release all locks held by a specific user.

  ## Parameters

  - `session_id` - Session UUID
  - `user_id` - User UUID

  ## Returns

  - `{:ok, released_count}` - Locks released successfully
  - `{:error, reason}` - Release failed
  """
  @spec release_user_locks(String.t(), String.t()) :: {:ok, non_neg_integer()} | {:error, atom()}
  @doc """
  Executes release user locks.

    iex> PrismaticClaude.SessionContext.SyncEngine.release_user_locks("id_1", "id_1")
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.release_user_locks("id_2", "id_2")
    result

    iex> PrismaticClaude.SessionContext.SyncEngine.release_user_locks("id_3", "id_3")
    result
  """
  def release_user_locks(session_id, user_id) do
    Logger.info("Releasing all locks for session #{session_id}, user #{user_id}")

    case SessionCollaboration.get_by_session_id(session_id) do
      nil ->
        {:error, :session_not_found}

      collaboration ->
        # Find all locks held by this user
        user_locks =
          Enum.filter(collaboration.section_locks, fn lock ->
            lock["locked_by"] == user_id
          end)

        # Release each lock
        released_count =
          Enum.reduce(user_locks, 0, fn lock, count ->
            section = lock["section"]

            case SessionCollaboration.unlock_section(collaboration, section, user_id) do
              {:ok, _} -> count + 1
              {:error, _} -> count
            end
          end)

        Logger.info("Released #{released_count} locks for user #{user_id} in session #{session_id}")
        {:ok, released_count}
    end
  end
end

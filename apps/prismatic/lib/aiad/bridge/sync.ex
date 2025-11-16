defmodule AIAD.Bridge.Sync do
  @moduledoc """
  Main sync orchestration module for AIAD ↔ Registry bidirectional sync.

  Coordinates all sync operations:
  - Export AIAD to registry
  - Validate sync state
  - Detect changes
  - Manage sync history
  - Rollback support

  ## Examples

      # Full sync workflow
      {:ok, result} = AIAD.Bridge.Sync.sync(
        from: :aiad,
        to: ".claude/AGENT_REGISTRY.md",
        strategy: :aiad_wins,
        dry_run: false
      )

      # Rollback
      {:ok, :rolled_back} = AIAD.Bridge.Sync.rollback("sync-2025-11-11T21-00-00Z")
  """

  alias AIAD.Bridge.{Exporter, Validator, ChangeDetector}

  @doc """
  Perform sync operation from AIAD to registry.

  ## Options

  - `:from` - Source (:aiad) (default: :aiad)
  - `:to` - Target path (required)
  - `:strategy` - Sync strategy (:aiad_wins) (default: :aiad_wins)
  - `:dry_run` - Preview without writing (default: false)
  - `:backup` - Create backup (default: true)
  - `:validate_first` - Validate before sync (default: true)
  - `:save_history` - Save sync history (default: true)
  - `:base_path` - AIAD base directory (default: ".")

  ## Returns

  - `{:ok, result}` - Sync successful
  - `{:error, reason}` - Sync failed
  """
  @spec sync(opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def sync(opts \\ []) do
    _from = Keyword.get(opts, :from, :aiad)
    to = Keyword.fetch!(opts, :to)
    dry_run = Keyword.get(opts, :dry_run, false)
    backup = Keyword.get(opts, :backup, true)
    validate_first = Keyword.get(opts, :validate_first, true)
    save_history = Keyword.get(opts, :save_history, true)
    base_path = Keyword.get(opts, :base_path, ".")

    try do
      # Step 1: Load current state
      {:ok, aiad_context} = AIAD.Loader.build_runtime_context(base_path)

      # Step 2: Validate sync state (if requested)
      validation_result =
        if validate_first do
          case Validator.validate_sync(aiad_context, to) do
            {:ok, report} ->
              if report.status == :invalid do
                {:error, "Validation failed: #{inspect(report.recommendations)}"}
              else
                {:ok, report}
              end

            error ->
              error
          end
        else
          {:ok, :skipped}
        end

      case validation_result do
        {:ok, validation_report} ->
          # Step 3: Detect changes
          {:ok, previous_state} = load_previous_state()
          {:ok, changes} = ChangeDetector.detect_changes(aiad_context, previous_state)

          # Step 4: Export to registry format
          {:ok, content} = Exporter.export_to_registry(aiad_context)

          # Step 5: Write to file (unless dry run)
          write_result =
            if dry_run do
              {:ok,
               %{
                 dry_run: true,
                 preview: String.slice(content, 0, 500) <> "...",
                 size: byte_size(content)
               }}
            else
              Exporter.write_registry(content, to, backup: backup)
            end

          case write_result do
            {:ok, write_info} ->
              # Step 6: Save sync history
              sync_id = generate_sync_id()

              history_entry =
                if save_history and not dry_run do
                  {:ok, history_path} =
                    save_sync_history(%{
                      sync_id: sync_id,
                      timestamp: DateTime.utc_now(),
                      direction: "aiad_to_registry",
                      strategy: :aiad_wins,
                      validation: validation_report,
                      changes: changes,
                      write_info: write_info,
                      dry_run: dry_run
                    })

                  history_path
                else
                  nil
                end

              # Step 7: Save current state for next sync
              unless dry_run do
                save_current_state(aiad_context)
              end

              # Build result
              result = %{
                sync_id: sync_id,
                timestamp: DateTime.utc_now(),
                dry_run: dry_run,
                changes: %{
                  added: length(changes.added),
                  removed: length(changes.removed),
                  modified: length(changes.modified),
                  unchanged: changes.unchanged
                },
                validation: validation_report,
                write_info: write_info,
                history: history_entry
              }

              {:ok, result}

            {:error, reason} ->
              {:error, "Write failed: #{reason}"}
          end

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Rollback to previous sync state.

  Restores registry from backup created during sync operation.
  """
  @spec rollback(sync_id :: String.t()) :: {:ok, :rolled_back} | {:error, term()}
  def rollback(sync_id) do
    try do
      # Load sync history
      {:ok, history} = load_sync_history(sync_id)

      # Check if backup exists
      backup_path = get_in(history, ["write_info", "backup"])

      if is_nil(backup_path) or not File.exists?(backup_path) do
        {:error, "Backup not found for sync #{sync_id}"}
      else
        # Restore from backup
        registry_path = get_in(history, ["write_info", "updated"])
        content = File.read!(backup_path)
        File.write!(registry_path, content)

        {:ok, :rolled_back}
      end
    rescue
      e -> {:error, "Rollback failed: #{Exception.message(e)}"}
    end
  end

  @doc """
  Verify sync integrity.

  Checks if registry matches expected state after sync.
  """
  @spec verify(sync_id :: String.t()) :: {:ok, :verified} | {:error, term()}
  def verify(sync_id) do
    try do
      {:ok, history} = load_sync_history(sync_id)

      registry_path = get_in(history, ["write_info", "updated"])

      if is_nil(registry_path) do
        {:error, "Registry path not found in sync history"}
      else
        registry_path_str = to_string(registry_path)

        if not File.exists?(registry_path_str) do
          {:error, "Registry file does not exist: #{registry_path_str}"}
        else
          # Load current registry state
          case AIAD.Bridge.Parser.parse_agent_registry(registry_path_str) do
            {:ok, current_agents} ->
              # Compare with expected state
              added = get_in(history, ["changes", "added"]) |> ensure_integer()
              modified = get_in(history, ["changes", "modified"]) |> ensure_integer()
              unchanged = get_in(history, ["changes", "unchanged"]) |> ensure_integer()
              expected_count = added + modified + unchanged

              if length(current_agents) == expected_count do
                {:ok, :verified}
              else
                {:error,
                 "Agent count mismatch: expected #{expected_count}, got #{length(current_agents)}"}
              end

            {:error, reason} ->
              {:error, "Failed to parse registry: #{reason}"}
          end
        end
      end
    rescue
      e -> {:error, "Verification failed: #{Exception.message(e)}"}
    end
  end

  @doc """
  Get sync history for a given sync ID.
  """
  @spec history(sync_id :: String.t()) :: {:ok, map()} | {:error, term()}
  def history(sync_id) do
    load_sync_history(sync_id)
  end

  @doc """
  List all sync operations.
  """
  @spec list_history(opts :: keyword()) :: {:ok, list()} | {:error, term()}
  def list_history(opts \\ []) do
    dir = Keyword.get(opts, :dir, ".aiad/.sync/history/")
    limit = Keyword.get(opts, :limit, 10)

    try do
      if File.dir?(dir) do
        files =
          File.ls!(dir)
          |> Enum.filter(fn f -> String.ends_with?(f, ".json") end)
          |> Enum.sort(:desc)
          |> Enum.take(limit)

        histories =
          Enum.map(files, fn file ->
            filepath = Path.join(dir, file)

            case File.read(filepath) do
              {:ok, content} ->
                case AIAD.JSON.decode(content) do
                  {:ok, data} -> data
                  _ -> nil
                end

              _ ->
                nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        {:ok, histories}
      else
        {:ok, []}
      end
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  # Private helper functions

  @doc false
  @spec load_sync_history(sync_id :: String.t()) :: {:ok, map()} | {:error, term()}
  defp load_sync_history(sync_id) do
    history_dir = ".aiad/.sync/history/"
    history_file = Path.join(history_dir, "#{sync_id}.json")

    case File.read(history_file) do
      {:ok, content} ->
        case AIAD.JSON.decode(content) do
          {:ok, data} -> {:ok, data}
          {:error, reason} -> {:error, "Failed to parse history: #{reason}"}
        end

      {:error, :enoent} ->
        {:error, "Sync history not found: #{sync_id}"}

      {:error, reason} ->
        {:error, "Failed to read history file: #{reason}"}
    end
  end

  # Private functions

  defp generate_sync_id do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(":", "-")
    "sync-#{timestamp}"
  end

  defp save_sync_history(entry) do
    dir = ".aiad/.sync/history/"
    File.mkdir_p!(dir)

    filename = "#{entry.sync_id}.json"
    filepath = Path.join(dir, filename)

    content = AIAD.JSON.encode!(entry)
    File.write!(filepath, content)

    {:ok, filepath}
  end

  defp load_previous_state do
    filepath = ".aiad/.sync/state/last_aiad_state.json"

    if File.exists?(filepath) do
      content = File.read!(filepath)

      case AIAD.JSON.decode(content) do
        {:ok, data} -> {:ok, data}
        error -> error
      end
    else
      # No previous state, return empty
      {:ok, %{"agents" => %{}}}
    end
  end

  defp save_current_state(context) do
    dir = ".aiad/.sync/state/"
    File.mkdir_p!(dir)

    filepath = Path.join(dir, "last_aiad_state.json")
    content = AIAD.JSON.encode!(context)
    File.write!(filepath, content)

    :ok
  end

  defp ensure_integer(nil), do: 0
  defp ensure_integer(n) when is_integer(n), do: n

  defp ensure_integer(n) when is_binary(n) do
    case Integer.parse(n) do
      {int, ""} -> int
      _ -> 0
    end
  end

  defp ensure_integer(_), do: 0
end

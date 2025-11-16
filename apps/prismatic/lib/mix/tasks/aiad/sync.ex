defmodule Mix.Tasks.Aiad.Sync do
  @moduledoc """
  Bidirectional synchronization between AIAD Registry and Claude Code infrastructure.

  Implements complete bidirectional sync with conflict resolution, change detection,
  and cross-tool integration for 192 agents and 52+ commands.

  ## Features

  - **Bidirectional Sync**: AIAD ↔ Claude Code registry
  - **Conflict Resolution**: Three-way merge with auto/manual resolution
  - **Change Detection**: Incremental sync with change tracking
  - **Cross-Tool Integration**: Claude Code, Zed, Aide adapters
  - **Version Control**: Git integration with hooks
  - **Rollback Support**: Transaction-based with automatic rollback

  ## Usage

      # Full bidirectional sync (AIAD → Registry)
      mix aiad.sync

      # Sync with dry-run preview
      mix aiad.sync --dry-run

      # Sync specific direction
      mix aiad.sync --from aiad --to .claude/AGENT_REGISTRY.md

      # Sync with conflict resolution strategy
      mix aiad.sync --strategy aiad-wins
      mix aiad.sync --strategy registry-wins
      mix aiad.sync --strategy manual

      # Sync with validation
      mix aiad.sync --validate

      # List sync history
      mix aiad.sync --history

      # Rollback to previous state
      mix aiad.sync --rollback sync-2025-11-16T10-00-00Z

      # Verify sync integrity
      mix aiad.sync --verify sync-2025-11-16T10-00-00Z

  ## Options

  - `--from` - Source (aiad, registry) [default: aiad]
  - `--to` - Target path [default: .claude/AGENT_REGISTRY.md]
  - `--strategy` - Conflict resolution (aiad-wins, registry-wins, manual) [default: aiad-wins]
  - `--dry-run` - Preview changes without writing
  - `--validate` - Validate sync state before syncing
  - `--backup` - Create backup before syncing [default: true]
  - `--history` - Show sync history
  - `--rollback ID` - Rollback to previous sync state
  - `--verify ID` - Verify sync integrity
  - `--stats` - Show detailed statistics
  - `--json` - Output JSON format

  ## Examples

      # Standard workflow
      mix aiad.sync --validate --stats

      # Preview changes before syncing
      mix aiad.sync --dry-run --stats

      # Sync with manual conflict resolution
      mix aiad.sync --strategy manual

      # View sync history
      mix aiad.sync --history --limit 10

      # Rollback failed sync
      mix aiad.sync --rollback sync-2025-11-16T10-00-00Z

  ## Exit Codes

  - 0: Success
  - 1: Sync failed
  - 2: Validation failed
  - 3: Conflict resolution required
  - 4: Rollback failed
  """

  use Mix.Task

  @shortdoc "Bidirectional sync between AIAD and Claude Code registry"

  @requirements ["app.config"]

  # Add AIAD lib to code path
  Code.prepend_path(Path.join([File.cwd!(), ".aiad", "lib"]))

  # Require AIAD modules
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "json.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "parser.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "extractor.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "builder.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "detection.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bootstrap.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "adapters.ex"]))

  # Bridge modules
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bridge", "parser.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bridge", "merger.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bridge", "exporter.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bridge", "validator.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bridge", "change_detector.ex"]))
  Code.require_file(Path.join([File.cwd!(), ".aiad", "lib", "bridge", "sync.ex"]))

  alias AIAD.Bridge.Sync

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          from: :string,
          to: :string,
          strategy: :string,
          dry_run: :boolean,
          validate: :boolean,
          backup: :boolean,
          history: :boolean,
          rollback: :string,
          verify: :string,
          stats: :boolean,
          json: :boolean,
          limit: :integer
        ],
        aliases: [
          f: :from,
          t: :to,
          s: :strategy,
          d: :dry_run,
          v: :validate,
          h: :history
        ]
      )

    start_time = System.monotonic_time(:millisecond)

    result =
      cond do
        Keyword.has_key?(opts, :history) ->
          show_history(opts)

        Keyword.has_key?(opts, :rollback) ->
          rollback_sync(opts)

        Keyword.has_key?(opts, :verify) ->
          verify_sync(opts)

        true ->
          perform_sync(opts)
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, output} ->
        if Keyword.get(opts, :json, false) do
          output_json(output, duration)
        else
          output_text(output, duration, opts)
        end

        exit({:shutdown, 0})

      {:error, reason} ->
        Mix.shell().error("\n❌ Sync failed: #{reason}")
        exit({:shutdown, 1})
    end
  end

  # Perform bidirectional sync
  defp perform_sync(opts) do
    from = Keyword.get(opts, :from, "aiad") |> String.to_atom()
    to = Keyword.get(opts, :to, ".claude/AGENT_REGISTRY.md")
    strategy_str = Keyword.get(opts, :strategy, "aiad-wins")
    strategy = normalize_strategy(strategy_str)
    dry_run = Keyword.get(opts, :dry_run, false)
    validate_first = Keyword.get(opts, :validate, true)
    backup = Keyword.get(opts, :backup, true)

    Mix.shell().info("\n=== AIAD Bidirectional Sync ===")
    Mix.shell().info("From: #{from}")
    Mix.shell().info("To: #{to}")
    Mix.shell().info("Strategy: #{strategy}")
    Mix.shell().info("Mode: #{if dry_run, do: "DRY RUN", else: "LIVE"}")
    Mix.shell().info("")

    sync_opts = [
      from: from,
      to: to,
      strategy: strategy,
      dry_run: dry_run,
      validate_first: validate_first,
      backup: backup,
      save_history: not dry_run,
      base_path: ".aiad"
    ]

    case Sync.sync(sync_opts) do
      {:ok, result} ->
        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Show sync history
  defp show_history(opts) do
    limit = Keyword.get(opts, :limit, 10)

    Mix.shell().info("\n=== AIAD Sync History ===")
    Mix.shell().info("Limit: #{limit}")
    Mix.shell().info("")

    case Sync.list_history(limit: limit) do
      {:ok, histories} ->
        if histories == [] do
          Mix.shell().info("No sync history found.")
          {:ok, %{histories: []}}
        else
          Enum.each(histories, &print_history_entry/1)
          {:ok, %{histories: histories}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Rollback to previous sync state
  defp rollback_sync(opts) do
    sync_id = Keyword.fetch!(opts, :rollback)

    Mix.shell().info("\n=== AIAD Sync Rollback ===")
    Mix.shell().info("Sync ID: #{sync_id}")
    Mix.shell().info("")

    case Sync.rollback(sync_id) do
      {:ok, :rolled_back} ->
        Mix.shell().info("✅ Rollback successful")
        {:ok, %{sync_id: sync_id, status: :rolled_back}}

      {:error, reason} ->
        {:error, "Rollback failed: #{reason}"}
    end
  end

  # Verify sync integrity
  defp verify_sync(opts) do
    sync_id = Keyword.fetch!(opts, :verify)

    Mix.shell().info("\n=== AIAD Sync Verification ===")
    Mix.shell().info("Sync ID: #{sync_id}")
    Mix.shell().info("")

    case Sync.verify(sync_id) do
      {:ok, :verified} ->
        Mix.shell().info("✅ Verification successful")
        {:ok, %{sync_id: sync_id, status: :verified}}

      {:error, reason} ->
        {:error, "Verification failed: #{reason}"}
    end
  end

  # Output results as JSON
  defp output_json(result, duration) do
    output =
      result
      |> Map.put(:duration_ms, duration)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.to_iso8601())

    IO.puts(AIAD.JSON.encode!(output))
  end

  # Output results as text
  defp output_text(result, duration, opts) do
    show_stats = Keyword.get(opts, :stats, false)

    Mix.shell().info("\n=== Sync Results ===")

    if Map.has_key?(result, :dry_run) and result.dry_run do
      Mix.shell().info("Mode: DRY RUN (no changes written)")
    end

    if Map.has_key?(result, :changes) do
      changes = result.changes
      Mix.shell().info("\nChanges:")
      Mix.shell().info("  Added: #{changes.added}")
      Mix.shell().info("  Modified: #{changes.modified}")
      Mix.shell().info("  Removed: #{changes.removed}")
      Mix.shell().info("  Unchanged: #{changes.unchanged}")
    end

    if Map.has_key?(result, :validation) do
      validation = result.validation

      if is_map(validation) do
        Mix.shell().info("\nValidation:")
        Mix.shell().info("  Status: #{validation.status}")
      end
    end

    if Map.has_key?(result, :write_info) and not result[:dry_run] do
      write_info = result.write_info
      Mix.shell().info("\nFiles Updated:")
      Mix.shell().info("  Registry: #{write_info.updated}")

      if write_info.backup do
        Mix.shell().info("  Backup: #{write_info.backup}")
      end
    end

    if show_stats and Map.has_key?(result, :sync_id) do
      Mix.shell().info("\nSync Details:")
      Mix.shell().info("  Sync ID: #{result.sync_id}")
      Mix.shell().info("  Timestamp: #{result.timestamp}")
    end

    Mix.shell().info("\nDuration: #{duration}ms")
    Mix.shell().info("\n✅ Sync completed successfully")
  end

  # Print single history entry
  defp print_history_entry(history) do
    sync_id = Map.get(history, "sync_id", "unknown")
    timestamp = Map.get(history, "timestamp", "unknown")
    direction = Map.get(history, "direction", "unknown")

    changes = Map.get(history, "changes", %{})
    added = Map.get(changes, "added", 0)
    modified = Map.get(changes, "modified", 0)
    removed = Map.get(changes, "removed", 0)

    Mix.shell().info("#{sync_id}")
    Mix.shell().info("  Time: #{timestamp}")
    Mix.shell().info("  Direction: #{direction}")
    Mix.shell().info("  Changes: +#{added} ~#{modified} -#{removed}")
    Mix.shell().info("")
  end

  # Normalize strategy string to atom
  defp normalize_strategy("aiad-wins"), do: :aiad_wins
  defp normalize_strategy("aiad_wins"), do: :aiad_wins
  defp normalize_strategy("registry-wins"), do: :registry_wins
  defp normalize_strategy("registry_wins"), do: :registry_wins
  defp normalize_strategy("manual"), do: :manual
  defp normalize_strategy(_), do: :aiad_wins
end

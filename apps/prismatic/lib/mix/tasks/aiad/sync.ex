defmodule Mix.Tasks.Aiad.Sync do
  @moduledoc """
  Synchronize AIAD agents to AGENT_REGISTRY.md with comprehensive change tracking.

  Supports bidirectional synchronization:
  - AIAD → Registry (default): Export AIAD agents to AGENT_REGISTRY.md
  - Registry → AIAD (write-back): Update .agent.md files from registry changes

  ## Usage

      mix aiad.sync                    # Full sync with backup and validation
      mix aiad.sync --dry-run          # Preview changes
      mix aiad.sync --write-back       # Write registry changes back to .agent.md
      mix aiad.sync --list-history     # Show sync history
      mix aiad.sync --rollback <id>    # Rollback previous sync
      mix aiad.sync --verify <id>      # Verify sync integrity

  ## Options

    * `--to PATH` - Target registry path (default: .claude/AGENT_REGISTRY.md)
    * `--dry-run` - Preview changes without writing files
    * `--write-back` - Write registry changes back to .agent.md files
    * `--no-backup` - Skip backup creation (DANGEROUS)
    * `--no-validate` - Skip pre-sync validation (DANGEROUS)
    * `--rollback SYNC_ID` - Rollback to previous sync state
    * `--verify SYNC_ID` - Verify sync integrity
    * `--list-history` - List all sync operations
    * `--limit N` - Limit history results (default: 10)
    * `--verbose` - Detailed output

  Leverages AIAD.Bridge.Sync infrastructure (~4,400 LOC) + WriteBackEngine (~400 LOC).
  """

  use Mix.Task
  require Logger

  @shortdoc "Synchronize AIAD agents to AGENT_REGISTRY.md"
  @default_target ".claude/AGENT_REGISTRY.md"
  @default_base_path ".aiad"
  @default_history_limit 10

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          to: :string,
          dry_run: :boolean,
          write_back: :boolean,
          backup: :boolean,
          validate: :boolean,
          rollback: :string,
          verify: :string,
          list_history: :boolean,
          limit: :integer,
          verbose: :boolean
        ]
      )

    cond do
      opts[:list_history] -> list_history(opts)
      opts[:rollback] -> perform_rollback(opts[:rollback], opts)
      opts[:verify] -> verify_sync(opts[:verify], opts)
      opts[:write_back] -> perform_write_back(opts)
      true -> perform_sync(opts)
    end
  rescue
    e ->
      Mix.shell().error("\n❌ Fatal error: #{Exception.message(e)}\n")
      Mix.shell().error("Stacktrace:\n#{Exception.format_stacktrace(__STACKTRACE__)}\n")
      System.halt(2)
  end

  defp perform_sync(opts) do
    config = build_config(opts)
    if config.verbose, do: display_config(config)

    if not config.dry_run do
      Mix.shell().info("\n🔄 Starting AIAD Sync...")
      Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
    end

    case AIAD.Bridge.Sync.sync(
           from: :aiad,
           to: config.target_path,
           strategy: :aiad_wins,
           dry_run: config.dry_run,
           backup: config.auto_backup,
           validate_first: config.auto_validate,
           save_history: not config.dry_run,
           base_path: config.base_path
         ) do
      {:ok, result} ->
        display_result(result, config)
        if config.dry_run do
          Mix.shell().info("\n✅ Dry-run complete. No files modified.\n")
        else
          Mix.shell().info("\n✅ Sync complete successfully.\n")
        end
        :ok

      {:error, reason} ->
        Mix.shell().error("\n❌ Sync failed: #{inspect(reason)}\n")
        System.halt(2)
    end
  end

  defp perform_rollback(sync_id, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    Mix.shell().info("\n🔙 Rolling back sync: #{sync_id}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    case AIAD.Bridge.Sync.rollback(sync_id) do
      {:ok, :rolled_back} ->
        Mix.shell().info("✅ Rollback successful\n")
        if verbose do
          Mix.shell().info("Registry restored from backup.")
          Mix.shell().info("Previous sync #{sync_id} has been reversed.\n")
        end
        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Rollback failed: #{inspect(reason)}\n")
        System.halt(3)
    end
  end

  defp verify_sync(sync_id, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    Mix.shell().info("\n🔍 Verifying sync: #{sync_id}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    case AIAD.Bridge.Sync.verify(sync_id) do
      {:ok, :verified} ->
        Mix.shell().info("✅ Sync verified successfully\n")
        if verbose do
          Mix.shell().info("Registry state matches expected sync result.")
          Mix.shell().info("All agent counts and checksums valid.\n")
        end
        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Verification failed: #{inspect(reason)}\n")
        System.halt(4)
    end
  end

  defp list_history(opts) do
    limit = Keyword.get(opts, :limit, @default_history_limit)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\n📜 Sync History (last #{limit} operations)")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    case AIAD.Bridge.Sync.list_history(limit: limit) do
      {:ok, histories} when is_list(histories) and length(histories) > 0 ->
        Enum.each(histories, fn history ->
          display_history_entry(history, verbose)
        end)
        Mix.shell().info("\nTotal: #{length(histories)} sync operation(s)\n")
        :ok

      {:ok, []} ->
        Mix.shell().info("No sync history found.\n")
        :ok

      {:error, reason} ->
        Mix.shell().error("❌ Failed to load history: #{inspect(reason)}\n")
        System.halt(1)
    end
  end

  defp display_config(config) do
    Mix.shell().info("\n⚙️  Sync Configuration")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Base path:     #{config.base_path}")
    Mix.shell().info("Target path:   #{config.target_path}")
    Mix.shell().info("Strategy:      #{config.strategy}")
    Mix.shell().info("Dry-run:       #{config.dry_run}")
    Mix.shell().info("Auto-backup:   #{config.auto_backup}")
    Mix.shell().info("Auto-validate: #{config.auto_validate}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  end

  defp display_result(result, _config) do
    changes = result.changes
    Mix.shell().info("📊 Sync Summary")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Sync ID:       #{result.sync_id}")
    Mix.shell().info("Timestamp:     #{format_timestamp(result.timestamp)}")
    Mix.shell().info("Mode:          #{if result.dry_run, do: "DRY-RUN", else: "LIVE"}")
    Mix.shell().info("")
    Mix.shell().info("Changes Detected:")
    Mix.shell().info("  ✓ Added:     #{changes.added} agent(s)")
    Mix.shell().info("  ✓ Removed:   #{changes.removed} agent(s)")
    Mix.shell().info("  ✓ Modified:  #{changes.modified} agent(s)")
    Mix.shell().info("  ✓ Unchanged: #{changes.unchanged} agent(s)")
    Mix.shell().info("")

    total_changes = changes.added + changes.removed + changes.modified
    status_icon =
      cond do
        total_changes == 0 -> "⚪"
        total_changes < 10 -> "🟢"
        total_changes < 50 -> "🟡"
        true -> "🔴"
      end

    Mix.shell().info("Total Changes: #{status_icon} #{total_changes}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    if result.dry_run do
      Mix.shell().info("\n💡 This was a dry-run. Run without --dry-run to apply changes.")
    end
  end

  defp display_history_entry(history, _verbose) do
    sync_id = get_in(history, ["sync_id"]) || "unknown"
    timestamp = get_in(history, ["timestamp"]) || "unknown"
    changes = get_in(history, ["changes"]) || %{}
    added = get_in(changes, ["added"]) || 0
    removed = get_in(changes, ["removed"]) || 0
    modified = get_in(changes, ["modified"]) || 0

    Mix.shell().info("Sync ID: #{sync_id}")
    Mix.shell().info("  Timestamp: #{timestamp}")
    Mix.shell().info("  Changes: +#{added} -#{removed} ~#{modified}\n")
  end

  defp build_config(opts) do
    %{
      base_path: Keyword.get(opts, :base_path, @default_base_path),
      target_path: Keyword.get(opts, :to, @default_target),
      strategy: :aiad_wins,
      dry_run: Keyword.get(opts, :dry_run, false),
      auto_backup: Keyword.get(opts, :backup, true),
      auto_validate: Keyword.get(opts, :validate, true),
      verbose: Keyword.get(opts, :verbose, false)
    }
  end

  defp perform_write_back(opts) do
    config = build_config(opts)
    verbose = config.verbose
    dry_run = config.dry_run

    Mix.shell().info("\n🔄 Starting Write-Back: Registry → AIAD")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    # Step 1: Parse registry
    if verbose, do: Mix.shell().info("📖 Parsing AGENT_REGISTRY.md...")

    case AIAD.Bridge.RegistryParser.parse_registry(config.target_path) do
      {:ok, registry_agents} ->
        if verbose do
          Mix.shell().info("  ✓ Parsed #{length(registry_agents)} agents from registry\n")
        end

        # Step 2: Load current AIAD state
        if verbose, do: Mix.shell().info("📦 Loading current AIAD state...")

        case AIAD.Loader.build_runtime_context(@default_base_path) do
          {:ok, aiad_context} ->
            aiad_agents = extract_aiad_agents(aiad_context)
            if verbose do
              Mix.shell().info("  ✓ Loaded #{length(aiad_agents)} agents from AIAD\n")
            end

            # Step 3: Detect changes
            if verbose, do: Mix.shell().info("🔍 Detecting changes...")

            case AIAD.Bridge.RegistryParser.detect_registry_changes(registry_agents, aiad_agents) do
              {:ok, changes} ->
                display_write_back_changes(changes, verbose)

                if changes.total_changes == 0 do
                  Mix.shell().info("\n✅ No changes detected. Registry and AIAD are in sync.\n")
                  :ok
                else
                  # Step 4: Write back changes
                  if dry_run do
                    Mix.shell().info("\n💡 Dry-run mode. No files will be modified.\n")
                    :ok
                  else
                    case confirm_write_back(changes) do
                      :yes ->
                        perform_write_back_operation(changes, config)

                      :no ->
                        Mix.shell().info("\n❌ Write-back cancelled by user.\n")
                        :ok
                    end
                  end
                end

              {:error, reason} ->
                Mix.shell().error("\n❌ Change detection failed: #{inspect(reason)}\n")
                System.halt(5)
            end

          {:error, reason} ->
            Mix.shell().error("\n❌ Failed to load AIAD state: #{inspect(reason)}\n")
            System.halt(6)
        end

      {:error, reason} ->
        Mix.shell().error("\n❌ Failed to parse registry: #{inspect(reason)}\n")
        System.halt(7)
    end
  end

  defp extract_aiad_agents(aiad_context) do
    # Extract agents from AIAD runtime context
    agents = Map.get(aiad_context, :agents, [])

    # Convert to list if map
    case agents do
      agents when is_map(agents) -> Map.values(agents)
      agents when is_list(agents) -> agents
      _ -> []
    end
  end

  defp display_write_back_changes(changes, verbose) do
    Mix.shell().info("\n📊 Change Summary")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Modified agents: #{length(changes.modified)}")
    Mix.shell().info("Unchanged agents: #{changes.unchanged}")
    Mix.shell().info("Total changes: #{changes.total_changes}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    if verbose && not Enum.empty?(changes.modified) do
      Mix.shell().info("Modified Agents:")
      Enum.each(changes.modified, fn change ->
        Mix.shell().info("  • #{change.agent_id}")
        if map_size(change.changes) > 0 do
          Enum.each(change.changes, fn {field, _} ->
            Mix.shell().info("    - #{field} updated")
          end)
        end
      end)
      Mix.shell().info("")
    end
  end

  defp confirm_write_back(changes) do
    Mix.shell().info("⚠️  This will modify #{length(changes.modified)} .agent.md files.")
    response = Mix.shell().prompt("Continue? [y/N]")
    trimmed = String.trim(response) |> String.downcase()

    if trimmed in ["y", "yes"] do
      :yes
    else
      :no
    end
  end

  defp perform_write_back_operation(changes, config) do
    Mix.shell().info("\n🚀 Writing back changes...")

    case AIAD.Bridge.WriteBackEngine.write_back_changes(changes,
      base_path: @default_base_path,
      backup: config.auto_backup,
      validate: config.auto_validate
    ) do
      {:ok, results} ->
        Mix.shell().info("\n✅ Write-back complete!")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("Files updated: #{length(results)}")

        if config.verbose do
          Mix.shell().info("\nUpdated files:")
          Enum.each(results, fn result ->
            Mix.shell().info("  ✓ #{result.agent_path} (#{result.changes_applied} changes)")
          end)
        end

        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
        :ok

      {:error, {:partial_failure, failures}} ->
        Mix.shell().error("\n⚠️  Partial failure during write-back")
        Mix.shell().error("Failed operations:")
        Enum.each(failures, fn {:error, reason} ->
          Mix.shell().error("  ✗ #{inspect(reason)}")
        end)
        System.halt(8)

      {:error, reason} ->
        Mix.shell().error("\n❌ Write-back failed: #{inspect(reason)}\n")
        System.halt(9)
    end
  end

  defp format_timestamp(timestamp) when is_struct(timestamp, DateTime), do: DateTime.to_iso8601(timestamp)
  defp format_timestamp(timestamp) when is_binary(timestamp), do: timestamp
  defp format_timestamp(_), do: "unknown"
end

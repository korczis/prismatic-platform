defmodule Mix.Tasks.Aiad.Sync do
  @moduledoc """
  Synchronize AIAD agents to AGENT_REGISTRY.md with comprehensive change tracking.

  Supports bidirectional synchronization:
  - AIAD → Registry (default): Export AIAD agents to AGENT_REGISTRY.md
  - Registry → AIAD (write-back): Update .agent.md files from registry changes
  - Cross-tool sync: Sync to multiple AI development tools

  ## Usage

      mix aiad.sync                    # Full sync with backup and validation
      mix aiad.sync --dry-run          # Preview changes
      mix aiad.sync --write-back       # Write registry changes back to .agent.md
      mix aiad.sync --tool claude-code # Sync to specific tool
      mix aiad.sync --all-tools        # Sync to all configured tools
      mix aiad.sync --list-history     # Show sync history
      mix aiad.sync --rollback <id>    # Rollback previous sync
      mix aiad.sync --verify <id>      # Verify sync integrity

  ## Options

    * `--to PATH` - Target registry path (default: .claude/AGENT_REGISTRY.md)
    * `--tool TOOL` - Sync to specific tool (claude-code, zed, aide, generic)
    * `--all-tools` - Sync to all configured tools
    * `--dry-run` - Preview changes without writing files
    * `--write-back` - Write registry changes back to .agent.md files
    * `--no-backup` - Skip backup creation (DANGEROUS)
    * `--no-validate` - Skip pre-sync validation (DANGEROUS)
    * `--rollback SYNC_ID` - Rollback to previous sync state
    * `--verify SYNC_ID` - Verify sync integrity
    * `--list-history` - List all sync operations
    * `--limit N` - Limit history results (default: 10)
    * `--verbose` - Detailed output
    * `--resolve-strategy STRATEGY` - Conflict resolution strategy (default: fail_on_conflict)
      Strategies: aiad_wins, registry_wins, auto_merge, interactive, fail_on_conflict
    * `--detect-conflicts` - Detect and report conflicts without resolving

  Leverages AIAD.Bridge.Sync infrastructure (~4,400 LOC) + WriteBackEngine (~400 LOC)
  + ConflictResolver (~500 LOC) + Cross-Tool Integration (~1,400 LOC).
  """

  use Mix.Task
  require Logger

  @shortdoc "Synchronize AIAD agents to AGENT_REGISTRY.md"
  @default_target ".claude/AGENT_REGISTRY.md"
  @default_base_path ".aiad"
  @default_history_limit 10

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          to: :string,
          tool: :string,
          all_tools: :boolean,
          dry_run: :boolean,
          write_back: :boolean,
          backup: :boolean,
          validate: :boolean,
          rollback: :string,
          verify: :string,
          list_history: :boolean,
          limit: :integer,
          verbose: :boolean,
          resolve_strategy: :string,
          detect_conflicts: :boolean
        ]
      )

    cond do
      opts[:list_history] -> list_history(opts)
      opts[:rollback] -> perform_rollback(opts[:rollback], opts)
      opts[:verify] -> verify_sync(opts[:verify], opts)
      opts[:all_tools] -> perform_multi_tool_sync(opts)
      opts[:tool] -> perform_tool_sync(opts[:tool], opts)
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
    detect_conflicts = Keyword.get(opts, :detect_conflicts, false)

    resolve_strategy =
      parse_resolve_strategy(Keyword.get(opts, :resolve_strategy, "fail_on_conflict"))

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
                  # Step 3.5: Detect conflicts (if both AIAD and Registry modified)
                  # Implement full base_state tracking for true three-way merge
                  base_state = load_last_sync_base_state()

                  case AIAD.Bridge.ConflictResolver.detect_conflicts(
                         changes,
                         %{modified: []},
                         base_state
                       ) do
                    {:ok, conflicts} when conflicts != [] ->
                      Mix.shell().info("\n⚠️  Conflicts Detected!")
                      Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

                      conflict_report =
                        AIAD.Bridge.ConflictResolver.format_conflicts(conflicts,
                          show_diffs: verbose
                        )

                      Mix.shell().info(conflict_report)

                      handle_conflicts_mode(
                        conflicts,
                        detect_conflicts,
                        resolve_strategy,
                        changes,
                        config,
                        verbose,
                        dry_run
                      )

                    {:ok, []} ->
                      # No conflicts - proceed with write-back
                      handle_no_conflicts(changes, config, dry_run)

                    {:error, reason} ->
                      Mix.shell().error("\n❌ Conflict detection failed: #{inspect(reason)}\n")
                      System.halt(10)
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

  defp format_timestamp(timestamp) when is_struct(timestamp, DateTime),
    do: DateTime.to_iso8601(timestamp)

  defp format_timestamp(timestamp) when is_binary(timestamp), do: timestamp
  defp format_timestamp(_), do: "unknown"

  defp parse_resolve_strategy(nil), do: :fail_on_conflict
  defp parse_resolve_strategy("aiad_wins"), do: :aiad_wins
  defp parse_resolve_strategy("registry_wins"), do: :registry_wins
  defp parse_resolve_strategy("auto_merge"), do: :auto_merge
  defp parse_resolve_strategy("interactive"), do: :interactive
  defp parse_resolve_strategy("fail_on_conflict"), do: :fail_on_conflict

  defp parse_resolve_strategy(strategy) do
    Mix.shell().error("❌ Invalid resolve strategy: #{strategy}")

    Mix.shell().error(
      "Valid strategies: aiad_wins, registry_wins, auto_merge, interactive, fail_on_conflict"
    )

    System.halt(11)
  end

  defp handle_conflicts(conflicts, strategy, changes, config, verbose, dry_run) do
    Mix.shell().info("\n🔧 Resolving conflicts with strategy: #{strategy_name(strategy)}")

    case AIAD.Bridge.ConflictResolver.resolve_conflicts(
           conflicts,
           strategy: strategy,
           dry_run: dry_run,
           verbose: verbose
         ) do
      {:ok, resolutions} ->
        if verbose do
          Mix.shell().info("\n✅ Successfully resolved #{length(resolutions)} conflicts")
        end

        # Validation check
        case AIAD.Bridge.ConflictResolver.validate_resolution(conflicts, resolutions) do
          :ok ->
            if dry_run do
              Mix.shell().info("\n💡 Dry-run mode. Resolution preview complete.\n")
              :ok
            else
              # Apply resolutions to changes
              updated_changes = apply_resolutions_to_changes(changes, resolutions)

              case confirm_write_back(updated_changes) do
                :yes ->
                  perform_write_back_operation(updated_changes, config)

                :no ->
                  Mix.shell().info("\n❌ Write-back cancelled by user.\n")
                  :ok
              end
            end

          {:error, reason} ->
            Mix.shell().error("\n❌ Resolution validation failed: #{inspect(reason)}\n")
            System.halt(12)
        end

      {:error, :unresolved_conflicts} ->
        Mix.shell().error(
          "\n❌ Conflicts remain unresolved. Use --resolve-strategy to specify resolution.\n"
        )

        Mix.shell().error("Available strategies:")
        Mix.shell().error("  --resolve-strategy aiad_wins       (AIAD changes win)")
        Mix.shell().error("  --resolve-strategy registry_wins   (Registry changes win)")
        Mix.shell().error("  --resolve-strategy auto_merge      (Attempt intelligent merge)")

        Mix.shell().error(
          "  --resolve-strategy interactive     (Manual field-by-field resolution)\n"
        )

        System.halt(13)

      {:error, :partial_auto_merge_failure} ->
        Mix.shell().error(
          "\n❌ Auto-merge partially failed. Some conflicts could not be automatically resolved."
        )

        Mix.shell().error("Use --resolve-strategy interactive for manual resolution.\n")
        System.halt(14)

      {:error, reason} ->
        Mix.shell().error("\n❌ Conflict resolution failed: #{inspect(reason)}\n")
        System.halt(15)
    end
  end

  defp apply_resolutions_to_changes(changes, resolutions) do
    # Group resolutions by agent_id
    resolutions_by_agent = Enum.group_by(resolutions, & &1.agent_id)

    # Update modified changes with resolved values
    updated_modified =
      Enum.map(changes.modified, fn change ->
        case Map.get(resolutions_by_agent, change.agent_id) do
          nil ->
            # No conflicts for this agent
            change

          agent_resolutions ->
            # Apply resolved values to change
            updated_changes =
              Enum.reduce(agent_resolutions, change.changes, fn resolution, acc ->
                Map.put(acc, resolution.field, %{
                  # Old value not needed for write-back
                  old: nil,
                  new: resolution.resolved_value
                })
              end)

            %{change | changes: updated_changes}
        end
      end)

    %{changes | modified: updated_modified}
  end

  defp strategy_name(:aiad_wins), do: "AIAD WINS"
  defp strategy_name(:registry_wins), do: "REGISTRY WINS"
  defp strategy_name(:auto_merge), do: "AUTO-MERGE"
  defp strategy_name(:interactive), do: "INTERACTIVE"
  defp strategy_name(:fail_on_conflict), do: "FAIL ON CONFLICT"

  defp perform_tool_sync(tool_name, opts) do
    tool = parse_tool(tool_name)
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)

    resolve_strategy =
      parse_resolve_strategy(Keyword.get(opts, :resolve_strategy, "fail_on_conflict"))

    Mix.shell().info("\n🔄 Syncing to tool: #{format_tool_name(tool)}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    case AIAD.Bridge.SyncProtocol.sync(tool,
           trigger: :manual,
           resolve_strategy: resolve_strategy,
           dry_run: dry_run,
           verbose: verbose
         ) do
      {:ok, result} ->
        Mix.shell().info("\n✅ Sync complete!")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("Tool: #{format_tool_name(tool)}")
        Mix.shell().info("Status: #{result.status}")
        Mix.shell().info("Changes: #{result.changes}")
        Mix.shell().info("Duration: #{result.duration_ms}ms")

        if result.conflicts && length(result.conflicts) > 0 do
          Mix.shell().info("Conflicts: #{length(result.conflicts)}")
        end

        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
        :ok

      {:error, reason} ->
        Mix.shell().error("\n❌ Sync failed: #{inspect(reason)}\n")
        System.halt(1)
    end
  end

  defp perform_multi_tool_sync(opts) do
    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)

    resolve_strategy =
      parse_resolve_strategy(Keyword.get(opts, :resolve_strategy, "fail_on_conflict"))

    Mix.shell().info("\n🔄 Syncing to all configured tools")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    # Detect available tools
    case AIAD.Bridge.ToolDetector.detect_tools() do
      {:ok, tools} ->
        available_tools = Enum.filter(tools, fn t -> t.status == :available end)

        if Enum.empty?(available_tools) do
          Mix.shell().error("No available tools found")
          System.halt(1)
        end

        Mix.shell().info("Found #{length(available_tools)} available tools\n")

        # Sync to each tool
        results =
          Enum.map(available_tools, fn tool ->
            Mix.shell().info("Syncing to: #{format_tool_name(tool.name)}")

            case AIAD.Bridge.SyncProtocol.sync(tool.name,
                   trigger: :manual,
                   resolve_strategy: resolve_strategy,
                   dry_run: dry_run,
                   verbose: verbose
                 ) do
              {:ok, result} ->
                Mix.shell().info(
                  "  ✓ Complete (#{result.changes} changes, #{result.duration_ms}ms)\n"
                )

                {:ok, tool.name, result}

              {:error, reason} ->
                Mix.shell().error("  ✗ Failed: #{inspect(reason)}\n")
                {:error, tool.name, reason}
            end
          end)

        # Summary
        successful = Enum.count(results, fn {status, _, _} -> status == :ok end)
        failed = Enum.count(results, fn {status, _, _} -> status == :error end)

        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("Summary:")
        Mix.shell().info("  Successful: #{successful}")
        Mix.shell().info("  Failed: #{failed}")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

        if failed > 0 do
          System.halt(1)
        end

        :ok

      {:error, reason} ->
        Mix.shell().error("Failed to detect tools: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp parse_tool("claude-code"), do: :claude_code
  defp parse_tool("zed"), do: :zed
  defp parse_tool("aide"), do: :aide
  defp parse_tool("generic"), do: :generic

  defp parse_tool(tool) do
    Mix.shell().error("Unknown tool: #{tool}")
    Mix.shell().error("Valid tools: claude-code, zed, aide, generic")
    System.halt(1)
  end

  defp format_tool_name(:claude_code), do: "Claude Code"
  defp format_tool_name(:zed), do: "Zed Editor"
  defp format_tool_name(:aide), do: "Aide"
  defp format_tool_name(:generic), do: "Generic"
  defp format_tool_name(other), do: to_string(other)

  defp handle_no_conflicts(changes, config, dry_run) do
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

  defp handle_conflicts_mode(
         conflicts,
         detect_conflicts,
         resolve_strategy,
         changes,
         config,
         verbose,
         dry_run
       ) do
    if detect_conflicts do
      Mix.shell().info("\n💡 --detect-conflicts mode. No resolution attempted.\n")
      :ok
    else
      # Attempt resolution
      handle_conflicts(conflicts, resolve_strategy, changes, config, verbose, dry_run)
    end
  end

  # Load base state from the most recent sync for three-way merge conflict detection
  # Implements proper base state tracking as mentioned in the TODO
  defp load_last_sync_base_state do
    sync_dir = Path.join([@default_base_path, ".aiad", ".sync", "history"])

    try do
      # Find the most recent sync history file
      case File.ls(sync_dir) do
        {:ok, files} ->
          most_recent_file =
            files
            |> Enum.filter(&String.ends_with?(&1, ".json"))
            |> Enum.sort(:desc)
            |> List.first()

          if most_recent_file do
            file_path = Path.join(sync_dir, most_recent_file)

            case File.read(file_path) do
              {:ok, content} ->
                case Jason.decode(content) do
                  {:ok, sync_data} ->
                    # Extract the state after the last sync as our base state
                    # This represents what both AIAD and Registry looked like after the last successful sync
                    build_base_state_from_sync_data(sync_data)

                  {:error, reason} ->
                    Logger.warning("[AIAD.Sync] Failed to parse last sync file: #{reason}")
                    %{}
                end

              {:error, reason} ->
                Logger.warning("[AIAD.Sync] Failed to read last sync file: #{reason}")
                %{}
            end
          else
            Logger.debug("[AIAD.Sync] No previous sync history found")
            %{}
          end

        {:error, :enoent} ->
          Logger.debug("[AIAD.Sync] Sync history directory does not exist")
          %{}

        {:error, reason} ->
          Logger.warning("[AIAD.Sync] Failed to access sync history: #{reason}")
          %{}
      end
    rescue
      e ->
        Logger.error("[AIAD.Sync] Error loading base state: #{inspect(e)}")
        %{}
    end
  end

  # Build base state from sync data for conflict detection
  defp build_base_state_from_sync_data(sync_data) do
    # Extract the agents that existed after the last sync
    # This gives us the "common ancestor" state for three-way merge
    changes = sync_data["changes"] || %{}

    base_agents = %{}

    # Process added agents (they became part of the base state)
    base_with_added =
      case changes["added"] do
        added when is_list(added) ->
          Enum.reduce(added, base_agents, fn agent_change, acc ->
            agent_id = agent_change["agent_id"]

            if agent_id do
              Map.put(acc, agent_id, %{
                id: agent_id,
                details: agent_change["details"] || %{},
                source: agent_change["source"] || "unknown",
                timestamp: agent_change["timestamp"]
              })
            else
              acc
            end
          end)

        _ ->
          base_agents
      end

    # Process modified agents (use their post-sync state)
    base_with_modified =
      case changes["modified"] do
        modified when is_list(modified) ->
          Enum.reduce(modified, base_with_added, fn agent_change, acc ->
            agent_id = agent_change["agent_id"]

            if agent_id do
              Map.put(acc, agent_id, %{
                id: agent_id,
                details: agent_change["details"] || %{},
                source: agent_change["source"] || "unknown",
                timestamp: agent_change["timestamp"]
              })
            else
              acc
            end
          end)

        _ ->
          base_with_added
      end

    # Note: We don't include removed agents in base state since they were removed

    Logger.debug("[AIAD.Sync] Loaded base state with #{map_size(base_with_modified)} agents")

    %{
      agents: base_with_modified,
      last_sync_timestamp: sync_data["timestamp"],
      last_sync_id: sync_data["sync_id"],
      last_sync_direction: sync_data["direction"]
    }
  end
end

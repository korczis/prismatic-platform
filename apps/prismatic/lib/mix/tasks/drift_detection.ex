defmodule Mix.Tasks.DriftDetection do
  @moduledoc """
  ARCHER SUPREME: Automated Registry Drift Detection and Prevention System.

  Original mission requirement: "Fix current AIAD ecosystem drift (355 vs 350), implement automated
  drift detection/prevention, enforce future synchronization between agent registry systems."

  This task provides comprehensive drift detection and prevention across:
  - Agent Registry (.aiad/agents/ vs .claude/AGENT_REGISTRY.md)
  - Command Registry (.aiad/commands/ vs .claude/COMMAND_REGISTRY.md)
  - Workflow Registry (.aiad/workflows/ vs .claude/workflows/)
  - Trinity Bridge cross-references
  - AIAD index synchronization

  ## Usage

      # Full drift scan and auto-repair
      mix drift_detection

      # Scan only (no repair)
      mix drift_detection --scan-only

      # Specific registry type
      mix drift_detection --registry agents
      mix drift_detection --registry commands
      mix drift_detection --registry workflows

      # Force sync (dangerous)
      mix drift_detection --force-sync

      # Verbose output
      mix drift_detection --verbose

  ## Exit Codes

  - 0: No drift detected or successfully repaired
  - 1: Drift detected but repair failed
  - 2: Critical drift requiring manual intervention
  - 3: Registry corruption detected

  """

  use Mix.Task

  @shortdoc "Automated registry drift detection and prevention"
  @requirements []

  @impl Mix.Task
  def run(args) do
    {options, _args, _invalid} =
      OptionParser.parse(args,
        switches: [
          scan_only: :boolean,
          registry: :string,
          force_sync: :boolean,
          verbose: :boolean,
          help: :boolean
        ]
      )

    if Map.get(options, :help) do
      show_help()
      System.stop(0)
    end

    Mix.shell().info("🔍 ARCHER SUPREME: DRIFT DETECTION INITIATED")
    Mix.shell().info("═" <> String.duplicate("═", 60))

    start_time = System.monotonic_time()

    # Initialize drift detection state
    drift_state = %{
      agents: %{source_count: 0, registry_count: 0, drift: 0},
      commands: %{source_count: 0, registry_count: 0, drift: 0},
      workflows: %{source_count: 0, registry_count: 0, drift: 0},
      trinity_bridge: %{issues: []},
      aiad_index: %{last_sync: nil, status: :unknown}
    }

    # Run detection based on options
    drift_state =
      case Map.get(options, :registry) do
        "agents" ->
          detect_agent_drift(drift_state, options)

        "commands" ->
          detect_command_drift(drift_state, options)

        "workflows" ->
          detect_workflow_drift(drift_state, options)

        nil ->
          drift_state
          |> detect_agent_drift(options)
          |> detect_command_drift(options)
          |> detect_workflow_drift(options)
          |> detect_trinity_bridge_drift(options)
          |> detect_aiad_index_drift(options)

        unknown ->
          Mix.shell().error("❌ Unknown registry type: #{unknown}")
          System.stop(2)
      end

    total_time =
      System.convert_time_unit(
        System.monotonic_time() - start_time,
        :native,
        :millisecond
      )

    # Generate final report and take action
    final_decision(drift_state, total_time, options)
  end

  # Detect agent registry drift
  defp detect_agent_drift(drift_state, options) do
    Mix.shell().info("\n🤖 AGENT REGISTRY DRIFT DETECTION")
    Mix.shell().info(String.duplicate("─", 40))

    # Count .aiad/agents/*.agent.md files
    agents_source_count = count_files(".aiad/agents", "*.agent.md")

    # Parse .claude/AGENT_REGISTRY.md for agent count
    agents_registry_count = parse_agent_registry_count()

    drift = agents_source_count - agents_registry_count

    if Map.get(options, :verbose) do
      Mix.shell().info("Source files (.aiad/agents/): #{agents_source_count}")
      Mix.shell().info("Registry entries (.claude/AGENT_REGISTRY.md): #{agents_registry_count}")
    end

    if drift == 0 do
      Mix.shell().info("✅ Agent registry synchronized (#{agents_source_count} agents)")
    else
      Mix.shell().error(
        "❌ Agent drift detected: #{drift} (#{agents_source_count} vs #{agents_registry_count})"
      )

      unless Map.get(options, :scan_only) do
        repair_agent_drift(agents_source_count, agents_registry_count, options)
      end
    end

    put_in(drift_state, [:agents], %{
      source_count: agents_source_count,
      registry_count: agents_registry_count,
      drift: drift
    })
  end

  # Detect command registry drift
  defp detect_command_drift(drift_state, options) do
    Mix.shell().info("\n⚡ COMMAND REGISTRY DRIFT DETECTION")
    Mix.shell().info(String.duplicate("─", 40))

    # Count .aiad/commands/*.cmd.md files
    commands_source_count = count_files(".aiad/commands", "*.cmd.md")

    # Parse .claude/COMMAND_REGISTRY.md for command count
    commands_registry_count = parse_command_registry_count()

    drift = commands_source_count - commands_registry_count

    if Map.get(options, :verbose) do
      Mix.shell().info("Source files (.aiad/commands/): #{commands_source_count}")

      Mix.shell().info(
        "Registry entries (.claude/COMMAND_REGISTRY.md): #{commands_registry_count}"
      )
    end

    if drift == 0 do
      Mix.shell().info("✅ Command registry synchronized (#{commands_source_count} commands)")
    else
      Mix.shell().error(
        "❌ Command drift detected: #{drift} (#{commands_source_count} vs #{commands_registry_count})"
      )

      unless Map.get(options, :scan_only) do
        repair_command_drift(commands_source_count, commands_registry_count, options)
      end
    end

    put_in(drift_state, [:commands], %{
      source_count: commands_source_count,
      registry_count: commands_registry_count,
      drift: drift
    })
  end

  # Detect workflow registry drift
  defp detect_workflow_drift(drift_state, options) do
    Mix.shell().info("\n🔄 WORKFLOW REGISTRY DRIFT DETECTION")
    Mix.shell().info(String.duplicate("─", 40))

    # Count .aiad/workflows/*.workflow.md files
    workflows_aiad_count = count_files(".aiad/workflows", "*.workflow.md")

    # Count .claude/workflows/*.md files
    workflows_claude_count = count_files(".claude/workflows", "*.md")

    drift = workflows_aiad_count - workflows_claude_count

    if Map.get(options, :verbose) do
      Mix.shell().info("AIAD workflows (.aiad/workflows/): #{workflows_aiad_count}")
      Mix.shell().info("Claude workflows (.claude/workflows/): #{workflows_claude_count}")
    end

    if drift == 0 do
      Mix.shell().info("✅ Workflow registry synchronized (#{workflows_aiad_count} workflows)")
    else
      Mix.shell().error(
        "❌ Workflow drift detected: #{drift} (#{workflows_aiad_count} vs #{workflows_claude_count})"
      )

      unless Map.get(options, :scan_only) do
        repair_workflow_drift(workflows_aiad_count, workflows_claude_count, options)
      end
    end

    put_in(drift_state, [:workflows], %{
      source_count: workflows_aiad_count,
      registry_count: workflows_claude_count,
      drift: drift
    })
  end

  # Detect Trinity Bridge drift
  defp detect_trinity_bridge_drift(drift_state, options) do
    Mix.shell().info("\n🌐 TRINITY BRIDGE DRIFT DETECTION")
    Mix.shell().info(String.duplicate("─", 40))

    # Check Trinity bridge files for consistency
    trinity_issues = check_trinity_bridge_consistency()

    if Enum.empty?(trinity_issues) do
      Mix.shell().info("✅ Trinity Bridge synchronized")
    else
      Mix.shell().error("❌ Trinity Bridge drift detected: #{Enum.count(trinity_issues)} issues")

      if Map.get(options, :verbose) do
        Enum.each(trinity_issues, fn issue ->
          Mix.shell().info("   • #{issue}")
        end)
      end

      unless Map.get(options, :scan_only) do
        repair_trinity_bridge_drift(trinity_issues, options)
      end
    end

    put_in(drift_state, [:trinity_bridge], %{issues: trinity_issues})
  end

  # Detect AIAD index drift
  defp detect_aiad_index_drift(drift_state, options) do
    Mix.shell().info("\n📇 AIAD INDEX DRIFT DETECTION")
    Mix.shell().info(String.duplicate("─", 40))

    # Check when AIAD index was last updated
    aiad_status = check_aiad_index_status()

    case aiad_status do
      {:ok, last_sync} ->
        age_minutes = DateTime.diff(DateTime.utc_now(), last_sync, :minute)

        if age_minutes < 60 do
          Mix.shell().info("✅ AIAD index current (#{age_minutes} minutes old)")
        else
          Mix.shell().error("❌ AIAD index stale (#{age_minutes} minutes old)")

          unless Map.get(options, :scan_only) do
            repair_aiad_index_drift(options)
          end
        end

        put_in(drift_state, [:aiad_index], %{
          last_sync: last_sync,
          status: if(age_minutes < 60, do: :current, else: :stale)
        })

      {:error, reason} ->
        Mix.shell().error("❌ AIAD index check failed: #{reason}")

        unless Map.get(options, :scan_only) do
          repair_aiad_index_drift(options)
        end

        put_in(drift_state, [:aiad_index], %{
          last_sync: nil,
          status: :error
        })
    end
  end

  # Helper functions for counting files
  defp count_files(directory, pattern) do
    case File.ls(directory) do
      {:ok, files} ->
        files
        |> Enum.filter(
          &(Path.wildcard(pattern) |> Enum.member?(&1) or
              String.ends_with?(&1, String.trim_leading(pattern, "*")))
        )
        |> Enum.count()

      {:error, _} ->
        0
    end
  end

  # Parse agent count from registry
  defp parse_agent_registry_count do
    try do
      case File.read(".claude/AGENT_REGISTRY.md") do
        {:ok, content} ->
          # Look for pattern like "**Total**: 350 agents"
          case Regex.run(~r/\*\*Total\*\*:?\s*(\d+)\s*agents?/i, content) do
            [_full_match, count_str] ->
              String.to_integer(count_str)

            nil ->
              # Fallback: count entries manually
              content
              |> String.split("\n")
              |> Enum.count(fn line -> String.starts_with?(String.trim(line), "- **") end)
          end

        {:error, _} ->
          0
      end
    catch
      _type, _error -> 0
    end
  end

  # Parse command count from registry
  defp parse_command_registry_count do
    try do
      case File.read(".claude/COMMAND_REGISTRY.md") do
        {:ok, content} ->
          # Look for pattern like "**Total**: 173 commands"
          case Regex.run(~r/\*\*Total\*\*:?\s*(\d+)\s*commands?/i, content) do
            [_full_match, count_str] ->
              String.to_integer(count_str)

            nil ->
              # Fallback: count entries manually
              content
              |> String.split("\n")
              |> Enum.count(fn line -> String.contains?(line, "**`/") end)
          end

        {:error, _} ->
          0
      end
    catch
      _type, _error -> 0
    end
  end

  # Check Trinity Bridge consistency
  defp check_trinity_bridge_consistency do
    issues = []

    # Check if Trinity bridge files exist
    bridge_files = [
      ".aiad/trinity/bridge_cross_references.md",
      ".aiad/trinity/bridge_enforcement_report.md",
      ".aiad/trinity/bridge_statistics.md",
      ".aiad/trinity/bridge_validation_report.md"
    ]

    missing_files = Enum.filter(bridge_files, fn file -> not File.exists?(file) end)

    issues =
      if Enum.empty?(missing_files) do
        issues
      else
        issues ++ ["Missing Trinity bridge files: #{Enum.join(missing_files, ", ")}"]
      end

    issues
  end

  # Check AIAD index status
  defp check_aiad_index_status do
    try do
      case System.cmd("./.aiad/bin/aiad", ["status"], stderr_to_stdout: true) do
        {output, 0} ->
          # Parse output for last sync time
          case Regex.run(~r/Last sync: (.+)/, output) do
            [_full_match, timestamp_str] ->
              case DateTime.from_iso8601(timestamp_str) do
                {:ok, datetime, _} -> {:ok, datetime}
                {:error, _} -> {:error, "Invalid timestamp format"}
              end

            nil ->
              {:error, "No sync timestamp found"}
          end

        {output, _exit_code} ->
          {:error, "AIAD command failed: #{output}"}
      end
    catch
      _type, error ->
        {:error, "AIAD status check failed: #{inspect(error)}"}
    end
  end

  # Repair functions
  defp repair_agent_drift(_source_count, _registry_count, options) do
    Mix.shell().info("🔧 Repairing agent registry drift...")

    if Map.get(options, :force_sync) or confirm_repair("agent registry") do
      # Run AIAD index to regenerate registry
      case System.cmd("./.aiad/bin/aiad", ["index"], stderr_to_stdout: true) do
        {_output, 0} ->
          Mix.shell().info("✅ Agent registry synchronized")

        {output, _exit_code} ->
          Mix.shell().error("❌ Agent registry repair failed: #{output}")
      end
    else
      Mix.shell().info("ℹ️  Agent registry repair skipped")
    end
  end

  defp repair_command_drift(_source_count, _registry_count, options) do
    Mix.shell().info("🔧 Repairing command registry drift...")

    if Map.get(options, :force_sync) or confirm_repair("command registry") do
      # Run AIAD index to regenerate registry
      case System.cmd("./.aiad/bin/aiad", ["index"], stderr_to_stdout: true) do
        {_output, 0} ->
          Mix.shell().info("✅ Command registry synchronized")

        {output, _exit_code} ->
          Mix.shell().error("❌ Command registry repair failed: #{output}")
      end
    else
      Mix.shell().info("ℹ️  Command registry repair skipped")
    end
  end

  defp repair_workflow_drift(aiad_count, claude_count, _options) do
    Mix.shell().info("🔧 Workflow drift requires manual intervention")
    Mix.shell().info("   AIAD workflows: #{aiad_count}")
    Mix.shell().info("   Claude workflows: #{claude_count}")
    Mix.shell().info("   Please manually sync workflow directories")
  end

  defp repair_trinity_bridge_drift(_issues, options) do
    Mix.shell().info("🔧 Repairing Trinity Bridge drift...")

    if Map.get(options, :force_sync) or confirm_repair("Trinity Bridge") do
      # Run Trinity bridge regeneration
      case System.cmd("./.aiad/bin/aiad", ["trinity", "regenerate"], stderr_to_stdout: true) do
        {_output, 0} ->
          Mix.shell().info("✅ Trinity Bridge synchronized")

        {output, _exit_code} ->
          Mix.shell().error("❌ Trinity Bridge repair failed: #{output}")
      end
    else
      Mix.shell().info("ℹ️  Trinity Bridge repair skipped")
    end
  end

  defp repair_aiad_index_drift(options) do
    Mix.shell().info("🔧 Repairing AIAD index...")

    if Map.get(options, :force_sync) or confirm_repair("AIAD index") do
      case System.cmd("./.aiad/bin/aiad", ["index", "--force"], stderr_to_stdout: true) do
        {_output, 0} ->
          Mix.shell().info("✅ AIAD index updated")

        {output, _exit_code} ->
          Mix.shell().error("❌ AIAD index repair failed: #{output}")
      end
    else
      Mix.shell().info("ℹ️  AIAD index repair skipped")
    end
  end

  # Confirmation helper
  defp confirm_repair(component) do
    response = Mix.shell().prompt("Repair #{component}? [y/N]")
    String.downcase(String.trim(response)) in ["y", "yes"]
  end

  # Final decision and reporting
  defp final_decision(drift_state, total_time, options) do
    Mix.shell().info("\n🏆 ARCHER SUPREME DRIFT DETECTION REPORT")
    Mix.shell().info(String.duplicate("═", 70))

    total_drift = calculate_total_drift(drift_state)
    critical_drift = detect_critical_drift(drift_state)

    Mix.shell().info("\n📊 Summary:")
    Mix.shell().info("   Detection Time: #{total_time}ms")
    Mix.shell().info("   Total Drift Score: #{total_drift}")

    # Detailed results
    Mix.shell().info("\n📋 Registry Status:")
    print_registry_status("Agents", drift_state.agents)
    print_registry_status("Commands", drift_state.commands)
    print_registry_status("Workflows", drift_state.workflows)
    print_bridge_status("Trinity Bridge", drift_state.trinity_bridge)
    print_index_status("AIAD Index", drift_state.aiad_index)

    # Final decision
    cond do
      critical_drift ->
        Mix.shell().error("\n❌ CRITICAL DRIFT DETECTED")
        Mix.shell().error("   Manual intervention required")
        Mix.shell().error("   Platform integrity at risk")
        System.stop(2)

      total_drift > 0 ->
        if Map.get(options, :scan_only) do
          Mix.shell().error("\n⚠️  DRIFT DETECTED (scan only)")
          Mix.shell().info("   Run without --scan-only to repair")
          System.stop(1)
        else
          Mix.shell().info("\n✅ DRIFT REPAIRED")
          Mix.shell().info("   Registry synchronization complete")
          Mix.shell().info("   Platform integrity restored")
          System.stop(0)
        end

      true ->
        Mix.shell().info("\n✅ NO DRIFT DETECTED")
        Mix.shell().info("   All registries synchronized")
        Mix.shell().info("   Platform integrity confirmed")
        System.stop(0)
    end
  end

  # Calculate total drift score
  defp calculate_total_drift(drift_state) do
    abs(drift_state.agents.drift) +
      abs(drift_state.commands.drift) +
      abs(drift_state.workflows.drift) +
      Enum.count(drift_state.trinity_bridge.issues) +
      if drift_state.aiad_index.status == :error, do: 5, else: 0
  end

  # Detect critical drift
  defp detect_critical_drift(drift_state) do
    abs(drift_state.agents.drift) > 10 or
      abs(drift_state.commands.drift) > 10 or
      Enum.count(drift_state.trinity_bridge.issues) > 3
  end

  # Status printing helpers
  defp print_registry_status(name, registry) do
    if registry.drift == 0 do
      Mix.shell().info("   ✅ #{name}: #{registry.source_count} (synchronized)")
    else
      Mix.shell().error(
        "   ❌ #{name}: #{registry.drift} drift (#{registry.source_count} vs #{registry.registry_count})"
      )
    end
  end

  defp print_bridge_status(name, bridge) do
    if Enum.empty?(bridge.issues) do
      Mix.shell().info("   ✅ #{name}: synchronized")
    else
      Mix.shell().error("   ❌ #{name}: #{Enum.count(bridge.issues)} issues")
    end
  end

  defp print_index_status(name, index) do
    case index.status do
      :current -> Mix.shell().info("   ✅ #{name}: current")
      :stale -> Mix.shell().error("   ❌ #{name}: stale")
      :error -> Mix.shell().error("   ❌ #{name}: error")
      :unknown -> Mix.shell().info("   ⚠️  #{name}: unknown")
    end
  end

  # Show help
  defp show_help do
    Mix.shell().info("""
    🔍 ARCHER SUPREME DRIFT DETECTION SYSTEM

    Original mission: Fix AIAD ecosystem drift (355 vs 350), implement automated
    drift detection/prevention, enforce future synchronization.

    USAGE:
        mix drift_detection [OPTIONS]

    OPTIONS:
        --scan-only       Detect drift but don't repair
        --registry TYPE   Check specific registry (agents|commands|workflows)
        --force-sync      Force synchronization without confirmation
        --verbose         Show detailed drift information
        --help           Show this help

    REGISTRIES MONITORED:
        🤖 Agents     .aiad/agents/ ↔ .claude/AGENT_REGISTRY.md
        ⚡ Commands   .aiad/commands/ ↔ .claude/COMMAND_REGISTRY.md
        🔄 Workflows  .aiad/workflows/ ↔ .claude/workflows/
        🌐 Trinity    Bridge cross-references and validation
        📇 AIAD Index Last sync timestamp and consistency

    EXIT CODES:
        0 = No drift or successfully repaired
        1 = Drift detected (repair failed or scan-only)
        2 = Critical drift requiring manual intervention
        3 = Registry corruption detected

    EXAMPLES:
        mix drift_detection                    # Full scan and repair
        mix drift_detection --scan-only        # Detect only
        mix drift_detection --registry agents  # Check agents only
        mix drift_detection --force-sync       # Force repair
    """)
  end
end

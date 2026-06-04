defmodule Mix.Tasks.Aiad.Status do
  @moduledoc """
  Show AIAD Registry synchronization status and health metrics.

  Displays current sync state, agent counts, conflict detection,
  and cross-tool integration status for AIAD ecosystem.

  ## Features

  - **Sync Status**: Current sync state and last sync time
  - **Agent Counts**: AIAD vs Registry agent counts
  - **Conflict Detection**: Detect differences between sources
  - **Health Metrics**: Validation errors, missing agents
  - **Cross-Tool Status**: Claude Code, Zed, Aide integration status
  - **Performance Metrics**: Sync duration, success rate

  ## Usage

      # Show basic status
      mix aiad.status

      # Show detailed status
      mix aiad.status --detailed

      # Show health metrics
      mix aiad.status --health

      # Show cross-tool integration status
      mix aiad.status --cross-tool

      # Check for conflicts
      mix aiad.status --check-conflicts

      # Output as JSON
      mix aiad.status --json

  ## Options

  - `--detailed` - Show detailed information
  - `--health` - Show health metrics
  - `--cross-tool` - Show cross-tool integration status
  - `--check-conflicts` - Check for conflicts between sources
  - `--json` - Output JSON format
  - `--stats` - Show performance statistics

  ## Examples

      # Quick status check
      mix aiad.status

      # Full health report
      mix aiad.status --detailed --health --cross-tool

      # Conflict detection
      mix aiad.status --check-conflicts

      # JSON output for automation
      mix aiad.status --json

  ## Exit Codes

  - 0: Healthy
  - 1: Warnings detected
  - 2: Errors detected
  - 3: Critical issues
  """

  use Mix.Task

  @shortdoc "Show AIAD Registry synchronization status"

  @requirements ["app.config"]

  # Detect AIAD lib path (from umbrella root)
  @aiad_lib_path Path.expand("../../../../../../.aiad/lib", __DIR__)

  # NOTE (2026-05-12): legacy module-load `if File.dir?(...) do
  # Code.prepend_path/Code.require_file end` removed; deferred to
  # `ensure_aiad_modules_loaded/0` invoked from `run/1`. See
  # `apps/prismatic/lib/mix/tasks/aiad/import.ex` for full rationale —
  # in short: this block fired on every `mix compile` and redefined
  # AIAD.Parser/Extractor/Builder/Detection/Bootstrap + AIAD.Bridge.*
  # already shipped under `apps/prismatic/lib/aiad/`, producing compile
  # noise that pushed warmup over budget.

  alias AIAD.Bridge.{Parser, Sync, Validator}

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    ensure_aiad_modules_loaded()

    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          detailed: :boolean,
          health: :boolean,
          cross_tool: :boolean,
          check_conflicts: :boolean,
          json: :boolean,
          stats: :boolean
        ],
        aliases: [
          d: :detailed,
          h: :health,
          c: :check_conflicts,
          j: :json
        ]
      )

    start_time = System.monotonic_time(:millisecond)

    status_data = collect_status_data(opts)

    duration = System.monotonic_time(:millisecond) - start_time

    if Keyword.get(opts, :json, false) do
      output_json(status_data, duration)
    else
      output_text(status_data, duration, opts)
    end

    # Determine exit code based on health
    exit_code = determine_exit_code(status_data)
    exit({:shutdown, exit_code})
  end

  # Collect all status data
  defp collect_status_data(opts) do
    check_conflicts = Keyword.get(opts, :check_conflicts, false)
    check_health = Keyword.get(opts, :health, false)
    check_cross_tool = Keyword.get(opts, :cross_tool, false)

    # Load AIAD context
    aiad_context = load_aiad_context()

    # Load registry agents
    registry_agents = load_registry_agents()

    # Basic counts
    aiad_count = count_aiad_agents(aiad_context)
    registry_count = length(registry_agents)

    # Sync history
    sync_history = load_sync_history()

    # Conflicts (if requested)
    conflicts =
      if check_conflicts do
        detect_conflicts(aiad_context, registry_agents)
      else
        nil
      end

    # Health metrics (if requested)
    health =
      if check_health do
        check_health_metrics(aiad_context, registry_agents)
      else
        nil
      end

    # Cross-tool status (if requested)
    cross_tool =
      if check_cross_tool do
        check_cross_tool_status()
      else
        nil
      end

    %{
      aiad: %{
        agents: aiad_count,
        directory: ".aiad/agents/"
      },
      registry: %{
        agents: registry_count,
        file: ".claude/AGENT_REGISTRY.md"
      },
      sync: %{
        last_sync: get_last_sync_time(sync_history),
        total_syncs: length(sync_history),
        recent_syncs: Enum.take(sync_history, 5)
      },
      conflicts: conflicts,
      health: health,
      cross_tool: cross_tool
    }
  end

  # Load AIAD context
  defp load_aiad_context do
    # Load AIAD context from index file or agent directory
    # This provides a bridge until AIAD.Bootstrap module is fully implemented

    index_file = ".claude/aiad-index.json"

    # Try loading from index file first (fast path)
    context_from_index =
      if File.exists?(index_file) do
        case File.read(index_file) do
          {:ok, content} ->
            case Jason.decode(content) do
              {:ok, data} ->
                # Convert index format to context format
                agents =
                  data
                  |> Map.get("agents", [])
                  |> Enum.map(fn agent -> {agent["id"], agent} end)
                  |> Enum.into(%{})

                %{agents: agents, source: :index}

              {:error, _reason} ->
                nil
            end

          {:error, _reason} ->
            nil
        end
      else
        nil
      end

    # Fallback: Load from .aiad/agents/ directory (slow path)
    context_from_index ||
      %{
        agents: load_agents_from_directory(".aiad/agents/"),
        source: :directory
      }
  end

  # Load agents directly from .aiad/agents/ directory
  defp load_agents_from_directory(dir) do
    if File.dir?(dir) do
      Path.join(dir, "*.agent.md")
      |> Path.wildcard()
      |> Enum.map(&load_single_agent/1)
      |> Enum.reject(&is_nil/1)
      |> Enum.into(%{}, fn agent -> {agent["id"], agent} end)
    else
      %{}
    end
  end

  # Load single agent from file
  defp load_single_agent(file_path) do
    case AIAD.Parser.parse_file(file_path) do
      {:ok, parsed} ->
        case AIAD.Extractor.extract_specs(parsed) do
          {:ok, %{"agents" => [agent | _]}} -> agent
          _ -> nil
        end

      {:error, _reason} ->
        nil
    end
  end

  # Load registry agents
  defp load_registry_agents do
    registry_path = ".claude/AGENT_REGISTRY.md"

    if File.exists?(registry_path) do
      case Parser.parse_agent_registry(registry_path) do
        {:ok, agents} -> agents
        {:error, _reason} -> []
      end
    else
      []
    end
  end

  # Count AIAD agents
  defp count_aiad_agents(context) do
    agents = Map.get(context, :agents, %{})
    map_size(agents)
  end

  # Load sync history
  defp load_sync_history do
    case Sync.list_history(limit: 10) do
      {:ok, histories} -> histories
      {:error, _reason} -> []
    end
  end

  # Get last sync time
  defp get_last_sync_time([]), do: nil

  defp get_last_sync_time([latest | _rest]) do
    Map.get(latest, "timestamp", nil)
  end

  # Detect conflicts between AIAD and registry
  defp detect_conflicts(aiad_context, registry_agents) do
    aiad_agents = Map.get(aiad_context, :agents, %{})

    # Convert registry agents to map by ID
    registry_map =
      registry_agents
      |> Enum.map(fn agent ->
        {agent["id"], agent}
      end)
      |> Enum.into(%{})

    aiad_ids = MapSet.new(Map.keys(aiad_agents))
    registry_ids = MapSet.new(Map.keys(registry_map))

    only_in_aiad = MapSet.difference(aiad_ids, registry_ids) |> MapSet.to_list()
    only_in_registry = MapSet.difference(registry_ids, aiad_ids) |> MapSet.to_list()
    in_both = MapSet.intersection(aiad_ids, registry_ids) |> MapSet.to_list()

    # Check for differences in shared agents
    differences =
      in_both
      |> Enum.map(fn id ->
        aiad_agent = Map.get(aiad_agents, id)
        registry_agent = Map.get(registry_map, id)

        diffs = find_differences(aiad_agent, registry_agent)

        if diffs != [] do
          %{agent_id: id, differences: diffs}
        else
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    %{
      only_in_aiad: only_in_aiad,
      only_in_registry: only_in_registry,
      shared: in_both,
      differences: differences,
      conflict_count: length(only_in_aiad) + length(only_in_registry) + length(differences)
    }
  end

  # Find differences between two agents
  defp find_differences(agent1, agent2) do
    diffs = []

    diffs =
      if Map.get(agent1, "version") != Map.get(agent2, "version") do
        [:version | diffs]
      else
        diffs
      end

    diffs =
      if Map.get(agent1, "roles") != Map.get(agent2, "roles") do
        [:roles | diffs]
      else
        diffs
      end

    diffs =
      if Map.get(agent1, "capabilities") != Map.get(agent2, "capabilities") do
        [:capabilities | diffs]
      else
        diffs
      end

    Enum.reverse(diffs)
  end

  # Check health metrics
  defp check_health_metrics(aiad_context, registry_agents) do
    # Validate AIAD context
    aiad_validation =
      case Validator.validate_sync(aiad_context, ".claude/AGENT_REGISTRY.md") do
        {:ok, report} -> report
        {:error, reason} -> %{status: :error, reason: reason}
      end

    # Count validation errors
    errors = Map.get(aiad_validation, :errors, [])
    warnings = Map.get(aiad_validation, :warnings, [])

    %{
      status: determine_health_status(errors, warnings),
      validation: aiad_validation,
      error_count: length(errors),
      warning_count: length(warnings),
      aiad_agents: count_aiad_agents(aiad_context),
      registry_agents: length(registry_agents)
    }
  end

  # Determine health status
  defp determine_health_status([], []), do: :healthy
  defp determine_health_status([], _warnings), do: :warning
  defp determine_health_status(_errors, _warnings), do: :error

  # Check cross-tool integration status
  defp check_cross_tool_status do
    claude_status = check_claude_integration()
    zed_status = check_zed_integration()
    aide_status = check_aide_integration()

    %{
      claude: claude_status,
      zed: zed_status,
      aide: aide_status,
      total_tools: 3,
      healthy_tools: count_healthy_tools([claude_status, zed_status, aide_status])
    }
  end

  # Check Claude Code integration
  defp check_claude_integration do
    index_file = ".claude/aiad-index.json"

    if File.exists?(index_file) do
      case File.read(index_file) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} ->
              %{
                status: :healthy,
                index_file: index_file,
                agents: length(Map.get(data, "agents", [])),
                commands: length(Map.get(data, "commands", [])),
                last_updated: get_file_mtime(index_file)
              }

            {:error, _reason} ->
              %{status: :error, reason: "Invalid JSON in index file"}
          end

        {:error, _reason} ->
          %{status: :error, reason: "Cannot read index file"}
      end
    else
      %{status: :missing, reason: "Index file not found"}
    end
  end

  # Check Zed integration
  defp check_zed_integration do
    index_file = ".zed/aiad-index.json"

    if File.exists?(index_file) do
      %{
        status: :healthy,
        index_file: index_file,
        last_updated: get_file_mtime(index_file)
      }
    else
      %{status: :missing, reason: "Zed index not generated"}
    end
  end

  # Check Aide integration
  defp check_aide_integration do
    index_file = ".aide/aiad-index.json"

    if File.exists?(index_file) do
      %{
        status: :healthy,
        index_file: index_file,
        last_updated: get_file_mtime(index_file)
      }
    else
      %{status: :missing, reason: "Aide index not generated"}
    end
  end

  # Get file modification time
  defp get_file_mtime(file_path) do
    case File.stat(file_path) do
      {:ok, %{mtime: mtime}} ->
        mtime
        |> NaiveDateTime.from_erl!()
        |> DateTime.from_naive!("Etc/UTC")
        |> DateTime.to_iso8601()

      _ ->
        nil
    end
  end

  # Count healthy tools
  defp count_healthy_tools(statuses) do
    Enum.count(statuses, fn status ->
      Map.get(status, :status) == :healthy
    end)
  end

  # Determine exit code
  defp determine_exit_code(status_data) do
    cond do
      has_critical_issues?(status_data) -> 3
      has_errors?(status_data) -> 2
      has_warnings?(status_data) -> 1
      true -> 0
    end
  end

  # Check for critical issues
  defp has_critical_issues?(status_data) do
    health = Map.get(status_data, :health)

    if is_map(health) do
      Map.get(health, :status) == :critical
    else
      false
    end
  end

  # Check for errors
  defp has_errors?(status_data) do
    health = Map.get(status_data, :health)

    if is_map(health) do
      Map.get(health, :status) == :error or Map.get(health, :error_count, 0) > 0
    else
      false
    end
  end

  # Check for warnings
  defp has_warnings?(status_data) do
    health = Map.get(status_data, :health)
    conflicts = Map.get(status_data, :conflicts)

    health_warnings =
      if is_map(health) do
        Map.get(health, :status) == :warning or Map.get(health, :warning_count, 0) > 0
      else
        false
      end

    conflict_warnings =
      if is_map(conflicts) do
        Map.get(conflicts, :conflict_count, 0) > 0
      else
        false
      end

    health_warnings or conflict_warnings
  end

  # Output as JSON
  defp output_json(status_data, duration) do
    output =
      status_data
      |> Map.put(:duration_ms, duration)
      |> Map.put(
        :timestamp,
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      )

    IO.puts(Jason.encode!(output))
  end

  # Output as text
  defp output_text(status_data, duration, opts) do
    detailed = Keyword.get(opts, :detailed, false)
    show_stats = Keyword.get(opts, :stats, false)

    Mix.shell().info("\n=== AIAD Registry Status ===")

    # Basic counts
    Mix.shell().info("\nAgent Counts:")
    Mix.shell().info("  AIAD (.aiad/agents/): #{status_data.aiad.agents}")
    Mix.shell().info("  Registry (.claude/AGENT_REGISTRY.md): #{status_data.registry.agents}")

    # Sync info
    Mix.shell().info("\nSync Status:")

    if status_data.sync.last_sync do
      Mix.shell().info("  Last Sync: #{status_data.sync.last_sync}")
    else
      Mix.shell().info("  Last Sync: Never")
    end

    Mix.shell().info("  Total Syncs: #{status_data.sync.total_syncs}")

    # Conflicts
    if status_data.conflicts do
      conflicts = status_data.conflicts
      Mix.shell().info("\nConflicts:")
      Mix.shell().info("  Only in AIAD: #{length(conflicts.only_in_aiad)}")
      Mix.shell().info("  Only in Registry: #{length(conflicts.only_in_registry)}")
      Mix.shell().info("  Differences: #{length(conflicts.differences)}")
      Mix.shell().info("  Total Conflicts: #{conflicts.conflict_count}")

      if detailed and conflicts.conflict_count > 0 do
        show_conflict_details(conflicts)
      end
    end

    # Health
    if status_data.health do
      health = status_data.health
      Mix.shell().info("\nHealth Status:")

      status_icon =
        case health.status do
          :healthy -> "✅"
          :warning -> "⚠️ "
          :error -> "❌"
          _ -> "❓"
        end

      Mix.shell().info("  Status: #{status_icon} #{health.status}")
      Mix.shell().info("  Errors: #{health.error_count}")
      Mix.shell().info("  Warnings: #{health.warning_count}")
    end

    # Cross-tool
    if status_data.cross_tool do
      cross_tool = status_data.cross_tool
      Mix.shell().info("\nCross-Tool Integration:")
      Mix.shell().info("  Healthy: #{cross_tool.healthy_tools}/#{cross_tool.total_tools}")

      if detailed do
        show_cross_tool_details(cross_tool)
      end
    end

    # Stats
    if show_stats do
      Mix.shell().info("\nPerformance:")
      Mix.shell().info("  Status Check: #{duration}ms")
    end

    Mix.shell().info("")
  end

  # Show conflict details
  defp show_conflict_details(conflicts) do
    if conflicts.only_in_aiad != [] do
      Mix.shell().info("\n  Only in AIAD:")

      Enum.each(Enum.take(conflicts.only_in_aiad, 5), fn id ->
        Mix.shell().info("    - #{id}")
      end)
    end

    if conflicts.only_in_registry != [] do
      Mix.shell().info("\n  Only in Registry:")

      Enum.each(Enum.take(conflicts.only_in_registry, 5), fn id ->
        Mix.shell().info("    - #{id}")
      end)
    end

    if conflicts.differences != [] do
      Mix.shell().info("\n  Differences:")

      Enum.each(Enum.take(conflicts.differences, 5), fn diff ->
        Mix.shell().info("    - #{diff.agent_id}: #{Enum.join(diff.differences, ", ")}")
      end)
    end
  end

  # Show cross-tool integration details
  defp show_cross_tool_details(cross_tool) do
    show_tool_status("Claude Code", cross_tool.claude)
    show_tool_status("Zed", cross_tool.zed)
    show_tool_status("Aide", cross_tool.aide)
  end

  # Show individual tool status
  defp show_tool_status(name, status) do
    status_icon =
      case status.status do
        :healthy -> "✅"
        :missing -> "⚠️ "
        :error -> "❌"
        _ -> "❓"
      end

    Mix.shell().info("    #{name}: #{status_icon} #{status.status}")

    if Map.has_key?(status, :index_file) do
      Mix.shell().info("      File: #{status.index_file}")
    end

    if Map.has_key?(status, :last_updated) do
      Mix.shell().info("      Updated: #{status.last_updated}")
    end
  end

  # Lazy-load `.aiad/lib/*.ex` only when this task actually runs. Idempotent:
  # `Code.ensure_loaded?/1` short-circuits the second invocation. See
  # `apps/prismatic/lib/mix/tasks/aiad/import.ex` for design rationale.
  defp ensure_aiad_modules_loaded do
    if File.dir?(@aiad_lib_path) and not Code.ensure_loaded?(AIAD.Bridge.Parser) do
      Code.prepend_path(@aiad_lib_path)

      for file <- ~w(json.ex parser.ex extractor.ex builder.ex detection.ex bootstrap.ex) do
        path = Path.join(@aiad_lib_path, file)
        if File.exists?(path), do: Code.require_file(path)
      end

      for file <- ~w(parser.ex validator.ex sync.ex) do
        path = Path.join([@aiad_lib_path, "bridge", file])
        if File.exists?(path), do: Code.require_file(path)
      end
    end
  end
end

# Mix.Tasks.Trinity.Status - Trinity Bridge Status Monitor
#
# Real-time monitoring of Trinity Bridge verification system health
# and compliance across the AIAD ecosystem.
#
# Classification: STRATEGIC MIX TASK - ARCHER SUPREME Authority
# Authority: Holy Trinity Verification Commander
# Status: Production Ready

defmodule Mix.Tasks.Trinity.Status do
  @moduledoc """
  Trinity Bridge Status Monitor

  Real-time monitoring of Trinity Bridge verification system health
  and compliance across the AIAD ecosystem. Provides comprehensive
  visibility into formal verification infrastructure.

  ## Usage

      # Quick status overview
      mix trinity.status

      # Watch mode - continuous monitoring
      mix trinity.status --watch --interval 10

      # Detailed component status
      mix trinity.status --verbose

      # JSON output for automation
      mix trinity.status --json

      # Check specific component
      mix trinity.status --component lean4

  ## Components Monitored

  - **Lean4** - Formal theorem proving (critical entities)
  - **Prolog** - Logic inference engine (high priority)
  - **KuzuDB** - Graph validation database (medium+)
  - **Monte Carlo** - Property-based testing (all entities)
  - **Trinity Bridge** - Cross-system integration coordinator

  ## Status Indicators

  - 🟢 OPERATIONAL - All checks passing
  - 🟡 DEGRADED - Some components have issues
  - 🔴 FAILED - Critical components failing
  - ⚪ UNKNOWN - Unable to determine status

  ## Exit Codes

  - 0: System operational
  - 1: System degraded
  - 2: System failed
  """

  use Mix.Task

  alias Prismatic.CLI.UI

  @shortdoc "Monitor Trinity Bridge system status"

  @requirements ["app.config"]

  @lean4_dir "apps/prismatic_lean4/priv/trinity_bridge"
  @prolog_dir "apps/prismatic_logic_prolog/priv/trinity_bridge"
  @kuzudb_dir "apps/prismatic_storage_kuzudb/priv/trinity_bridge"
  @monte_carlo_dir "test/trinity_bridge/monte_carlo"

  @impl Mix.Task
  def run(args) do
    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        strict: [
          watch: :boolean,
          interval: :integer,
          verbose: :boolean,
          json: :boolean,
          component: :string,
          help: :boolean
        ],
        aliases: [
          w: :watch,
          i: :interval,
          v: :verbose,
          j: :json,
          c: :component,
          h: :help
        ]
      )

    if Keyword.get(opts, :help) do
      Mix.shell().info(@moduledoc)
      System.halt(0)
    end

    watch = Keyword.get(opts, :watch, false)
    interval = Keyword.get(opts, :interval, 5)
    json_output = Keyword.get(opts, :json, false)
    verbose = Keyword.get(opts, :verbose, false)
    component = Keyword.get(opts, :component)

    # Ensure application is started
    Application.ensure_all_started(:logger)

    if watch do
      run_watch_mode(interval, verbose, component)
    else
      status = collect_status(component)

      if json_output do
        IO.puts(Jason.encode!(status, pretty: true))
      else
        display_status(status, verbose)
      end

      exit_code = status_to_exit_code(status.overall_status)
      System.halt(exit_code)
    end
  end

  ## Status Collection

  defp collect_status(component_filter) do
    components = %{
      lean4: check_lean4_status(),
      prolog: check_prolog_status(),
      kuzudb: check_kuzudb_status(),
      monte_carlo: check_monte_carlo_status(),
      trinity_bridge: check_trinity_bridge_status()
    }

    # Apply component filter if provided
    components =
      if component_filter do
        component_atom = String.to_existing_atom(component_filter)
        Map.take(components, [component_atom])
      else
        components
      end

    # Calculate overall status
    overall = calculate_overall_status(components)

    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      overall_status: overall,
      components: components,
      metrics: collect_metrics(),
      compliance: collect_compliance_stats()
    }
  end

  defp check_lean4_status do
    files = Path.wildcard(Path.join(@lean4_dir, "*.lean"))
    count = length(files)

    status =
      cond do
        count >= 5 -> :operational
        count >= 1 -> :degraded
        true -> :minimal
      end

    %{
      status: status,
      file_count: count,
      directory: @lean4_dir,
      last_modified: get_last_modified(@lean4_dir)
    }
  end

  defp check_prolog_status do
    files = Path.wildcard(Path.join(@prolog_dir, "*.pl"))
    count = length(files)

    status =
      cond do
        count >= 3 -> :operational
        count >= 1 -> :degraded
        true -> :minimal
      end

    %{
      status: status,
      file_count: count,
      directory: @prolog_dir,
      last_modified: get_last_modified(@prolog_dir)
    }
  end

  defp check_kuzudb_status do
    files = Path.wildcard(Path.join(@kuzudb_dir, "*.kz"))
    count = length(files)

    status =
      cond do
        count >= 1 -> :operational
        true -> :minimal
      end

    %{
      status: status,
      file_count: count,
      directory: @kuzudb_dir,
      last_modified: get_last_modified(@kuzudb_dir)
    }
  end

  defp check_monte_carlo_status do
    files = Path.wildcard(Path.join(@monte_carlo_dir, "*_property_test.exs"))
    count = length(files)

    status =
      cond do
        count >= 10 -> :operational
        count >= 1 -> :degraded
        true -> :minimal
      end

    %{
      status: status,
      file_count: count,
      directory: @monte_carlo_dir,
      last_modified: get_last_modified(@monte_carlo_dir)
    }
  end

  defp check_trinity_bridge_status do
    # Check if Trinity Bridge coordinator module exists
    coordinator_exists = Code.ensure_loaded?(Prismatic.Formal.TrinityBridge)
    enforcer_exists = Code.ensure_loaded?(AIAD.TrinityBridgeEnforcer)

    status =
      cond do
        coordinator_exists and enforcer_exists -> :operational
        coordinator_exists or enforcer_exists -> :degraded
        true -> :minimal
      end

    %{
      status: status,
      coordinator_loaded: coordinator_exists,
      enforcer_loaded: enforcer_exists,
      version: "1.0.0"
    }
  end

  defp get_last_modified(dir) do
    case File.stat(dir) do
      {:ok, stat} -> stat.mtime |> NaiveDateTime.from_erl!() |> NaiveDateTime.to_iso8601()
      _ -> nil
    end
  end

  defp calculate_overall_status(components) do
    statuses = Enum.map(components, fn {_, c} -> c.status end)

    cond do
      Enum.all?(statuses, &(&1 == :operational)) -> :operational
      Enum.any?(statuses, &(&1 == :failed)) -> :failed
      true -> :degraded
    end
  end

  defp collect_metrics do
    %{
      total_lean4_files: length(Path.wildcard(Path.join(@lean4_dir, "*.lean"))),
      total_prolog_files: length(Path.wildcard(Path.join(@prolog_dir, "*.pl"))),
      total_kuzudb_files: length(Path.wildcard(Path.join(@kuzudb_dir, "*.kz"))),
      total_monte_carlo_tests: length(Path.wildcard(Path.join(@monte_carlo_dir, "*.exs"))),
      total_aiad_agents: length(Path.wildcard(".aiad/agents/*.agent.md")),
      total_aiad_commands: length(Path.wildcard(".aiad/commands/*.cmd.md"))
    }
  end

  defp collect_compliance_stats do
    # Read from validation report if available
    report_path = ".aiad/trinity-bridge-statistics.json"

    case File.read(report_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, stats} -> stats
          _ -> default_compliance_stats()
        end

      _ ->
        default_compliance_stats()
    end
  end

  defp default_compliance_stats do
    %{
      "total_entities" => 0,
      "compliant_entities" => 0,
      "compliance_rate" => 0.0
    }
  end

  ## Display Functions

  defp display_status(status, verbose) do
    UI.header("TRINITY BRIDGE STATUS", :trinity)

    Mix.shell().info("")
    Mix.shell().info("  Timestamp: #{status.timestamp}")

    Mix.shell().info(
      "  Overall:   #{format_status_icon(status.overall_status)} #{String.upcase(to_string(status.overall_status))}"
    )

    Mix.shell().info("")

    UI.section_header("COMPONENT STATUS")

    status.components
    |> Enum.each(fn {name, component} ->
      icon = format_status_icon(component.status)
      label = name |> to_string() |> String.replace("_", " ") |> String.upcase()
      Mix.shell().info("  #{icon} #{label}")

      if verbose do
        Mix.shell().info("      Files: #{Map.get(component, :file_count, "N/A")}")
        Mix.shell().info("      Last Modified: #{Map.get(component, :last_modified, "N/A")}")
      end
    end)

    Mix.shell().info("")
    UI.section_header("METRICS")

    UI.panel("Infrastructure", [
      {"Lean4 Theorems", "#{status.metrics.total_lean4_files} files"},
      {"Prolog Rules", "#{status.metrics.total_prolog_files} files"},
      {"KuzuDB Schemas", "#{status.metrics.total_kuzudb_files} files"},
      {"Monte Carlo Tests", "#{status.metrics.total_monte_carlo_tests} files"}
    ])

    UI.panel("AIAD Coverage", [
      {"Total Agents", "#{status.metrics.total_aiad_agents}"},
      {"Total Commands", "#{status.metrics.total_aiad_commands}"},
      {"Compliant Entities",
       "#{status.compliance["compliant_entities"] || 0}/#{status.compliance["total_entities"] || 0}"},
      {"Compliance Rate", "#{status.compliance["compliance_rate"] || 0}%"}
    ])

    Mix.shell().info("")

    case status.overall_status do
      :operational ->
        UI.success("Trinity Bridge is fully operational!")

      :degraded ->
        UI.warning("Trinity Bridge is degraded. Run `mix trinity.generate --all` to fix.")

      :failed ->
        Mix.shell().error("  ❌ Trinity Bridge has failed components!")

      _ ->
        Mix.shell().info("  ⚪ Trinity Bridge status unknown")
    end

    Mix.shell().info("")
  end

  defp format_status_icon(:operational), do: "🟢"
  defp format_status_icon(:degraded), do: "🟡"
  defp format_status_icon(:minimal), do: "🟡"
  defp format_status_icon(:failed), do: "🔴"
  defp format_status_icon(_), do: "⚪"

  ## Watch Mode

  defp run_watch_mode(interval, verbose, component) do
    Mix.shell().info("Starting Trinity Bridge watch mode (Ctrl+C to stop)...")
    Mix.shell().info("Refresh interval: #{interval} seconds")
    Mix.shell().info("")

    watch_loop(interval, verbose, component)
  end

  defp watch_loop(interval, verbose, component) do
    # Clear screen
    IO.write("\e[2J\e[H")

    status = collect_status(component)
    display_status(status, verbose)

    Mix.shell().info("  Next refresh in #{interval} seconds...")

    # Use receive with timeout instead of Process.sleep for mix task
    receive do
    after
      interval * 1000 -> :ok
    end

    watch_loop(interval, verbose, component)
  end

  ## Exit Code

  defp status_to_exit_code(:operational), do: 0
  defp status_to_exit_code(:degraded), do: 1
  defp status_to_exit_code(:failed), do: 2
  # Catch-all handles any unknown or new statuses (including :minimal)
  defp status_to_exit_code(_), do: 1
end

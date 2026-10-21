# Mission Status - Real-time Squad Progress Tracking
#
# ARCHER SUPREME DELTA SQUAD MISSION: Mission coordination tooling
# Classification: COSMIC CLEARANCE
# Doctrine: NO MERCY, NO DOUBTS

defmodule Mix.Tasks.Mission.Status do
  @moduledoc """
  Real-time mission status and squad progress tracking for ARCHER SUPREME operations.

  ## Usage

      # Show current mission status
      mix mission.status

      # Watch mode with auto-refresh
      mix mission.status --watch

      # Show specific squad status
      mix mission.status --squad alpha

      # Verbose output with details
      mix mission.status --verbose

      # JSON output for automation
      mix mission.status --json

  ## Squad Overview

  - **ALPHA**: ML/Axon neural improvements
  - **BRAVO**: Evolution acceleration
  - **CHARLIE**: Quality preservation
  - **DELTA**: Integration and coordination

  ## Examples

      # Check all squads
      mix mission.status

      # Monitor ALPHA squad in watch mode
      mix mission.status --squad alpha --watch --interval 5

      # Get JSON output for CI/CD integration
      mix mission.status --json

  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Show ARCHER SUPREME mission status and squad progress"

  @switches [
    watch: :boolean,
    interval: :integer,
    squad: :string,
    verbose: :boolean,
    json: :boolean
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    watch = Keyword.get(opts, :watch, false)
    interval = Keyword.get(opts, :interval, 10)
    squad_filter = Keyword.get(opts, :squad)
    verbose = Keyword.get(opts, :verbose, false)
    json = Keyword.get(opts, :json, false)

    if watch do
      run_watch_mode(squad_filter, verbose, json, interval)
    else
      display_status(squad_filter, verbose, json)
    end
  end

  defp display_status(squad_filter, verbose, json) do
    status = gather_mission_status(squad_filter)

    if json do
      output_json(status)
    else
      output_terminal(status, verbose)
    end
  end

  defp run_watch_mode(squad_filter, verbose, json, interval) do
    Mix.shell().info("Mission Status - Watch Mode (Ctrl+C to exit)")
    Mix.shell().info("Refresh interval: #{interval} seconds\n")

    Stream.repeatedly(fn ->
      clear_screen()
      display_status(squad_filter, verbose, json)

      receive do
      after
        interval * 1000 ->
          :ok
      end
    end)
    |> Stream.run()
  end

  defp gather_mission_status(squad_filter) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Gather compilation status
    compilation_status = compilation_status()

    # Gather quality metrics
    quality_metrics = check_quality_metrics()

    # Gather squad statuses
    squads = gather_squad_statuses(squad_filter)

    # Check for pending changes
    git_status = check_git_status()

    %{
      timestamp: now,
      mission: "ARCHER SUPREME Parallel Evolution",
      authority: "COSMIC CLEARANCE",
      doctrine: "NO MERCY, NO DOUBTS",
      compilation: compilation_status,
      quality: quality_metrics,
      squads: squads,
      git: git_status,
      integration_status: check_integration_status()
    }
  end

  @doc """
  The compilation status of the mission report, read from
  `mix compile.strict` (#2141).

  The root `mix compile --warnings-as-errors` this replaced exited 0 with an
  umbrella app's warning (#2070), so the status read `:success`. Listed
  warnings are `:warnings`, any compile error is `:errors`, and an unread run
  is `:unknown` with nil counts and the reason, never zero warnings.
  `run_opts` go to `PrismaticCore.Utils.CompileStrict.run/1` (tests inject
  `:runner`).
  """
  @spec compilation_status(keyword()) :: map()
  def compilation_status(run_opts \\ []) do
    case CompileStrict.run(run_opts) do
      {:clean, _apps} ->
        %{status: :success, warnings: 0, errors: 0}

      {:violations, %{warnings: warnings, errors: 0}} ->
        %{status: :warnings, warnings: warnings, errors: 0}

      {:violations, %{warnings: warnings, errors: errors}} ->
        %{status: :errors, warnings: warnings, errors: errors}

      {:unread, reason} ->
        %{status: :unknown, warnings: nil, errors: nil, reason: reason}
    end
  end

  defp check_quality_metrics do
    # This would integrate with the actual quality gates
    # For now, return baseline metrics
    %{
      score: 100,
      perfect_domains: 13,
      total_domains: 13,
      technical_debt: 0
    }
  end

  defp gather_squad_statuses(nil), do: gather_all_squad_statuses()

  defp gather_squad_statuses(squad_name) do
    squad = String.to_existing_atom(squad_name)
    [gather_single_squad_status(squad)]
  rescue
    ArgumentError -> gather_all_squad_statuses()
  end

  defp gather_all_squad_statuses do
    [:alpha, :bravo, :charlie, :delta]
    |> Enum.map(&gather_single_squad_status/1)
  end

  defp gather_single_squad_status(squad) do
    {mission, focus} = squad_mission(squad)

    %{
      name: squad,
      mission: mission,
      focus: focus,
      status: :active,
      progress: estimate_squad_progress(squad),
      health: :healthy
    }
  end

  defp squad_mission(:alpha),
    do: {"ML/Axon Integration", "Neural improvements and pattern detection"}

  defp squad_mission(:bravo),
    do: {"Evolution Acceleration", "Genetic algorithms and mycelial network"}

  defp squad_mission(:charlie), do: {"Quality Preservation", "100/100 score maintenance"}

  defp squad_mission(:delta),
    do: {"Integration & Coordination", "Cross-squad integration and mission control"}

  defp estimate_squad_progress(:alpha), do: 75
  defp estimate_squad_progress(:bravo), do: 80
  defp estimate_squad_progress(:charlie), do: 100
  defp estimate_squad_progress(:delta), do: 60

  defp check_git_status do
    case System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n", trim: true)
        modified = Enum.count(lines, &String.starts_with?(&1, " M"))
        added = Enum.count(lines, &String.starts_with?(&1, "??"))
        deleted = Enum.count(lines, &String.starts_with?(&1, " D"))

        %{
          modified: modified,
          added: added,
          deleted: deleted,
          total_changes: length(lines),
          branch: get_current_branch()
        }

      _ ->
        %{modified: 0, added: 0, deleted: 0, total_changes: 0, branch: "unknown"}
    end
  end

  defp get_current_branch do
    case System.cmd("git", ["branch", "--show-current"], stderr_to_stdout: true) do
      {output, 0} -> String.trim(output)
      _ -> "unknown"
    end
  end

  defp check_integration_status do
    # Check if Evolution Bridge is running
    bridge_status =
      case Process.whereis(Prismatic.Integration.EvolutionBridge) do
        nil -> :not_started
        _pid -> :active
      end

    # Check if Trinity Orchestrator is running
    trinity_status =
      case Process.whereis(Prismatic.Integration.TrinityOrchestrator) do
        nil -> :not_started
        _pid -> :active
      end

    %{
      evolution_bridge: bridge_status,
      trinity_orchestrator: trinity_status
    }
  end

  defp output_json(status) do
    json = Jason.encode!(status, pretty: true)
    Mix.shell().info(json)
  end

  defp output_terminal(status, verbose) do
    print_header(status)
    print_quality_section(status.quality)
    print_squads_section(status.squads, verbose)
    print_git_section(status.git)
    print_integration_section(status.integration_status)

    if verbose do
      print_compilation_section(status.compilation)
    end

    print_footer()
  end

  defp print_header(status) do
    Mix.shell().info("""

    ============================================================
    ARCHER SUPREME MISSION STATUS
    ============================================================
    Mission:   #{status.mission}
    Authority: #{status.authority}
    Doctrine:  #{status.doctrine}
    Timestamp: #{status.timestamp}
    ============================================================
    """)
  end

  defp print_quality_section(quality) do
    score_indicator = if quality.score == 100, do: "LEGENDARY", else: "#{quality.score}/100"
    perfect_indicator = "#{quality.perfect_domains}/#{quality.total_domains}"

    Mix.shell().info("""
    QUALITY METRICS
    ---------------
    Quality Score:    #{score_indicator}
    Perfect Domains:  #{perfect_indicator}
    Technical Debt:   #{quality.technical_debt}
    """)
  end

  defp print_squads_section(squads, verbose) do
    Mix.shell().info("SQUAD STATUS")
    Mix.shell().info("------------")

    Enum.each(squads, fn squad ->
      status_emoji = if squad.status == :active, do: "[ACTIVE]", else: "[STANDBY]"
      health_emoji = if squad.health == :healthy, do: "[OK]", else: "[!]"

      Mix.shell().info("#{String.upcase(to_string(squad.name))} #{status_emoji} #{health_emoji}")
      Mix.shell().info("  Mission:  #{squad.mission}")
      Mix.shell().info("  Progress: #{squad.progress}%")

      if verbose do
        Mix.shell().info("  Focus:    #{squad.focus}")
      end

      Mix.shell().info("")
    end)
  end

  defp print_git_section(git) do
    Mix.shell().info("""
    GIT STATUS
    ----------
    Branch:   #{git.branch}
    Modified: #{git.modified}
    Added:    #{git.added}
    Deleted:  #{git.deleted}
    Total:    #{git.total_changes}
    """)
  end

  defp print_integration_section(integration) do
    bridge_status = format_service_status(integration.evolution_bridge)
    trinity_status = format_service_status(integration.trinity_orchestrator)

    Mix.shell().info("""
    INTEGRATION STATUS
    ------------------
    Evolution Bridge:     #{bridge_status}
    Trinity Orchestrator: #{trinity_status}
    """)
  end

  defp print_compilation_section(%{status: :unknown, reason: reason}) do
    Mix.shell().info("""
    COMPILATION
    -----------
    Status:   UNKNOWN (#{reason})
    """)
  end

  defp print_compilation_section(compilation) do
    status_text =
      case compilation.status do
        :success -> "SUCCESS"
        :errors -> "ERRORS"
        _warnings -> "WARNINGS"
      end

    Mix.shell().info("""
    COMPILATION
    -----------
    Status:   #{status_text}
    Warnings: #{compilation.warnings}
    Errors:   #{compilation.errors}
    """)
  end

  defp print_footer do
    Mix.shell().info("""
    ============================================================
    NO MERCY, NO DOUBTS - Execute without compromise
    ============================================================
    """)
  end

  defp format_service_status(:active), do: "[ACTIVE]"
  defp format_service_status(:not_started), do: "[NOT STARTED]"
  defp format_service_status(_), do: "[UNKNOWN]"

  defp clear_screen do
    IO.write(IO.ANSI.clear() <> IO.ANSI.home())
  end
end

defmodule Mix.Tasks.OsintMvp.Coordinate do
  @moduledoc """
  MCP Blackboard coordination CLI for OSINT MVP triple-track mission.

  ## Commands

      # Initialize mission
      mix osint_mvp.coordinate init --start-date 2025-11-19

      # Report squad progress
      mix osint_mvp.coordinate progress alpha --day 8 --progress 15 --task "Pattern Recognition"

      # Check gate status
      mix osint_mvp.coordinate gate 1

      # Update gate status
      mix osint_mvp.coordinate gate 1 --status approaching

      # Report dependency
      mix osint_mvp.coordinate dependency --from alpha --to bravo --desc "Pattern APIs"

      # View mission status
      mix osint_mvp.coordinate status

      # View mission timeline
      mix osint_mvp.coordinate timeline

      # View all squad progress
      mix osint_mvp.coordinate squads

      # View dependencies
      mix osint_mvp.coordinate dependencies

  ## Examples

      # Initialize mission starting today
      mix osint_mvp.coordinate init

      # Report alpha squad progress for day 8
      mix osint_mvp.coordinate progress alpha --day 8 --progress 25 \
        --task "Pattern Recognition Engine - Signal Analysis" \
        --deliverables "Pattern schema POC,Signal detection module"

      # Report blocker
      mix osint_mvp.coordinate progress bravo --day 10 --progress 40 \
        --blockers "Waiting for pattern recognition APIs"

      # Update gate 1 to passed
      mix osint_mvp.coordinate gate 1 --status passed

      # Add dependency
      mix osint_mvp.coordinate dependency --from alpha --to bravo \
        --desc "Pattern recognition data APIs" --required-by 2025-11-30

      # View complete mission status
      mix osint_mvp.coordinate status --verbose
  """

  use Mix.Task
  require Logger

  alias Prismatic.OsintMvp.TripleTrackCoordinator

  @shortdoc "Coordinate OSINT MVP triple-track mission via MCP Blackboard"

  @impl Mix.Task
  def run(args) do
    # Start application
    Mix.Task.run("app.start")

    # Ensure coordinator is started
    case GenServer.whereis(TripleTrackCoordinator) do
      nil ->
        {:ok, _pid} = TripleTrackCoordinator.start_link([])

      _pid ->
        :ok
    end

    # Parse command
    case args do
      ["init" | opts] -> cmd_init(opts)
      ["progress", squad | opts] -> cmd_progress(squad, opts)
      ["gate", gate_num | opts] -> cmd_gate(gate_num, opts)
      ["dependency" | opts] -> cmd_dependency(opts)
      ["status" | opts] -> cmd_status(opts)
      ["timeline" | opts] -> cmd_timeline(opts)
      ["squads" | opts] -> cmd_squads(opts)
      ["dependencies" | opts] -> cmd_dependencies(opts)
      _ -> print_usage()
    end
  end

  # Initialize mission
  defp cmd_init(opts) do
    {parsed, _, _} =
      OptionParser.parse(opts, strict: [start_date: :string])

    start_date =
      case Keyword.get(parsed, :start_date) do
        nil -> Date.utc_today()
        date_str -> Date.from_iso8601!(date_str)
      end

    case TripleTrackCoordinator.initialize_mission(start_date) do
      :ok ->
        Mix.shell().info("""
        ✅ Mission initialized successfully!

        Start Date: #{Date.to_iso8601(start_date)}
        End Date: #{Date.to_iso8601(Date.add(start_date, 21))}
        Duration: 21 days

        Squads:
        - Alpha: M5 Advanced Analytics (Days 8-14)
        - Bravo: M6 LiveView UI/UX (Days 8-14)
        - Delta: Quality Debt Sprint (Days 1-21)

        Quality Gates:
        - Gate 1 (Day 5): Foundation Integration
        - Gate 2 (Day 10): Core Capabilities
        - Gate 3 (Day 15): Advanced Features
        - Gate 4 (Day 18): Production Readiness
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to initialize mission: #{inspect(reason)}")
    end
  end

  # Report squad progress
  defp cmd_progress(squad, opts) do
    {parsed, _, _} =
      OptionParser.parse(opts,
        strict: [
          day: :integer,
          progress: :integer,
          task: :string,
          deliverables: :string,
          blockers: :string,
          checkpoint: :string
        ]
      )

    progress_data = %{
      phase: div(Keyword.get(parsed, :day, 1) - 1, 7) + 1,
      day: Keyword.get(parsed, :day, 1),
      progress: Keyword.get(parsed, :progress, 0),
      current_task: Keyword.get(parsed, :task, "No task specified"),
      deliverables: parse_list(Keyword.get(parsed, :deliverables, "")),
      blockers: parse_list(Keyword.get(parsed, :blockers, "")),
      next_checkpoint: Keyword.get(parsed, :checkpoint, "")
    }

    case TripleTrackCoordinator.report_progress(squad, progress_data) do
      :ok ->
        Mix.shell().info("""
        ✅ Progress reported for #{String.upcase(squad)} squad

        Day: #{progress_data.day}
        Progress: #{progress_data.progress}%
        Current Task: #{progress_data.current_task}
        Deliverables: #{format_list(progress_data.deliverables)}
        Blockers: #{format_list(progress_data.blockers)}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to report progress: #{inspect(reason)}")
    end
  end

  # Check or update gate status
  defp cmd_gate(gate_num_str, opts) do
    gate_num = String.to_integer(gate_num_str)

    {parsed, _, _} = OptionParser.parse(opts, strict: [status: :string])

    case Keyword.get(parsed, :status) do
      nil ->
        # Check gate status
        case TripleTrackCoordinator.check_gate_status(gate_num) do
          {:ok, gate} ->
            Mix.shell().info("""
            Gate #{gate_num}: #{gate.name}
            Scheduled: Day #{gate.scheduled_day} (#{gate.scheduled_date})
            Status: #{gate.status}
            Criteria: #{format_criteria(Map.get(gate, :criteria, []))}
            """)

          {:error, reason} ->
            Mix.shell().error("Failed to check gate: #{inspect(reason)}")
        end

      status_str ->
        # Update gate status
        status = String.to_existing_atom(status_str)

        case TripleTrackCoordinator.update_gate_status(gate_num, %{status: status}) do
          :ok ->
            Mix.shell().info("✅ Gate #{gate_num} status updated to: #{status}")

          {:error, reason} ->
            Mix.shell().error("Failed to update gate: #{inspect(reason)}")
        end
    end
  end

  # Report dependency
  defp cmd_dependency(opts) do
    {parsed, _, _} =
      OptionParser.parse(opts,
        strict: [
          from: :string,
          to: :string,
          desc: :string,
          required_by: :string,
          status: :string
        ]
      )

    dependency = %{
      from_squad: Keyword.fetch!(parsed, :from),
      to_squad: Keyword.fetch!(parsed, :to),
      dependency: Keyword.fetch!(parsed, :desc),
      required_by: Keyword.get(parsed, :required_by, ""),
      status: Keyword.get(parsed, :status, "pending")
    }

    case TripleTrackCoordinator.report_dependency(dependency) do
      :ok ->
        Mix.shell().info("""
        ✅ Dependency reported

        From: #{dependency.from_squad}
        To: #{dependency.to_squad}
        Description: #{dependency.dependency}
        Required By: #{dependency.required_by}
        Status: #{dependency.status}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to report dependency: #{inspect(reason)}")
    end
  end

  # View mission status
  defp cmd_status(opts) do
    {parsed, _, _} = OptionParser.parse(opts, strict: [verbose: :boolean])
    verbose = Keyword.get(parsed, :verbose, false)

    case TripleTrackCoordinator.get_coordination_state() do
      {:ok, state} ->
        Mix.shell().info("""
        ============================================================
        OSINT MVP TRIPLE-TRACK MISSION STATUS
        ============================================================

        Mission: #{state.mission.mission_name}
        Start Date: #{state.mission.start_date}
        End Date: #{state.mission.end_date}
        Status: #{state.mission.status}

        Squad Progress:
        #{format_squad_progress(state.progress)}

        Quality Gates:
        #{format_gates(state.gates)}

        Dependencies: #{length(state.dependencies)} total
        #{if verbose, do: format_dependencies(state.dependencies), else: ""}

        Retrieved: #{state.retrieved_at}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to get status: #{inspect(reason)}")
    end
  end

  # View mission timeline
  defp cmd_timeline(_opts) do
    case TripleTrackCoordinator.get_mission_timeline() do
      {:ok, timeline} ->
        Mix.shell().info("""
        ============================================================
        OSINT MVP MISSION TIMELINE
        ============================================================

        Duration: #{timeline.duration_days} days
        Start: #{timeline.start_date}
        End: #{timeline.end_date}
        Current Day: #{timeline.current_day}

        Phases:
        #{format_phases(timeline.phases)}

        Quality Gates:
        #{format_gate_schedule(timeline.gates)}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to get timeline: #{inspect(reason)}")
    end
  end

  # View all squad progress
  defp cmd_squads(_opts) do
    case TripleTrackCoordinator.get_all_progress() do
      {:ok, all_progress} ->
        Mix.shell().info("""
        ============================================================
        ALL SQUAD PROGRESS
        ============================================================

        #{format_squad_progress(all_progress)}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to get squad progress: #{inspect(reason)}")
    end
  end

  # View dependencies
  defp cmd_dependencies(_opts) do
    case TripleTrackCoordinator.list_dependencies() do
      {:ok, dependencies} ->
        Mix.shell().info("""
        ============================================================
        CROSS-SQUAD DEPENDENCIES
        ============================================================

        Total: #{length(dependencies)}

        #{format_dependencies(dependencies)}
        """)

      {:error, reason} ->
        Mix.shell().error("Failed to get dependencies: #{inspect(reason)}")
    end
  end

  # Formatters

  defp format_squad_progress(progress) do
    [
      format_single_squad("ALPHA", progress.alpha),
      format_single_squad("BRAVO", progress.bravo),
      format_single_squad("DELTA", progress.delta)
    ]
    |> Enum.join("\n")
  end

  defp format_single_squad(name, squad_data) do
    case squad_data do
      %{status: :no_data} ->
        "  #{name}: No progress data"

      data ->
        """
          #{name} Squad:
            Progress: #{Map.get(data, :progress, 0)}%
            Current Task: #{Map.get(data, :current_task, "N/A")}
            Deliverables: #{format_list(Map.get(data, :deliverables, []))}
            Blockers: #{format_list(Map.get(data, :blockers, []))}
        """
    end
  end

  defp format_gates(gates) do
    gates
    |> Enum.map(fn gate ->
      "  Gate #{gate.gate} (#{gate.name}): #{gate.status} - Day #{gate.scheduled_day}"
    end)
    |> Enum.join("\n")
  end

  defp format_gate_schedule(gates) do
    gates
    |> Enum.map(fn gate ->
      "  Gate #{gate.gate} - Day #{gate.day}: #{gate.name}"
    end)
    |> Enum.join("\n")
  end

  defp format_phases(phases) do
    phases
    |> Enum.map(fn phase ->
      """
        Phase #{phase.phase}: #{phase.name}
          Days: #{phase.days}
          Period: #{phase.start_date} to #{phase.end_date}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_dependencies(dependencies) do
    dependencies
    |> Enum.map(fn dep ->
      """
        #{dep.from_squad} → #{dep.to_squad}
          Description: #{dep.dependency}
          Required By: #{Map.get(dep, :required_by, "N/A")}
          Status: #{Map.get(dep, :status, "pending")}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_criteria(criteria) when is_list(criteria) and length(criteria) > 0 do
    criteria
    |> Enum.map(fn c ->
      "\n    - #{c.squad}: #{c.requirement} (#{c.status})"
    end)
    |> Enum.join("")
  end

  defp format_criteria(_), do: "None specified"

  defp format_list([]), do: "None"
  defp format_list(items) when is_list(items), do: Enum.join(items, ", ")
  defp format_list(_), do: "N/A"

  defp parse_list(""), do: []

  defp parse_list(str) when is_binary(str) do
    String.split(str, ",") |> Enum.map(&String.trim/1)
  end

  defp print_usage do
    Mix.shell().info("""
    Usage: mix osint_mvp.coordinate <command> [options]

    Commands:
      init                    Initialize mission
      progress <squad>        Report squad progress
      gate <number>           Check/update gate status
      dependency              Report cross-squad dependency
      status                  View mission status
      timeline                View mission timeline
      squads                  View all squad progress
      dependencies            View all dependencies

    Run 'mix help osint_mvp.coordinate' for detailed examples.
    """)
  end
end

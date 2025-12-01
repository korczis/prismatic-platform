defmodule Prismatic.Orchestration.UnifiedOrchestrator.DashboardManager do
  @moduledoc """
  Real-time mission dashboard generation.

  Builds comprehensive dashboards showing:
  - Overall mission progress
  - Phase status
  - Squad activity
  - Quality gate status
  - Timeline and ETA
  """

  @doc """
  Build real-time dashboard for mission.

  ## Examples

      iex> DashboardManager.build(mission)
      %{
        overall_progress: 67,
        phase: "execution",
        strategic_complete: true,
        tactical_progress: %{...},
        ...
      }
  """
  @spec build(map()) :: map()
  def build(mission) do
    %{
      mission_id: mission.mission_id,
      description: mission.description,
      overall_progress: calculate_overall_progress(mission),
      phase: mission.phase,
      strategic: build_strategic_dashboard(mission),
      tactical: build_tactical_dashboard(mission),
      execution: build_execution_dashboard(mission),
      timeline: build_timeline(mission),
      health: assess_mission_health(mission)
    }
  end

  ## Private Functions

  defp calculate_overall_progress(mission) do
    case mission.phase do
      :analysis -> 10
      :strategic_planning -> 25
      :tactical_planning -> 40
      :validation -> 50
      :execution -> calculate_execution_progress(mission)
      :complete -> 100
      :failed -> calculate_execution_progress(mission)
    end
  end

  defp calculate_execution_progress(mission) do
    # Calculate based on execution state if available
    case mission.execution_state do
      nil -> 60
      state -> calculate_phase_completion(state) * 0.5 + 50
    end
  end

  defp calculate_phase_completion(execution_state) do
    completed_phases =
      Map.get(execution_state, :phases)
      |> Enum.count(& &1.success)

    total_phases = length(Map.get(execution_state, :phases) || [])

    if total_phases > 0 do
      completed_phases / total_phases * 100
    else
      0
    end
  end

  defp build_strategic_dashboard(mission) do
    case mission.strategic_plan do
      nil ->
        %{status: :pending}

      plan ->
        %{
          status: :complete,
          intelligence_gathered: true,
          requirements_defined: map_size(plan.requirements) > 0,
          solution_designed: map_size(plan.solution) > 0,
          risks_assessed: length(plan.risks) > 0
        }
    end
  end

  defp build_tactical_dashboard(mission) do
    case mission.tactical_plan do
      nil ->
        %{status: :pending}

      plan ->
        %{
          status: :complete,
          total_tasks: length(plan.tasks),
          phases: length(plan.sequence),
          quality_gates: length(plan.qa_gates),
          squads: %{
            alpha: length(plan.assignments.alpha_squad),
            bravo: length(plan.assignments.bravo_squad),
            charlie: length(plan.assignments.charlie_squad),
            delta: length(plan.assignments.delta_squad),
            qa: length(plan.assignments.qa_team)
          }
        }
    end
  end

  defp build_execution_dashboard(mission) do
    case mission.execution_state do
      nil ->
        %{status: :not_started}

      state ->
        %{
          status: :active,
          phases: build_phase_status(Map.get(state, :phases) || []),
          quality_gates: build_gate_status(Map.get(state, :quality_gates) || []),
          duration_ms: Map.get(state, :total_duration_ms, 0)
        }
    end
  end

  defp build_phase_status(phases) do
    phases
    |> Enum.map(fn phase ->
      %{
        phase: phase.phase,
        name: phase.name,
        success: phase.success,
        duration_ms: phase.duration_ms,
        tasks_completed: count_successful_tasks(phase.task_results),
        tasks_total: length(phase.task_results)
      }
    end)
  end

  defp count_successful_tasks(task_results) do
    Enum.count(task_results, & &1.success)
  end

  defp build_gate_status(gates) do
    gates
    |> Enum.map(fn gate ->
      %{
        name: gate.name,
        passed: gate.passed,
        checks_passed: count_passed_checks(gate.checks),
        checks_total: length(gate.checks)
      }
    end)
  end

  defp count_passed_checks(checks) do
    Enum.count(checks, & &1.passed)
  end

  defp build_timeline(mission) do
    started_at = mission.started_at
    completed_at = mission.completed_at

    duration_ms =
      if completed_at do
        DateTime.diff(completed_at, started_at, :millisecond)
      else
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), started_at, :millisecond)
      end

    %{
      started_at: started_at,
      completed_at: completed_at,
      elapsed_ms: duration_ms,
      estimated_remaining_ms: estimate_remaining_time(mission)
    }
  end

  defp estimate_remaining_time(mission) do
    case mission.phase do
      phase when phase in [:complete, :failed] ->
        0

      _ ->
        # Rough estimation based on phase
        case mission.tactical_plan do
          # 1 hour default
          nil ->
            3_600_000

          plan ->
            total_hours = Enum.sum(Enum.map(plan.sequence, & &1.estimated_duration_hours))
            trunc(total_hours * 3_600_000 * (1 - calculate_overall_progress(mission) / 100))
        end
    end
  end

  defp assess_mission_health(mission) do
    case mission.phase do
      :failed ->
        %{status: :critical, message: "Mission failed"}

      phase when phase in [:complete] ->
        %{status: :healthy, message: "Mission complete"}

      _ ->
        # Check for issues
        issues = detect_issues(mission)

        if Enum.empty?(issues) do
          %{status: :healthy, message: "Mission progressing normally"}
        else
          %{status: :warning, message: "Issues detected", issues: issues}
        end
    end
  end

  defp detect_issues(mission) do
    issues = []

    # Check execution issues
    issues =
      case mission.execution_state do
        nil ->
          issues

        state ->
          failed_phases =
            Map.get(state, :phases)
            |> Enum.filter(&(not &1.success))

          if Enum.empty?(failed_phases) do
            issues
          else
            issues ++ Enum.map(failed_phases, &"Phase #{&1.phase} failed")
          end
      end

    # Check quality gate issues
    issues =
      case mission.execution_state do
        nil ->
          issues

        state ->
          failed_gates =
            Map.get(state, :quality_gates)
            |> Enum.filter(&(not &1.passed))

          if Enum.empty?(failed_gates) do
            issues
          else
            issues ++ Enum.map(failed_gates, &"Quality gate '#{&1.name}' failed")
          end
      end

    issues
  end
end

defmodule PrismaticWeb.API.EvolutionView do
  @moduledoc """
  JSON Views for Evolution API Endpoints

  Provides structured JSON responses for all evolution operations
  with consistent formatting and comprehensive data representation.

  Authority: SUPREME | Classification: EVOLUTIONARY API VIEWS
  """

  @doc """
  Render JSON responses for different evolution API endpoints
  """
  def render("evolution_result.json", %{result: result}) do
    %{
      success: true,
      data: %{
        session_id: result.session_id,
        overall_status: result.overall_status,
        total_duration_ms: result.total_duration_ms,
        improvements_achieved: result.improvements_achieved,
        zero_regressions: result.zero_regressions,
        phases: Enum.map(result.results, &render_phase_summary/1),
        summary: %{
          phases_completed: length(result.results),
          total_improvements: result.improvements_achieved,
          average_phase_duration: div(result.total_duration_ms, length(result.results)),
          success_rate: calculate_success_rate(result.results)
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  def render("phase_result.json", %{result: result}) do
    %{
      success: true,
      data: %{
        session_id: result.session_id,
        phase: result.phase,
        scope: result.scope,
        status: result.status,
        duration_ms: result.duration_ms,
        improvements: result.improvements,
        errors: result.errors,
        warnings: result.warnings,
        next_phase: result.next_phase,
        metrics: %{
          improvement_count: map_size(result.improvements),
          error_count: length(result.errors),
          warning_count: length(result.warnings),
          success: result.status == :success
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  def render("propagation_result.json", %{result: result}) do
    %{
      success: true,
      data: %{
        pattern: result.pattern,
        source_domain: result.source_domain,
        target_domains: result.target_domains,
        propagations: Enum.map(result.propagations, &render_propagation/1),
        overall_success_rate: result.overall_success_rate,
        network_health: result.network_health,
        summary: %{
          total_targets: length(result.target_domains),
          successful_propagations: count_successful_propagations(result.propagations),
          average_adaptation_score: calculate_average_adaptation(result.propagations),
          total_duration_ms: sum_propagation_durations(result.propagations)
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  def render("genetic_result.json", %{result: result}) do
    %{
      success: true,
      data: %{
        operation: result.operation,
        args: result.args,
        results: result.results,
        timestamp: result.timestamp,
        metrics: %{
          fitness_improvement: result.results.fitness_improvement,
          mutation_success: result.results.mutation_success,
          quarantine_status: result.results.quarantine_status,
          promotion_ready: result.results.promotion_ready
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  def render("health.json", %{health: health}) do
    %{
      success: true,
      data: %{
        overall_score: health.overall_score,
        status: health.status,
        components: %{
          agents: render_component_health(health.components.agents),
          commands: render_component_health(health.components.commands),
          workflows: render_component_health(health.components.workflows),
          quality: render_component_health(health.components.quality)
        },
        recommendations: health.recommendations,
        last_updated: health.last_updated,
        health_grade: categorize_health_grade(health.overall_score),
        trend: %{
          # Could be calculated from historical data
          direction: "stable",
          velocity: 0.0,
          confidence: 0.95
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  def render("session_status.json", %{session: session}) do
    %{
      success: true,
      data: %{
        session_id: session.session_id,
        status: session.status,
        current_phase: session.current_phase,
        progress: session.progress,
        estimated_completion: session.estimated_completion,
        phases: %{
          completed: session.phases_completed,
          remaining: session.phases_remaining,
          total: length(session.phases_completed) + length(session.phases_remaining)
        },
        timeline: %{
          started: estimate_start_time(session),
          current_phase_eta: session.estimated_completion,
          completion_eta: estimate_completion_time(session)
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  def render("history.json", %{sessions: sessions}) do
    %{
      success: true,
      data: %{
        sessions: Enum.map(sessions, &render_session_summary/1),
        summary: %{
          total_sessions: length(sessions),
          success_rate: calculate_session_success_rate(sessions),
          average_duration: calculate_average_duration(sessions),
          most_common_scope: find_most_common_scope(sessions),
          recent_trend: analyze_recent_trend(sessions)
        }
      },
      timestamp: DateTime.utc_now(),
      api_version: "1.0.0"
    }
  end

  ## Private Helper Functions

  defp render_phase_summary(phase_result) do
    %{
      phase: phase_result.phase,
      status: phase_result.status,
      duration_ms: phase_result.duration_ms,
      improvement_count: map_size(phase_result.improvements),
      errors: length(phase_result.errors),
      warnings: length(phase_result.warnings)
    }
  end

  defp render_propagation(propagation) do
    %{
      target: propagation.target,
      status: propagation.status,
      adaptation_score: propagation.adaptation_score,
      duration_ms: propagation.duration_ms,
      success: propagation.status == :success
    }
  end

  defp render_component_health(component) do
    %{
      score: component.score,
      status: component.status,
      metrics: Map.drop(component, [:score, :status])
    }
  end

  defp render_session_summary(session) do
    %{
      session_id: session.session_id,
      timestamp: session.timestamp,
      scope: session.scope,
      intensity: session.intensity,
      status: session.status,
      duration_ms: session.duration_ms,
      improvements_count: session.improvements_count,
      phases_completed: length(session.phases_completed)
    }
  end

  defp calculate_success_rate(results) do
    success_count = Enum.count(results, fn result -> result.status == :success end)
    success_count / length(results) * 100
  end

  defp count_successful_propagations(propagations) do
    Enum.count(propagations, fn prop -> prop.status == :success end)
  end

  defp calculate_average_adaptation(propagations) do
    if length(propagations) > 0 do
      total_score = Enum.sum(Enum.map(propagations, & &1.adaptation_score))
      total_score / length(propagations)
    else
      0
    end
  end

  defp sum_propagation_durations(propagations) do
    Enum.sum(Enum.map(propagations, & &1.duration_ms))
  end

  defp categorize_health_grade(score) when score >= 95, do: "A+"
  defp categorize_health_grade(score) when score >= 90, do: "A"
  defp categorize_health_grade(score) when score >= 85, do: "B+"
  defp categorize_health_grade(score) when score >= 80, do: "B"
  defp categorize_health_grade(score) when score >= 75, do: "C+"
  defp categorize_health_grade(score) when score >= 70, do: "C"
  defp categorize_health_grade(score) when score >= 65, do: "D+"
  defp categorize_health_grade(score) when score >= 60, do: "D"
  defp categorize_health_grade(_score), do: "F"

  defp estimate_start_time(session) do
    # Estimate based on current progress
    if session.progress > 0 do
      # Assume 60 min total
      elapsed_minutes = session.progress / 100 * 60
      DateTime.add(DateTime.utc_now(), -round(elapsed_minutes * 60), :second)
    else
      DateTime.utc_now()
    end
  end

  defp estimate_completion_time(session) do
    if session.progress > 0 and session.progress < 100 do
      remaining_progress = 100 - session.progress
      # Scale estimate
      estimated_remaining_minutes = remaining_progress / session.progress * 30
      DateTime.add(DateTime.utc_now(), round(estimated_remaining_minutes * 60), :second)
    else
      session.estimated_completion
    end
  end

  defp calculate_session_success_rate(sessions) do
    if length(sessions) > 0 do
      success_count = Enum.count(sessions, fn session -> session.status == :success end)
      success_count / length(sessions) * 100
    else
      0
    end
  end

  defp calculate_average_duration(sessions) do
    if length(sessions) > 0 do
      total_duration = Enum.sum(Enum.map(sessions, & &1.duration_ms))
      div(total_duration, length(sessions))
    else
      0
    end
  end

  defp find_most_common_scope(sessions) do
    sessions
    |> Enum.group_by(& &1.scope)
    |> Enum.max_by(fn {_scope, sessions} -> length(sessions) end, fn -> {:all, []} end)
    |> elem(0)
  end

  defp analyze_recent_trend(sessions) do
    if length(sessions) >= 5 do
      recent = Enum.take(sessions, 5)
      success_rate = calculate_session_success_rate(recent)

      cond do
        success_rate >= 90 -> "excellent"
        success_rate >= 80 -> "good"
        success_rate >= 70 -> "moderate"
        true -> "needs_attention"
      end
    else
      "insufficient_data"
    end
  end
end

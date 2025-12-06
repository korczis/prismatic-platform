defmodule Prismatic.Evolution.Telemetry do
  @moduledoc """
  Evolution Engine telemetry and metrics collection.

  Comprehensive telemetry system for tracking evolution cycles, health scores,
  improvement effectiveness, and system performance impact.
  """

  require Logger

  @type event_name :: [atom()]
  @type measurements :: map()
  @type metadata :: map()

  @doc """
  Initialize evolution telemetry handlers.
  """
  @spec setup() :: :ok
  def setup do
    # Attach handlers for evolution events
    events = [
      [:evolution, :cycle, :started],
      [:evolution, :cycle, :completed],
      [:evolution, :analysis, :started],
      [:evolution, :analysis, :completed],
      [:evolution, :execution, :started],
      [:evolution, :execution, :completed],
      [:evolution, :health, :calculated],
      [:evolution, :improvement, :applied],
      [:evolution, :coordination, :agent_triggered]
    ]

    :telemetry.attach_many(
      "evolution-telemetry-handlers",
      events,
      {__MODULE__, :handle_evolution_event},
      %{}
    )

    Logger.info("📊 Evolution telemetry handlers attached")
    :ok
  end

  @doc """
  Emit evolution cycle started event.
  """
  @spec cycle_started(map(), keyword()) :: :ok
  def cycle_started(session_data, opts \\ []) do
    measurements = %{
      timestamp: System.system_time(:microsecond)
    }

    metadata = %{
      session_id: Map.get(session_data, :id) || session_data["id"],
      mode: Map.get(session_data, :mode) || session_data["mode"] || "full",
      scope: Map.get(session_data, :scope) || session_data["scope"] || ["all"],
      triggered_by:
        Map.get(session_data, :triggered_by) || session_data["triggered_by"] || "manual",
      options: sanitize_opts(opts)
    }

    :telemetry.execute([:evolution, :cycle, :started], measurements, metadata)
  end

  @doc """
  Emit evolution cycle completed event.
  """
  @spec cycle_completed(map(), keyword()) :: :ok
  def cycle_completed(evolution_result, opts \\ []) do
    duration_us = calculate_duration_us(evolution_result)
    health_before = get_health_score(evolution_result, :before)
    health_after = get_health_score(evolution_result, :after)

    measurements = %{
      timestamp: System.system_time(:microsecond),
      duration_microseconds: duration_us,
      duration_milliseconds: div(duration_us, 1000),
      health_score_before: health_before,
      health_score_after: health_after,
      health_improvement: health_after - health_before,
      phases_executed: count_phases_executed(evolution_result),
      successful_phases: count_successful_phases(evolution_result)
    }

    metadata = %{
      session_id: extract_session_id(evolution_result),
      success: Map.get(evolution_result, :success, true),
      mode: Map.get(evolution_result, :mode) || "full",
      recommendations_count: count_recommendations(evolution_result),
      actions_taken: count_actions_taken(evolution_result),
      files_modified: count_files_modified(evolution_result),
      options: sanitize_opts(opts)
    }

    :telemetry.execute([:evolution, :cycle, :completed], measurements, metadata)
  end

  @doc """
  Emit analysis phase events.
  """
  @spec analysis_started(String.t(), keyword()) :: :ok
  def analysis_started(session_id, opts \\ []) do
    measurements = %{timestamp: System.system_time(:microsecond)}

    metadata = %{
      session_id: session_id,
      scope: Keyword.get(opts, :scope, ["all"]),
      skip_tests: Keyword.get(opts, :skip_tests, false)
    }

    :telemetry.execute([:evolution, :analysis, :started], measurements, metadata)
  end

  @spec analysis_completed(String.t(), map(), keyword()) :: :ok
  def analysis_completed(session_id, analysis_result, opts \\ []) do
    measurements = %{
      timestamp: System.system_time(:microsecond),
      duration_microseconds: Map.get(analysis_result, :duration_ms, 0) * 1000,
      health_score: Map.get(analysis_result, :overall_health, 0.0),
      warnings_count: get_warnings_count(analysis_result),
      credo_violations: get_credo_violations_count(analysis_result),
      todo_count: get_todo_count(analysis_result),
      recommendations_count: count_recommendations(analysis_result)
    }

    metadata = %{
      session_id: session_id,
      analysis_scope: extract_analysis_scope(analysis_result),
      quality_gates_passed: check_quality_gates_status(analysis_result),
      options: sanitize_opts(opts)
    }

    :telemetry.execute([:evolution, :analysis, :completed], measurements, metadata)
  end

  @doc """
  Emit execution phase events.
  """
  @spec execution_started(String.t(), map(), keyword()) :: :ok
  def execution_started(session_id, execution_plan, opts \\ []) do
    measurements = %{
      timestamp: System.system_time(:microsecond),
      planned_phases: count_planned_phases(execution_plan),
      planned_actions: count_planned_actions(execution_plan)
    }

    metadata = %{
      session_id: session_id,
      execution_mode: Map.get(execution_plan, :mode) || "automatic",
      rollback_enabled: Keyword.get(opts, :rollback_enabled, true),
      auto_apply: Keyword.get(opts, :auto_apply, false)
    }

    :telemetry.execute([:evolution, :execution, :started], measurements, metadata)
  end

  @spec execution_completed(String.t(), map(), keyword()) :: :ok
  def execution_completed(session_id, execution_result, opts \\ []) do
    measurements = %{
      timestamp: System.system_time(:microsecond),
      duration_microseconds: calculate_execution_duration_us(execution_result),
      phases_completed: count_phases_executed(execution_result),
      actions_completed: count_actions_taken(execution_result),
      success_rate: calculate_success_rate(execution_result)
    }

    metadata = %{
      session_id: session_id,
      overall_success: Map.get(execution_result, :overall_success, false),
      rollback_triggered: Map.get(execution_result, :rollback_triggered, false),
      files_modified: count_files_modified(execution_result),
      backup_created: Map.get(execution_result, :backup_created, false),
      options: sanitize_opts(opts)
    }

    :telemetry.execute([:evolution, :execution, :completed], measurements, metadata)
  end

  @doc """
  Emit health score calculation event.
  """
  @spec health_calculated(String.t(), float(), map()) :: :ok
  def health_calculated(session_id, health_score, health_components) do
    measurements = %{
      timestamp: System.system_time(:microsecond),
      overall_health: health_score,
      compilation_score: Map.get(health_components, :compilation, 0.0),
      credo_score: Map.get(health_components, :credo, 0.0),
      todo_score: Map.get(health_components, :todos, 0.0),
      test_score: Map.get(health_components, :tests, 0.0),
      aiad_score: Map.get(health_components, :aiad, 0.0)
    }

    metadata = %{
      session_id: session_id,
      health_grade: calculate_health_grade(health_score),
      improvement_needed: health_score < 0.8,
      critical_issues: health_score < 0.5
    }

    :telemetry.execute([:evolution, :health, :calculated], measurements, metadata)
  end

  @doc """
  Emit improvement applied event.
  """
  @spec improvement_applied(String.t(), String.t(), map()) :: :ok
  def improvement_applied(session_id, improvement_type, improvement_data) do
    measurements = %{
      timestamp: System.system_time(:microsecond),
      duration_microseconds: Map.get(improvement_data, :duration_ms, 0) * 1000,
      files_affected: Map.get(improvement_data, :files_affected, 0),
      lines_changed: Map.get(improvement_data, :lines_changed, 0)
    }

    metadata = %{
      session_id: session_id,
      improvement_type: improvement_type,
      success: Map.get(improvement_data, :success, false),
      rollback_required: Map.get(improvement_data, :rollback_required, false),
      impact_level: Map.get(improvement_data, :impact_level, "low")
    }

    :telemetry.execute([:evolution, :improvement, :applied], measurements, metadata)
  end

  @doc """
  Emit agent-triggered evolution event.
  """
  @spec agent_triggered(String.t(), String.t(), keyword()) :: :ok
  def agent_triggered(agent_id, session_id, opts \\ []) do
    measurements = %{
      timestamp: System.system_time(:microsecond)
    }

    metadata = %{
      triggering_agent: agent_id,
      session_id: session_id,
      trigger_reason: Keyword.get(opts, :reason, "unknown"),
      agent_authority: Keyword.get(opts, :authority, "unknown"),
      automatic_trigger: Keyword.get(opts, :automatic, false)
    }

    :telemetry.execute([:evolution, :coordination, :agent_triggered], measurements, metadata)
  end

  @doc """
  Get current evolution metrics summary.
  """
  @spec get_metrics_summary() :: map()
  def get_metrics_summary do
    # This would integrate with a metrics store
    # For now, return a sample structure
    %{
      cycles_completed_today: 0,
      average_health_improvement: 0.0,
      average_cycle_duration_ms: 0,
      most_common_improvements: [],
      agent_trigger_frequency: %{},
      quality_trends: %{
        warnings: [],
        violations: [],
        health_scores: []
      }
    }
  end

  # ===========================================================================
  # Telemetry Event Handler
  # ===========================================================================

  @doc false
  def handle_evolution_event(event_name, measurements, metadata, _config) do
    # Log structured event
    Logger.info("📊 Evolution Event", %{
      event: event_name,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Forward to platform telemetry
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "evolution_metrics",
      {:evolution_event, event_name, measurements, metadata}
    )

    # Store metrics (if metrics store available)
    store_metrics(event_name, measurements, metadata)

    # Update real-time dashboards
    update_dashboards(event_name, measurements, metadata)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp sanitize_opts(opts) do
    # Remove sensitive data from telemetry
    opts
    |> Keyword.drop([:passwords, :tokens, :secrets])
    |> Enum.into(%{})
  end

  defp calculate_duration_us(result) do
    case get_in(result, [:summary, :duration_ms]) do
      nil -> 0
      ms when is_integer(ms) -> ms * 1000
      _ -> 0
    end
  end

  defp get_health_score(_result, :before) do
    # Extract initial health score (would come from analysis)
    0.0
  end

  defp get_health_score(result, :after) do
    get_in(result, [:analysis, :overall_health]) || 0.0
  end

  defp count_phases_executed(result) do
    case Map.get(result, :execution) do
      nil -> 0
      execution when is_list(execution) -> length(execution)
      _ -> 0
    end
  end

  defp count_successful_phases(result) do
    case Map.get(result, :execution) do
      nil ->
        0

      execution when is_list(execution) ->
        Enum.count(execution, &(Map.get(&1, :status) == :success))

      _ ->
        0
    end
  end

  defp count_recommendations(result) do
    case get_in(result, [:analysis, :recommendations]) do
      nil -> 0
      recs when is_list(recs) -> length(recs)
      _ -> 0
    end
  end

  defp count_actions_taken(result) do
    case Map.get(result, :execution) do
      nil ->
        0

      execution when is_list(execution) ->
        Enum.reduce(execution, 0, fn phase, acc ->
          acc + length(Map.get(phase, :actions_taken) || [])
        end)

      _ ->
        0
    end
  end

  defp count_files_modified(_result) do
    # Extract file modification count from execution result
    0
  end

  defp extract_session_id(result) do
    Map.get(result, :session_id) || get_in(result, [:analysis, :session_id]) || "unknown"
  end

  defp get_warnings_count(analysis) do
    get_in(analysis, [:compilation, :warning_count]) || 0
  end

  defp get_credo_violations_count(analysis) do
    get_in(analysis, [:credo, :total_issues]) || 0
  end

  defp get_todo_count(analysis) do
    get_in(analysis, [:todos, :total]) || 0
  end

  defp extract_analysis_scope(analysis) do
    # Determine what was analyzed
    initial_scope = []

    analyzed_scope =
      if Map.get(analysis, :compilation), do: ["compilation" | initial_scope], else: initial_scope

    analyzed_scope =
      if Map.get(analysis, :credo), do: ["credo" | analyzed_scope], else: analyzed_scope

    analyzed_scope =
      if Map.get(analysis, :todos), do: ["todos" | analyzed_scope], else: analyzed_scope

    analyzed_scope =
      if Map.get(analysis, :tests), do: ["tests" | analyzed_scope], else: analyzed_scope

    analyzed_scope =
      if Map.get(analysis, :aiad), do: ["aiad" | analyzed_scope], else: analyzed_scope

    analyzed_scope
  end

  defp check_quality_gates_status(analysis) do
    compilation_ok = get_in(analysis, [:compilation, :status]) == :pass
    credo_ok = get_in(analysis, [:credo, :total_issues]) == 0
    tests_ok = get_in(analysis, [:tests, :status]) == :pass

    compilation_ok and credo_ok and tests_ok
  end

  defp count_planned_phases(execution_plan) do
    length(Map.get(execution_plan, :phases) || [])
  end

  defp count_planned_actions(execution_plan) do
    Enum.reduce(Map.get(execution_plan, :phases) || [], 0, fn phase, acc ->
      acc + length(Map.get(phase, :actions) || [])
    end)
  end

  defp calculate_execution_duration_us(result) do
    case Map.get(result, :duration_ms) do
      nil -> 0
      ms when is_integer(ms) -> ms * 1000
      _ -> 0
    end
  end

  defp calculate_success_rate(result) do
    total = count_phases_executed(result)
    successful = count_successful_phases(result)

    if total > 0 do
      successful / total
    else
      0.0
    end
  end

  defp calculate_health_grade(health_score) when is_float(health_score) do
    cond do
      health_score >= 0.95 -> "A+"
      health_score >= 0.90 -> "A"
      health_score >= 0.85 -> "A-"
      health_score >= 0.80 -> "B+"
      health_score >= 0.75 -> "B"
      health_score >= 0.70 -> "B-"
      health_score >= 0.65 -> "C+"
      health_score >= 0.60 -> "C"
      health_score >= 0.55 -> "C-"
      health_score >= 0.50 -> "D"
      true -> "F"
    end
  end

  defp calculate_health_grade(_), do: "N/A"

  defp store_metrics(event_name, _measurements, _metadata) do
    # Integration point for metrics storage (e.g., InfluxDB, Prometheus)
    Logger.debug("📊 Storing metrics: #{inspect(event_name)}")
  end

  defp update_dashboards(event_name, _measurements, _metadata) do
    # Integration point for real-time dashboard updates
    Logger.debug("📊 Updating dashboards: #{inspect(event_name)}")
  end
end

defmodule PrismaticTrinityNexus.Investigation.Status do
  @moduledoc """
  Comprehensive investigation status tracking and reporting.

  Provides real-time status information about all aspects of an ongoing
  investigation, including agent activity, OSINT collection progress,
  AI analysis results, and correlation discoveries.
  """

  alias PrismaticTrinityNexus.{Investigation, OSINTEngine, AIPipeline, AgentOrchestrator}

  @type t :: %__MODULE__{
    investigation_id: String.t(),
    overall_progress: float(),
    phase: Investigation.status(),
    agents: agent_status(),
    osint: osint_status(),
    ai_analysis: ai_status(),
    correlations: correlation_status(),
    timeline: [timeline_event()],
    metrics: metrics(),
    updated_at: DateTime.t()
  }

  @type agent_status :: %{
    deployed: non_neg_integer(),
    active: non_neg_integer(),
    completed: non_neg_integer(),
    failed: non_neg_integer(),
    details: [agent_detail()]
  }

  @type agent_detail :: %{
    id: String.t(),
    name: String.t(),
    status: :initializing | :active | :waiting | :completed | :failed,
    progress: float(),
    current_task: String.t() | nil,
    results_count: non_neg_integer(),
    started_at: DateTime.t(),
    last_activity: DateTime.t()
  }

  @type osint_status :: %{
    sources_total: non_neg_integer(),
    sources_queried: non_neg_integer(),
    sources_completed: non_neg_integer(),
    sources_failed: non_neg_integer(),
    results_count: non_neg_integer(),
    data_volume_mb: float(),
    details: [osint_source_detail()]
  }

  @type osint_source_detail :: %{
    name: String.t(),
    category: String.t(),
    status: :pending | :active | :completed | :failed | :rate_limited,
    results_count: non_neg_integer(),
    query_time_ms: non_neg_integer() | nil,
    last_query: DateTime.t() | nil,
    next_allowed: DateTime.t() | nil
  }

  @type ai_status :: %{
    models_active: [String.t()],
    analyses_completed: non_neg_integer(),
    insights_generated: non_neg_integer(),
    confidence_average: float(),
    processing_queue_size: non_neg_integer(),
    cost_estimate_usd: float(),
    details: [ai_analysis_detail()]
  }

  @type ai_analysis_detail :: %{
    model: String.t(),
    analysis_type: String.t(),
    status: :queued | :processing | :completed | :failed,
    confidence: float() | nil,
    processing_time_ms: non_neg_integer() | nil,
    tokens_used: non_neg_integer() | nil,
    insights_count: non_neg_integer(),
    created_at: DateTime.t()
  }

  @type correlation_status :: %{
    cross_references_found: non_neg_integer(),
    relationship_strength_average: float(),
    domains_connected: non_neg_integer(),
    timeline_events: non_neg_integer(),
    confidence_score: float(),
    details: [correlation_detail()]
  }

  @type correlation_detail :: %{
    type: String.t(),
    source_a: String.t(),
    source_b: String.t(),
    relationship: String.t(),
    strength: float(),
    confidence: float(),
    discovered_at: DateTime.t()
  }

  @type timeline_event :: %{
    timestamp: DateTime.t(),
    type: String.t(),
    source: String.t(),
    description: String.t(),
    importance: :low | :medium | :high | :critical,
    metadata: map()
  }

  @type metrics :: %{
    total_runtime_ms: non_neg_integer(),
    data_processed_mb: float(),
    api_calls_made: non_neg_integer(),
    avg_response_time_ms: float(),
    success_rate_percent: float(),
    cost_estimate_usd: float()
  }

  defstruct [
    :investigation_id,
    :overall_progress,
    :phase,
    :agents,
    :osint,
    :ai_analysis,
    :correlations,
    :timeline,
    :metrics,
    :updated_at
  ]

  @doc """
  Builds comprehensive status for an investigation.

  Gathers real-time status from all subsystems and compiles into
  a unified status report.
  """
  @spec build(Investigation.t()) :: t()
  def build(%Investigation{id: id} = investigation) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    agent_status = build_agent_status(investigation)
    osint_status = build_osint_status(investigation)
    ai_status = build_ai_status(investigation)
    correlation_status = build_correlation_status(investigation)
    timeline = build_timeline(investigation)
    metrics = build_metrics(investigation, now)

    overall_progress = calculate_overall_progress(
      agent_status,
      osint_status,
      ai_status,
      correlation_status
    )

    %__MODULE__{
      investigation_id: id,
      overall_progress: overall_progress,
      phase: investigation.status,
      agents: agent_status,
      osint: osint_status,
      ai_analysis: ai_status,
      correlations: correlation_status,
      timeline: timeline,
      metrics: metrics,
      updated_at: now
    }
  end

  @doc """
  Gets a summary status suitable for dashboard display.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = status) do
    %{
      id: status.investigation_id,
      progress: status.overall_progress,
      phase: status.phase,
      agents_active: status.agents.active,
      sources_completed: status.osint.sources_completed,
      insights_generated: status.ai_analysis.insights_generated,
      correlations_found: status.correlations.cross_references_found,
      runtime_minutes: div(status.metrics.total_runtime_ms, 60_000),
      updated_at: status.updated_at
    }
  end

  # Private helper functions

  defp build_agent_status(investigation) do
    agent_details = AgentOrchestrator.get_agent_status(investigation.id)

    %{
      deployed: length(agent_details),
      active: count_agents_by_status(agent_details, :active),
      completed: count_agents_by_status(agent_details, :completed),
      failed: count_agents_by_status(agent_details, :failed),
      details: agent_details
    }
  end

  defp build_osint_status(investigation) do
    source_details = OSINTEngine.get_source_status(investigation.id)

    %{
      sources_total: length(source_details),
      sources_queried: count_sources_by_status(source_details, [:active, :completed, :failed]),
      sources_completed: count_sources_by_status(source_details, :completed),
      sources_failed: count_sources_by_status(source_details, :failed),
      results_count: sum_source_results(source_details),
      data_volume_mb: calculate_data_volume(source_details),
      details: source_details
    }
  end

  defp build_ai_status(investigation) do
    analysis_details = AIPipeline.get_analysis_status(investigation.id)

    %{
      models_active: get_active_models(analysis_details),
      analyses_completed: count_analyses_by_status(analysis_details, :completed),
      insights_generated: sum_insights_generated(analysis_details),
      confidence_average: calculate_average_confidence(analysis_details),
      processing_queue_size: count_analyses_by_status(analysis_details, [:queued, :processing]),
      cost_estimate_usd: calculate_cost_estimate(analysis_details),
      details: analysis_details
    }
  end

  defp build_correlation_status(_investigation) do
    # In a real implementation, this would query the correlation engine
    %{
      cross_references_found: 0,
      relationship_strength_average: 0.0,
      domains_connected: 0,
      timeline_events: 0,
      confidence_score: 0.0,
      details: []
    }
  end

  defp build_timeline(_investigation) do
    # In a real implementation, this would aggregate timeline events
    # from all sources and analysis results
    []
  end

  defp build_metrics(investigation, now) do
    runtime_ms = case investigation.started_at do
      nil -> 0
      started_at -> DateTime.diff(now, started_at, :millisecond)
    end

    %{
      total_runtime_ms: runtime_ms,
      data_processed_mb: 0.0,  # Would be calculated from actual data
      api_calls_made: 0,       # Would be tracked from OSINT/AI calls
      avg_response_time_ms: 0.0,
      success_rate_percent: 0.0,
      cost_estimate_usd: 0.0
    }
  end

  defp calculate_overall_progress(agent_status, osint_status, ai_status, _correlation_status) do
    # Calculate weighted progress across all subsystems
    agent_progress = safe_divide(agent_status.completed, agent_status.deployed) * 40
    osint_progress = safe_divide(osint_status.sources_completed, osint_status.sources_total) * 40
    ai_progress = if ai_status.analyses_completed > 0, do: 20, else: 0

    min(agent_progress + osint_progress + ai_progress, 100.0)
  end

  defp count_agents_by_status(agents, status) when is_atom(status) do
    Enum.count(agents, &(&1.status == status))
  end

  defp count_sources_by_status(sources, status) when is_atom(status) do
    Enum.count(sources, &(&1.status == status))
  end

  defp count_sources_by_status(sources, statuses) when is_list(statuses) do
    Enum.count(sources, &(&1.status in statuses))
  end

  defp sum_source_results(sources) do
    Enum.sum(Enum.map(sources, & &1.results_count))
  end

  defp calculate_data_volume(_sources) do
    # In a real implementation, this would track actual data volume
    0.0
  end

  defp get_active_models(analyses) do
    analyses
    |> Enum.filter(&(&1.status in [:processing, :completed]))
    |> Enum.map(& &1.model)
    |> Enum.uniq()
  end

  defp count_analyses_by_status(analyses, status) when is_atom(status) do
    Enum.count(analyses, &(&1.status == status))
  end

  defp count_analyses_by_status(analyses, statuses) when is_list(statuses) do
    Enum.count(analyses, &(&1.status in statuses))
  end

  defp sum_insights_generated(analyses) do
    Enum.sum(Enum.map(analyses, & &1.insights_count))
  end

  defp calculate_average_confidence(analyses) do
    confidences =
      analyses
      |> Enum.filter(&(not is_nil(&1.confidence)))
      |> Enum.map(& &1.confidence)

    case confidences do
      [] -> 0.0
      list -> Enum.sum(list) / length(list)
    end
  end

  defp calculate_cost_estimate(_analyses) do
    # In a real implementation, this would calculate based on tokens used
    0.0
  end

  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator
end

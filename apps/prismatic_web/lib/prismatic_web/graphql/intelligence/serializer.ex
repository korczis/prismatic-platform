defmodule PrismaticWeb.GraphQL.Intelligence.Serializer do
  @moduledoc """
  Serializers for GraphQL Intelligence types.
  Converts complex internal structures to GraphQL-compatible formats.
  """

  @doc "Serialize model status for GraphQL"
  def serialize_model_status(status) when is_map(status) do
    %{
      status: Map.get(status, :status, "unknown"),
      models: Map.get(status, :models, %{}),
      timestamp: Map.get(status, :timestamp, DateTime.utc_now())
    }
  end

  @doc "Serialize guardian status for GraphQL"
  def serialize_guardian_status(status) when is_map(status) do
    %{
      active: Map.get(status, :active, false),
      last_check: Map.get(status, :last_check),
      issues_found: Map.get(status, :issues_found, 0)
    }
  end

  @doc "Serialize quality dashboard for GraphQL"
  def serialize_quality_dashboard(metrics) when is_map(metrics) do
    %{
      overall_score: Map.get(metrics, :overall_score, 0),
      domains: Map.get(metrics, :domains, %{}),
      trends: Map.get(metrics, :trends, %{})
    }
  end

  @doc "Serialize trend analysis for GraphQL"
  def serialize_trend_analysis(analysis) when is_map(analysis) do
    %{
      period: Map.get(analysis, :period, "7d"),
      trend_direction: Map.get(analysis, :trend_direction, "stable"),
      data_points: Map.get(analysis, :data_points, [])
    }
  end

  @doc "Serialize domain health for GraphQL"
  def serialize_domain_health(health) when is_map(health) do
    %{
      domain: Map.get(health, :domain, "unknown"),
      status: Map.get(health, :status, "unknown"),
      score: Map.get(health, :score, 0)
    }
  end

  @doc "Serialize healing status for GraphQL"
  def serialize_healing_status(status) when is_map(status) do
    %{
      healing_active: Map.get(status, :healing_active, false),
      current_phase: Map.get(status, :current_phase),
      issues_resolved: Map.get(status, :issues_resolved, 0)
    }
  end

  @doc "Serialize health check for GraphQL"
  def serialize_health_check(status) when is_map(status) do
    %{
      healthy: Map.get(status, :healthy, false),
      checks: Map.get(status, :checks, %{}),
      timestamp: Map.get(status, :timestamp, DateTime.utc_now())
    }
  end

  @doc "Serialize failure engine status for GraphQL"
  def serialize_failure_engine_status(status) when is_map(status) do
    %{
      engine_active: Map.get(status, :engine_active, false),
      patterns_detected: Map.get(status, :patterns_detected, 0),
      predictions_made: Map.get(status, :predictions_made, 0)
    }
  end

  @doc "Serialize healing event for GraphQL"
  def serialize_healing_event(event) when is_map(event) do
    %{
      id: Map.get(event, :id),
      type: Map.get(event, :type, "unknown"),
      timestamp: Map.get(event, :timestamp),
      details: Map.get(event, :details, %{})
    }
  end

  @doc "Serialize pending issue for GraphQL"
  def serialize_pending_issue(issue) when is_map(issue) do
    %{
      id: Map.get(issue, :id),
      severity: Map.get(issue, :severity, "low"),
      description: Map.get(issue, :description, ""),
      created_at: Map.get(issue, :created_at)
    }
  end

  @doc "Serialize failure pattern for GraphQL"
  def serialize_failure_pattern(pattern) when is_map(pattern) do
    %{
      pattern_id: Map.get(pattern, :pattern_id),
      frequency: Map.get(pattern, :frequency, 0),
      severity: Map.get(pattern, :severity, "low"),
      last_seen: Map.get(pattern, :last_seen)
    }
  end

  @doc "Serialize failure prediction for GraphQL"
  def serialize_failure_prediction(prediction) when is_map(prediction) do
    %{
      prediction_id: Map.get(prediction, :prediction_id),
      probability: Map.get(prediction, :probability, 0.0),
      timeframe: Map.get(prediction, :timeframe, "24h"),
      impact: Map.get(prediction, :impact, "low")
    }
  end

  @doc "Serialize anomaly for GraphQL"
  def serialize_anomaly(anomaly) when is_map(anomaly) do
    %{
      anomaly_id: Map.get(anomaly, :anomaly_id),
      type: Map.get(anomaly, :type, "unknown"),
      severity: Map.get(anomaly, :severity, "low"),
      detected_at: Map.get(anomaly, :detected_at)
    }
  end

  @doc "Serialize failure event for GraphQL"
  def serialize_failure_event(event) when is_map(event) do
    %{
      event_id: Map.get(event, :event_id),
      failure_type: Map.get(event, :failure_type, "unknown"),
      occurred_at: Map.get(event, :occurred_at),
      resolution_status: Map.get(event, :resolution_status, "pending")
    }
  end

  @doc "Serialize feature set for GraphQL"
  def serialize_feature_set(features) when is_map(features) do
    %{
      enabled_features: Map.get(features, :enabled_features, []),
      feature_count: Map.get(features, :feature_count, 0),
      last_updated: Map.get(features, :last_updated, DateTime.utc_now())
    }
  end

  def serialize_feature_set(features) when is_list(features) do
    %{
      enabled_features: features,
      feature_count: length(features),
      last_updated: DateTime.utc_now()
    }
  end
end

defmodule PrismaticWeb.GraphQL.Intelligence.Serializer do
  @moduledoc """
  Transforms internal Elixir data structures into GraphQL-compatible maps.

  All serialization is performed in this single module to maintain a clear
  boundary between internal GenServer state representations and the external
  GraphQL API contract. All output maps use camelCase string keys for
  GraphQL convention compliance.
  """

  # ==========================================================================
  # Quality Prediction Serializers
  # ==========================================================================

  @doc "Serialize a quality prediction for GraphQL"
  @spec serialize_prediction(map()) :: map()
  def serialize_prediction(prediction) when is_map(prediction) do
    %{
      "id" => Map.get(prediction, :id),
      "horizon" => serialize_atom(Map.get(prediction, :horizon)),
      "horizonSeconds" => Map.get(prediction, :horizon_seconds),
      "predictedScore" => Map.get(prediction, :predicted_score, 0.0),
      "confidenceIntervals" =>
        prediction
        |> Map.get(:confidence_intervals, [])
        |> Enum.map(&serialize_confidence_interval/1),
      "trend" => serialize_atom(Map.get(prediction, :trend)),
      "featuresUsed" =>
        prediction
        |> Map.get(:features_used, [])
        |> Enum.map(&serialize_atom/1),
      "modelType" => serialize_atom(Map.get(prediction, :model_type)),
      "predictionTime" => serialize_datetime(Map.get(prediction, :prediction_time)),
      "targetTime" => serialize_datetime(Map.get(prediction, :target_time)),
      "alertLevel" => serialize_atom(Map.get(prediction, :alert_level)),
      "recommendations" =>
        prediction
        |> Map.get(:recommendations, [])
        |> Enum.map(&serialize_recommendation/1)
    }
  end

  @doc "Serialize a confidence interval for GraphQL"
  @spec serialize_confidence_interval(map()) :: map()
  def serialize_confidence_interval(interval) when is_map(interval) do
    %{
      "lower" => Map.get(interval, :lower, 0.0),
      "upper" => Map.get(interval, :upper, 0.0),
      "confidence" => Map.get(interval, :confidence, 0.0)
    }
  end

  def serialize_confidence_interval(nil), do: nil

  @doc "Serialize a recommendation for GraphQL"
  @spec serialize_recommendation(map()) :: map()
  def serialize_recommendation(rec) when is_map(rec) do
    %{
      "type" => serialize_atom(Map.get(rec, :type)),
      "priority" => serialize_atom(Map.get(rec, :priority)),
      "message" => Map.get(rec, :message),
      "action" => serialize_atom(Map.get(rec, :action))
    }
  end

  # ==========================================================================
  # Prediction Dashboard & Alert Serializers
  # ==========================================================================

  @doc "Serialize prediction dashboard for GraphQL"
  @spec serialize_prediction_dashboard(map()) :: map()
  def serialize_prediction_dashboard(dashboard) when is_map(dashboard) do
    %{
      "predictions" =>
        dashboard
        |> Map.get(:predictions, [])
        |> Enum.map(&serialize_prediction/1),
      "overallRisk" => serialize_atom(Map.get(dashboard, :overall_risk, :low)),
      "modelAccuracy" => Map.get(dashboard, :model_accuracy, 0.0),
      "lastUpdated" => serialize_datetime(Map.get(dashboard, :last_updated))
    }
  end

  @doc "Serialize alert status for GraphQL"
  @spec serialize_alert_status(map()) :: map()
  def serialize_alert_status(status) when is_map(status) do
    %{
      "level" => serialize_atom(Map.get(status, :level, :normal)),
      "activeAlerts" => Map.get(status, :active_alerts, 0),
      "predictions" =>
        status
        |> Map.get(:predictions, [])
        |> Enum.map(&serialize_prediction/1),
      "lastChanged" => serialize_datetime(Map.get(status, :last_changed))
    }
  end

  # ==========================================================================
  # Feature Set Serializers
  # ==========================================================================

  @doc "Serialize feature set for GraphQL"
  @spec serialize_feature_set(map() | list()) :: map()
  def serialize_feature_set(features) when is_map(features) do
    %{
      "timestamp" => serialize_datetime(Map.get(features, :timestamp)),
      "qualityScore" => Map.get(features, :quality_score),
      "violationCount" => Map.get(features, :violation_count),
      "trendDirection" => serialize_atom(Map.get(features, :trend_direction)),
      "integrationHealth" => Map.get(features, :integration_health),
      "couplingScore" => Map.get(features, :coupling_score),
      "healingRate" => Map.get(features, :healing_rate),
      "failureRate" => Map.get(features, :failure_rate),
      "memoryUsage" => Map.get(features, :memory_usage),
      "processCount" => Map.get(features, :process_count)
    }
  end

  def serialize_feature_set(features) when is_list(features) do
    %{
      "enabledFeatures" => features,
      "featureCount" => length(features),
      "lastUpdated" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # ==========================================================================
  # Model Status Serializer
  # ==========================================================================

  @doc "Serialize model status for GraphQL"
  @spec serialize_model_status(map()) :: map()
  def serialize_model_status(status) when is_map(status) do
    %{
      "status" => serialize_atom(Map.get(status, :status, :unknown)),
      "models" => Map.get(status, :models, %{}),
      "timestamp" => serialize_datetime(Map.get(status, :timestamp))
    }
  end

  # ==========================================================================
  # Guardian Status Serializer
  # ==========================================================================

  @doc "Serialize guardian status for GraphQL"
  @spec serialize_guardian_status(map()) :: map()
  def serialize_guardian_status(status) when is_map(status) do
    %{
      "score" => Map.get(status, :score),
      "level" => serialize_atom(Map.get(status, :level)),
      "lastCheck" => serialize_datetime(Map.get(status, :last_check)),
      "checkCount" => Map.get(status, :check_count, 0),
      "emergencyActive" => Map.get(status, :emergency_active, false),
      "autoEvolutions" => Map.get(status, :auto_evolutions, 0),
      "historyCount" => Map.get(status, :history_count, 0)
    }
  end

  # ==========================================================================
  # Quality Dashboard Serializer
  # ==========================================================================

  @doc "Serialize quality dashboard for GraphQL"
  @spec serialize_quality_dashboard(map()) :: map()
  def serialize_quality_dashboard(metrics) when is_map(metrics) do
    %{
      "qualityScore" => Map.get(metrics, :quality_score, 0),
      "enforcementLevel" => serialize_atom(Map.get(metrics, :enforcement_level)),
      "lastCheck" => serialize_datetime(Map.get(metrics, :last_check)),
      "checkCount" => Map.get(metrics, :check_count, 0),
      "emergencyActive" => Map.get(metrics, :emergency_active, false),
      "autoEvolutions" => Map.get(metrics, :auto_evolutions, 0),
      "violationTrend" => Map.get(metrics, :violation_trend, []),
      "qualityCeiling" => Map.get(metrics, :quality_ceiling),
      "regressionRiskScore" => Map.get(metrics, :regression_risk_score, 0.0),
      "domainHealth" => Map.get(metrics, :domain_health, %{}),
      "lastViolationCount" => Map.get(metrics, :last_violation_count, 0),
      "trendDirection" => serialize_atom(Map.get(metrics, :trend_direction)),
      "predictiveAlerts" => Map.get(metrics, :predictive_alerts, []),
      "ceilingMargin" => Map.get(metrics, :ceiling_margin),
      "healthStatus" => serialize_atom(Map.get(metrics, :health_status)),
      "qualityTrajectory" => serialize_atom(Map.get(metrics, :quality_trajectory)),
      "alertCount" => Map.get(metrics, :alert_count, 0)
    }
  end

  # ==========================================================================
  # Trend Analysis Serializer
  # ==========================================================================

  @doc "Serialize trend analysis for GraphQL"
  @spec serialize_trend_analysis(map()) :: map()
  def serialize_trend_analysis(analysis) when is_map(analysis) do
    %{
      "period" => Map.get(analysis, :period, "7d"),
      "trendDirection" => serialize_atom(Map.get(analysis, :trend_direction, :stable)),
      "dataPoints" => Map.get(analysis, :data_points, [])
    }
  end

  # ==========================================================================
  # Domain Health Serializer
  # ==========================================================================

  @doc "Serialize domain health for GraphQL"
  @spec serialize_domain_health(map()) :: map()
  def serialize_domain_health(health) when is_map(health) do
    %{
      "domain" => Map.get(health, :domain, "unknown"),
      "status" => serialize_atom(Map.get(health, :status, :unknown)),
      "score" => Map.get(health, :score, 0)
    }
  end

  # ==========================================================================
  # Self-Healing Serializers
  # ==========================================================================

  @doc "Serialize healing status for GraphQL"
  @spec serialize_healing_status(map()) :: map()
  def serialize_healing_status(status) when is_map(status) do
    healing_count = Map.get(status, :healing_count, 0)
    success_count = Map.get(status, :success_count, 0)

    success_rate =
      if healing_count > 0,
        do: success_count / healing_count,
        else: 1.0

    started_at = Map.get(status, :started_at, DateTime.utc_now())

    uptime_seconds =
      case started_at do
        %DateTime{} -> DateTime.diff(DateTime.utc_now(), started_at, :second)
        _ -> 0
      end

    %{
      "startedAt" => serialize_datetime(started_at),
      "healthLevel" => serialize_atom(Map.get(status, :health_level)),
      "healthScore" => Map.get(status, :health_score, 0.0),
      "healingMode" => serialize_atom(Map.get(status, :healing_mode)),
      "activeHealings" => Map.get(status, :active_healings, 0),
      "pendingIssuesCount" => status |> Map.get(:pending_issues, []) |> length(),
      "healingCount" => healing_count,
      "successCount" => success_count,
      "failureCount" => Map.get(status, :failure_count, 0),
      "successRate" => success_rate,
      "lastHealthCheck" => serialize_datetime(Map.get(status, :last_health_check)),
      "componentHealth" => Map.get(status, :component_health, %{}),
      "uptimeSeconds" => uptime_seconds
    }
  end

  @doc "Serialize health check for GraphQL"
  @spec serialize_health_check(map()) :: map()
  def serialize_health_check(status) when is_map(status) do
    %{
      "healthy" => Map.get(status, :healthy, false),
      "checks" => Map.get(status, :checks, %{}),
      "timestamp" => serialize_datetime(Map.get(status, :timestamp))
    }
  end

  @doc "Serialize healing event for GraphQL"
  @spec serialize_healing_event(map()) :: map()
  def serialize_healing_event(event) when is_map(event) do
    %{
      "id" => Map.get(event, :id),
      "type" => serialize_atom(Map.get(event, :type, :unknown)),
      "timestamp" => serialize_datetime(Map.get(event, :timestamp)),
      "details" => Map.get(event, :details, %{})
    }
  end

  @doc "Serialize pending issue for GraphQL"
  @spec serialize_pending_issue(map()) :: map()
  def serialize_pending_issue(issue) when is_map(issue) do
    %{
      "id" => Map.get(issue, :id),
      "severity" => serialize_atom(Map.get(issue, :severity, :low)),
      "description" => Map.get(issue, :description, ""),
      "createdAt" => serialize_datetime(Map.get(issue, :created_at))
    }
  end

  # ==========================================================================
  # Failure Engine Serializers
  # ==========================================================================

  @doc "Serialize failure engine status for GraphQL"
  @spec serialize_failure_engine_status(map()) :: map()
  def serialize_failure_engine_status(status) when is_map(status) do
    started_at = Map.get(status, :started_at, DateTime.utc_now())

    uptime_seconds =
      case started_at do
        %DateTime{} -> DateTime.diff(DateTime.utc_now(), started_at, :second)
        _ -> 0
      end

    %{
      "startedAt" => serialize_datetime(started_at),
      "eventCount" => Map.get(status, :event_count, 0),
      "patternCount" => Map.get(status, :pattern_count, 0),
      "predictionCount" => Map.get(status, :prediction_count, 0),
      "lastAnalysis" => serialize_datetime(Map.get(status, :last_analysis)),
      "uptimeSeconds" => uptime_seconds
    }
  end

  @doc "Serialize failure pattern for GraphQL"
  @spec serialize_failure_pattern(map()) :: map()
  def serialize_failure_pattern(pattern) when is_map(pattern) do
    %{
      "id" => Map.get(pattern, :id),
      "name" => Map.get(pattern, :name),
      "category" => serialize_atom(Map.get(pattern, :category)),
      "frequency" => Map.get(pattern, :frequency, 0),
      "lastSeen" => serialize_datetime(Map.get(pattern, :last_seen)),
      "confidence" => Map.get(pattern, :confidence, 0.0),
      "recoveryStrategy" => serialize_atom(Map.get(pattern, :recovery_strategy)),
      "causes" => Map.get(pattern, :causes, []),
      "effects" => Map.get(pattern, :effects, [])
    }
  end

  @doc "Serialize failure prediction for GraphQL"
  @spec serialize_failure_prediction(map()) :: map()
  def serialize_failure_prediction(prediction) when is_map(prediction) do
    %{
      "patternId" => Map.get(prediction, :pattern_id),
      "probability" => Map.get(prediction, :probability, 0.0),
      "estimatedTime" => serialize_datetime(Map.get(prediction, :estimated_time)),
      "confidence" => Map.get(prediction, :confidence, 0.0),
      "recommendedAction" => serialize_atom(Map.get(prediction, :recommended_action)),
      "preventionPossible" => Map.get(prediction, :prevention_possible, false)
    }
  end

  @doc "Serialize anomaly for GraphQL"
  @spec serialize_anomaly(map()) :: map()
  def serialize_anomaly(anomaly) when is_map(anomaly) do
    %{
      "type" => serialize_atom(Map.get(anomaly, :type)),
      "severity" => serialize_atom(Map.get(anomaly, :severity, :low)),
      "description" => Map.get(anomaly, :description, ""),
      "detectedAt" => serialize_datetime(Map.get(anomaly, :detected_at)),
      "deviationScore" => Map.get(anomaly, :z_score, 0.0)
    }
  end

  @doc "Serialize failure event for GraphQL"
  @spec serialize_failure_event(map()) :: map()
  def serialize_failure_event(event) when is_map(event) do
    %{
      "eventId" => Map.get(event, :event_id),
      "failureType" => serialize_atom(Map.get(event, :failure_type, :unknown)),
      "occurredAt" => serialize_datetime(Map.get(event, :occurred_at)),
      "resolutionStatus" => serialize_atom(Map.get(event, :resolution_status, :pending))
    }
  end

  # ==========================================================================
  # Unified Overview Serializer
  # ==========================================================================

  @doc "Serialize unified intelligence overview for GraphQL"
  @spec serialize_overview(map()) :: map()
  def serialize_overview(overview) when is_map(overview) do
    %{
      "qualityPrediction" => Map.get(overview, :quality_prediction),
      "qualityGuardian" => Map.get(overview, :quality_guardian),
      "selfHealing" => Map.get(overview, :self_healing),
      "failureEngine" => Map.get(overview, :failure_engine),
      "systemHealthScore" => Map.get(overview, :system_health_score, 0.0),
      "activeAlertsCount" => Map.get(overview, :active_alerts_count, 0),
      "timestamp" => serialize_datetime(Map.get(overview, :timestamp))
    }
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  @spec serialize_atom(atom() | String.t() | nil) :: String.t() | nil
  defp serialize_atom(nil), do: nil
  defp serialize_atom(atom) when is_atom(atom), do: Atom.to_string(atom)
  defp serialize_atom(str) when is_binary(str), do: str

  @spec serialize_datetime(DateTime.t() | String.t() | nil) :: String.t() | nil
  defp serialize_datetime(nil), do: nil
  defp serialize_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp serialize_datetime(str) when is_binary(str), do: str
end

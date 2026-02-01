defmodule PrismaticWeb.GraphQL.Intelligence.Serializer do
  @moduledoc """
  Transforms internal Elixir data structures into GraphQL-compatible maps.

  All serialization is performed in this single module to maintain a clear
  boundary between internal GenServer state representations and the external
  GraphQL API contract. This ensures:

  1. Internal struct changes do not break the GraphQL API
  2. All DateTime values are consistently formatted as ISO 8601 strings
  3. Atom keys are converted to camelCase string keys for GraphQL conventions
  4. Nil values are preserved (GraphQL nullable fields)
  5. Nested structures are recursively serialized

  ## Naming Convention

  Internal Elixir keys use `snake_case` atoms. GraphQL fields use `camelCase`
  strings. This module handles the translation at the serialization boundary.
  """

  # ==========================================================================
  # Quality Prediction Serializers
  # ==========================================================================

  @doc """
  Serializes a quality prediction from the PredictionEngine.
  """
  @spec serialize_prediction(map()) :: map()
  def serialize_prediction(prediction) when is_map(prediction) do
    %{
      "id" => Map.get(prediction, :id),
      "horizon" => serialize_atom(Map.get(prediction, :horizon)),
      "horizonSeconds" => Map.get(prediction, :horizon_seconds),
      "predictedScore" => Map.get(prediction, :predicted_score),
      "confidenceIntervals" =>
        serialize_list(Map.get(prediction, :confidence_intervals, []), &serialize_confidence_interval/1),
      "trend" => serialize_atom(Map.get(prediction, :trend)),
      "featuresUsed" => serialize_atom_list(Map.get(prediction, :features_used, [])),
      "modelType" => serialize_atom(Map.get(prediction, :model_type)),
      "predictionTime" => serialize_datetime(Map.get(prediction, :prediction_time)),
      "targetTime" => serialize_datetime(Map.get(prediction, :target_time)),
      "alertLevel" => serialize_atom(Map.get(prediction, :alert_level)),
      "recommendations" =>
        serialize_list(Map.get(prediction, :recommendations, []), &serialize_recommendation/1)
    }
  end

  @doc """
  Serializes a confidence interval.
  """
  @spec serialize_confidence_interval(map()) :: map()
  def serialize_confidence_interval(ci) when is_map(ci) do
    %{
      "lower" => Map.get(ci, :lower),
      "upper" => Map.get(ci, :upper),
      "confidence" => Map.get(ci, :confidence)
    }
  end

  @doc """
  Serializes a recommendation.
  """
  @spec serialize_recommendation(map()) :: map()
  def serialize_recommendation(rec) when is_map(rec) do
    %{
      "type" => serialize_atom(Map.get(rec, :type)),
      "priority" => serialize_atom(Map.get(rec, :priority)),
      "message" => Map.get(rec, :message),
      "action" => serialize_atom(Map.get(rec, :action))
    }
  end

  @doc """
  Serializes the complete prediction dashboard.
  """
  @spec serialize_prediction_dashboard(map()) :: map()
  def serialize_prediction_dashboard(dashboard) when is_map(dashboard) do
    %{
      "currentAlertLevel" => serialize_atom(Map.get(dashboard, :current_alert_level)),
      "predictions" =>
        serialize_list(Map.get(dashboard, :predictions, []), &serialize_dashboard_prediction/1),
      "features" => serialize_feature_set(Map.get(dashboard, :features, %{})),
      "scoreHistory" =>
        serialize_list(Map.get(dashboard, :score_history, []), &serialize_score_entry/1),
      "model" => serialize_dashboard_model(Map.get(dashboard, :model, %{})),
      "statistics" => serialize_statistics(Map.get(dashboard, :statistics, %{})),
      "timestamp" => serialize_datetime(Map.get(dashboard, :timestamp))
    }
  end

  @doc """
  Serializes a feature set.
  """
  @spec serialize_feature_set(map()) :: map()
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

  @doc """
  Serializes ML model status.
  """
  @spec serialize_model_status(map()) :: map()
  def serialize_model_status(status) when is_map(status) do
    model_state = Map.get(status, :model_state, %{})

    %{
      "ewmaLevel" => Map.get(model_state, :ewma_level),
      "ewmaTrend" => Map.get(model_state, :ewma_trend),
      "lastUpdate" => serialize_datetime(Map.get(status, :last_update)),
      "trainingSamples" => Map.get(status, :training_samples) || Map.get(model_state, :training_samples),
      "modelAccuracy" => Map.get(status, :model_accuracy) || Map.get(model_state, :model_accuracy),
      "parameters" => Map.get(status, :parameters, %{})
    }
  end

  @doc """
  Serializes alert status.
  """
  @spec serialize_alert_status(map()) :: map()
  def serialize_alert_status(status) when is_map(status) do
    %{
      "level" => serialize_atom(Map.get(status, :level)),
      "predictions" =>
        serialize_list(Map.get(status, :predictions, []), &serialize_prediction/1),
      "criticalPredictions" =>
        serialize_list(Map.get(status, :critical_predictions, []), &serialize_prediction/1),
      "recommendations" =>
        serialize_list(Map.get(status, :recommendations, []), &serialize_recommendation/1),
      "timestamp" => serialize_datetime(Map.get(status, :timestamp))
    }
  end

  # ==========================================================================
  # Quality Guardian Serializers
  # ==========================================================================

  @doc """
  Serializes Quality Floor Guardian status.
  """
  @spec serialize_guardian_status(map()) :: map()
  def serialize_guardian_status(status) when is_map(status) do
    %{
      "score" => Map.get(status, :score),
      "level" => serialize_atom(Map.get(status, :level)),
      "lastCheck" => serialize_datetime(Map.get(status, :last_check)),
      "checkCount" => Map.get(status, :check_count),
      "emergencyActive" => Map.get(status, :emergency_active, false),
      "autoEvolutions" => Map.get(status, :auto_evolutions, 0),
      "historyCount" => Map.get(status, :history_count, 0)
    }
  end

  @doc """
  Serializes comprehensive quality dashboard metrics.
  """
  @spec serialize_quality_dashboard(map()) :: map()
  def serialize_quality_dashboard(metrics) when is_map(metrics) do
    %{
      "qualityScore" => Map.get(metrics, :quality_score),
      "enforcementLevel" => serialize_atom(Map.get(metrics, :enforcement_level)),
      "lastCheck" => serialize_datetime(Map.get(metrics, :last_check)),
      "checkCount" => Map.get(metrics, :check_count),
      "emergencyActive" => Map.get(metrics, :emergency_active, false),
      "autoEvolutions" => Map.get(metrics, :auto_evolutions, 0),
      "violationTrend" => Map.get(metrics, :violation_trend, []),
      "qualityCeiling" => Map.get(metrics, :quality_ceiling),
      "regressionRiskScore" => Map.get(metrics, :regression_risk_score),
      "domainHealth" => Map.get(metrics, :domain_health, %{}),
      "lastViolationCount" => Map.get(metrics, :last_violation_count),
      "trendDirection" => serialize_atom(Map.get(metrics, :trend_direction)),
      "predictiveAlerts" =>
        serialize_list(Map.get(metrics, :predictive_alerts, []), &serialize_predictive_alert/1),
      "ceilingMargin" => Map.get(metrics, :ceiling_margin),
      "healthStatus" => serialize_atom(Map.get(metrics, :health_status)),
      "qualityTrajectory" => serialize_atom(Map.get(metrics, :quality_trajectory)),
      "alertCount" => Map.get(metrics, :alert_count, 0)
    }
  end

  @doc """
  Serializes a predictive alert.
  """
  @spec serialize_predictive_alert(map()) :: map()
  def serialize_predictive_alert(alert) when is_map(alert) do
    %{
      "type" => serialize_atom(Map.get(alert, :type)),
      "severity" => serialize_atom(Map.get(alert, :severity)),
      "message" => Map.get(alert, :message),
      "detectedAt" => serialize_datetime(Map.get(alert, :detected_at))
    }
  end

  @doc """
  Serializes trend analysis.
  """
  @spec serialize_trend_analysis(map()) :: map()
  def serialize_trend_analysis(analysis) when is_map(analysis) do
    %{
      "trendDirection" => serialize_atom(Map.get(analysis, :trend_direction)),
      "regressionRiskScore" => Map.get(analysis, :regression_risk_score),
      "violationHistory" => Map.get(analysis, :violation_history, []),
      "predictiveAlerts" =>
        serialize_list(Map.get(analysis, :predictive_alerts, []), &serialize_predictive_alert/1),
      "recommendation" => Map.get(analysis, :recommendation)
    }
  end

  @doc """
  Serializes domain health data.
  """
  @spec serialize_domain_health(map()) :: map()
  def serialize_domain_health(health) when is_map(health) do
    # Domain health is already a map of domain -> status
    # Serialize atom keys to strings
    Map.new(health, fn {key, value} ->
      {serialize_atom(key), serialize_atom(value)}
    end)
  end

  # ==========================================================================
  # Self-Healing Serializers
  # ==========================================================================

  @doc """
  Serializes self-healing coordinator status.
  """
  @spec serialize_healing_status(map()) :: map()
  def serialize_healing_status(status) when is_map(status) do
    started_at = Map.get(status, :started_at)
    uptime = if started_at, do: DateTime.diff(DateTime.utc_now(), started_at, :second), else: 0

    success_count = Map.get(status, :success_count, 0)
    healing_count = Map.get(status, :healing_count, 0)
    success_rate = if healing_count > 0, do: success_count / healing_count, else: 1.0

    component_health =
      Map.get(status, :component_health, %{})
      |> serialize_component_health_map()

    pending_count =
      case Map.get(status, :pending_issues) do
        issues when is_list(issues) -> length(issues)
        _ -> 0
      end

    %{
      "healthLevel" => serialize_atom(Map.get(status, :health_level)),
      "healthScore" => Map.get(status, :health_score),
      "healingMode" => serialize_atom(Map.get(status, :healing_mode)),
      "activeHealings" => Map.get(status, :active_healings, 0),
      "pendingIssuesCount" => pending_count,
      "healingCount" => healing_count,
      "successCount" => success_count,
      "failureCount" => Map.get(status, :failure_count, 0),
      "successRate" => Float.round(success_rate, 4),
      "lastHealthCheck" => serialize_datetime(Map.get(status, :last_health_check)),
      "componentHealth" => component_health,
      "uptimeSeconds" => uptime
    }
  end

  @doc """
  Serializes health check data.
  """
  @spec serialize_health_check(map()) :: map()
  def serialize_health_check(status) when is_map(status) do
    %{
      "level" => serialize_atom(Map.get(status, :level)),
      "score" => Map.get(status, :score),
      "activeHealings" => Map.get(status, :active_healings),
      "lastCheck" => serialize_datetime(Map.get(status, :last_check)),
      "components" => Map.get(status, :components, %{}),
      "pendingIssues" =>
        serialize_list(Map.get(status, :pending_issues, []), &serialize_pending_issue/1)
    }
  end

  @doc """
  Serializes a healing event.
  """
  @spec serialize_healing_event(map()) :: map()
  def serialize_healing_event(event) when is_map(event) do
    %{
      "id" => Map.get(event, :id),
      "type" => serialize_atom(Map.get(event, :type)),
      "status" => serialize_atom(Map.get(event, :status)),
      "startedAt" => serialize_datetime(Map.get(event, :started_at)),
      "completedAt" => serialize_datetime(Map.get(event, :completed_at)),
      "details" => Map.get(event, :details, %{})
    }
  end

  @doc """
  Serializes a pending issue.
  """
  @spec serialize_pending_issue(map()) :: map()
  def serialize_pending_issue(issue) when is_map(issue) do
    %{
      "id" => Map.get(issue, :id),
      "type" => serialize_atom(Map.get(issue, :type)),
      "severity" => serialize_atom(Map.get(issue, :severity)),
      "description" => Map.get(issue, :description) || Map.get(issue, :message),
      "detectedAt" => serialize_datetime(Map.get(issue, :detected_at) || Map.get(issue, :timestamp)),
      "component" => serialize_atom(Map.get(issue, :component))
    }
  end

  # ==========================================================================
  # Failure Pattern Serializers
  # ==========================================================================

  @doc """
  Serializes Failure Pattern Engine status.
  """
  @spec serialize_failure_engine_status(map()) :: map()
  def serialize_failure_engine_status(status) when is_map(status) do
    started_at = Map.get(status, :started_at)
    uptime = if started_at, do: DateTime.diff(DateTime.utc_now(), started_at, :second), else: 0

    %{
      "eventCount" => Map.get(status, :event_count),
      "patternCount" => Map.get(status, :pattern_count),
      "predictionCount" => Map.get(status, :prediction_count),
      "lastAnalysis" => serialize_datetime(Map.get(status, :last_analysis)),
      "uptimeSeconds" => Map.get(status, :uptime_seconds, uptime)
    }
  end

  @doc """
  Serializes a failure pattern.
  """
  @spec serialize_failure_pattern(map()) :: map()
  def serialize_failure_pattern(pattern) when is_map(pattern) do
    %{
      "id" => Map.get(pattern, :id),
      "name" => Map.get(pattern, :name),
      "category" => serialize_atom(Map.get(pattern, :category)),
      "frequency" => Map.get(pattern, :frequency),
      "lastSeen" => serialize_datetime(Map.get(pattern, :last_seen)),
      "confidence" => Map.get(pattern, :confidence),
      "recoveryStrategy" => serialize_atom(Map.get(pattern, :recovery_strategy)),
      "causes" => Map.get(pattern, :causes, []),
      "effects" => Map.get(pattern, :effects, [])
    }
  end

  @doc """
  Serializes a failure prediction.
  """
  @spec serialize_failure_prediction(map()) :: map()
  def serialize_failure_prediction(prediction) when is_map(prediction) do
    %{
      "patternId" => Map.get(prediction, :pattern_id),
      "probability" => Map.get(prediction, :probability),
      "estimatedTime" => serialize_datetime(Map.get(prediction, :estimated_time)),
      "confidence" => Map.get(prediction, :confidence),
      "recommendedAction" => serialize_atom(Map.get(prediction, :recommended_action)),
      "preventionPossible" => Map.get(prediction, :prevention_possible, false)
    }
  end

  @doc """
  Serializes an anomaly detection result.
  """
  @spec serialize_anomaly(map()) :: map()
  def serialize_anomaly(anomaly) when is_map(anomaly) do
    %{
      "type" => serialize_atom(Map.get(anomaly, :type)),
      "severity" => serialize_atom(Map.get(anomaly, :severity)),
      "description" => Map.get(anomaly, :description),
      "detectedAt" => serialize_datetime(Map.get(anomaly, :detected_at)),
      "deviationScore" => Map.get(anomaly, :deviation_score, Map.get(anomaly, :z_score))
    }
  end

  @doc """
  Serializes a failure event from history.
  """
  @spec serialize_failure_event(map()) :: map()
  def serialize_failure_event(event) when is_map(event) do
    %{
      "id" => Map.get(event, :id),
      "timestamp" => serialize_datetime(Map.get(event, :timestamp)),
      "category" => serialize_atom(Map.get(event, :category)),
      "severity" => serialize_atom(Map.get(event, :severity)),
      "component" => to_string(Map.get(event, :component, "")),
      "errorType" => to_string(Map.get(event, :error_type, "")),
      "message" => Map.get(event, :message, "")
    }
  end

  # ==========================================================================
  # Composite Serializers
  # ==========================================================================

  @doc """
  Serializes the unified intelligence overview.
  """
  @spec serialize_overview(map()) :: map()
  def serialize_overview(overview) when is_map(overview) do
    %{
      "qualityPrediction" =>
        serialize_nullable(Map.get(overview, :quality_prediction), &serialize_prediction_dashboard/1),
      "qualityGuardian" =>
        serialize_nullable(Map.get(overview, :quality_guardian), &serialize_quality_dashboard/1),
      "selfHealing" =>
        serialize_nullable(Map.get(overview, :self_healing), &serialize_healing_status/1),
      "failureEngine" =>
        serialize_nullable(Map.get(overview, :failure_engine), &serialize_failure_engine_status/1),
      "systemHealthScore" => Map.get(overview, :system_health_score, 0.0),
      "activeAlertsCount" => Map.get(overview, :active_alerts_count, 0),
      "timestamp" => Map.get(overview, :timestamp) || DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  @spec serialize_datetime(DateTime.t() | NaiveDateTime.t() | String.t() | nil) ::
          String.t() | nil
  defp serialize_datetime(nil), do: nil
  defp serialize_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp serialize_datetime(%NaiveDateTime{} = ndt), do: NaiveDateTime.to_iso8601(ndt)
  defp serialize_datetime(str) when is_binary(str), do: str
  defp serialize_datetime(_other), do: nil

  @spec serialize_atom(atom() | String.t() | nil) :: String.t() | nil
  defp serialize_atom(nil), do: nil
  defp serialize_atom(atom) when is_atom(atom), do: Atom.to_string(atom)
  defp serialize_atom(str) when is_binary(str), do: str

  @spec serialize_atom_list([atom() | String.t()]) :: [String.t()]
  defp serialize_atom_list(list) when is_list(list) do
    Enum.map(list, &serialize_atom/1)
  end

  @spec serialize_list(list(), (term() -> term())) :: [term()]
  defp serialize_list(nil, _serializer), do: []
  defp serialize_list(list, serializer) when is_list(list) do
    Enum.map(list, serializer)
  end

  @spec serialize_nullable(term(), (term() -> term())) :: term() | nil
  defp serialize_nullable(nil, _serializer), do: nil
  defp serialize_nullable(value, serializer), do: serializer.(value)

  @spec serialize_component_health_map(map()) :: [map()]
  defp serialize_component_health_map(health_map) when is_map(health_map) do
    Enum.map(health_map, fn {name, data} ->
      %{
        "name" => serialize_atom(name),
        "status" => serialize_atom(extract_nested(data, [:status], :unknown)),
        "score" => extract_nested(data, [:score], 0.0),
        "lastCheck" => serialize_datetime(extract_nested(data, [:last_check], nil)),
        "issues" => extract_nested(data, [:issues], [])
      }
    end)
  end

  defp serialize_component_health_map(_), do: []

  @spec serialize_dashboard_prediction(map()) :: map()
  defp serialize_dashboard_prediction(pred) when is_map(pred) do
    confidence_95 = Map.get(pred, :confidence_95, %{})

    %{
      "horizon" => serialize_atom(Map.get(pred, :horizon)),
      "predictedScore" => Map.get(pred, :predicted_score),
      "alertLevel" => serialize_atom(Map.get(pred, :alert_level)),
      "trend" => serialize_atom(Map.get(pred, :trend)),
      "confidence95" => %{
        "lower" => Map.get(confidence_95, :lower, 0),
        "upper" => Map.get(confidence_95, :upper, 100)
      }
    }
  end

  @spec serialize_score_entry(map()) :: map()
  defp serialize_score_entry(entry) when is_map(entry) do
    %{
      "timestamp" => serialize_datetime(Map.get(entry, :timestamp)),
      "score" => Map.get(entry, :score)
    }
  end

  @spec serialize_dashboard_model(map()) :: map()
  defp serialize_dashboard_model(model) when is_map(model) do
    %{
      "accuracy" => Map.get(model, :accuracy),
      "trainingSamples" => Map.get(model, :training_samples),
      "trend" => Map.get(model, :trend)
    }
  end

  @spec serialize_statistics(map()) :: map()
  defp serialize_statistics(stats) when is_map(stats) do
    %{
      "predictionCount" => Map.get(stats, :prediction_count),
      "alertCount" => Map.get(stats, :alert_count),
      "uptimeHours" => Map.get(stats, :uptime_hours)
    }
  end

  @spec extract_nested(term(), [atom()], term()) :: term()
  defp extract_nested(data, keys, default) when is_map(data) do
    Enum.reduce_while(keys, data, fn key, acc ->
      case Map.get(acc, key) do
        nil -> {:halt, default}
        value -> {:cont, value}
      end
    end)
  end

  defp extract_nested(_, _, default), do: default
end

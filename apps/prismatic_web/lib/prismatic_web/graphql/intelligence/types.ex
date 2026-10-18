defmodule PrismaticWeb.GraphQL.Intelligence.Types do
  @moduledoc """
  GraphQL type definitions for the Intelligence systems API.

  Maps Elixir structs and type specifications from the four PrismaticSafety
  GenServer systems into GraphQL-compatible type schemas:

  1. QualityPredictionEngine - ML-based quality score forecasting
  2. QualityFloorGuardian - Autonomous quality monitoring
  3. SelfHealingCoordinator - Platform resilience orchestration
  4. FailurePatternEngine - ML-based failure detection

  ## Type Hierarchy

  ```
  IntelligenceOverview
    +-- QualityPrediction
    |     +-- ConfidenceInterval
    |     +-- Recommendation
    +-- QualityStatus
    |     +-- PredictiveAlert
    |     +-- DomainHealth
    +-- HealingStatus
    |     +-- ComponentHealth
    |     +-- HealingEvent
    +-- FailureStatus
          +-- FailurePattern
          +-- FailurePrediction
          +-- Anomaly
  ```

  All types are pure data structures with no side effects. Resolver modules
  are responsible for populating these types from GenServer calls.
  """

  # ==========================================================================
  # Scalar Types
  # ==========================================================================

  @type graphql_datetime :: String.t()

  # ==========================================================================
  # Enum Types
  # ==========================================================================

  @type prediction_horizon :: :hour_1 | :hour_4 | :hour_24 | :day_7
  @type alert_level :: :optimal | :watch | :warning | :critical | :emergency
  @type trend_direction :: :improving | :stable | :degrading | :critical
  @type enforcement_level :: :optimal | :warning | :critical | :emergency
  @type health_level :: :optimal | :healthy | :degraded | :critical | :emergency
  @type healing_mode :: :autonomous | :supervised | :manual | :emergency
  @type health_status_enum :: :healthy | :warning | :degraded | :critical
  @type severity_level :: :low | :medium | :high | :critical

  @type failure_category ::
          :process_crash
          | :memory_pressure
          | :timeout
          | :connection
          | :cascade
          | :degradation

  # ==========================================================================
  # Quality Prediction Types
  # ==========================================================================

  @type confidence_interval :: %{
          lower: float(),
          upper: float(),
          confidence: float()
        }

  @type recommendation :: %{
          type: atom(),
          priority: severity_level(),
          message: String.t(),
          action: atom()
        }

  @type quality_prediction :: %{
          id: String.t(),
          horizon: prediction_horizon(),
          horizon_seconds: non_neg_integer(),
          predicted_score: float(),
          confidence_intervals: [confidence_interval()],
          trend: trend_direction(),
          features_used: [String.t()],
          model_type: String.t(),
          prediction_time: graphql_datetime(),
          target_time: graphql_datetime(),
          alert_level: alert_level(),
          recommendations: [recommendation()]
        }

  @type feature_set :: %{
          timestamp: graphql_datetime(),
          quality_score: float(),
          violation_count: non_neg_integer(),
          trend_direction: trend_direction(),
          # null when CrossAppIntegrationMapper is not running (unmeasured)
          integration_health: float() | nil,
          coupling_score: float() | nil,
          healing_rate: float(),
          failure_rate: float(),
          memory_usage: float(),
          process_count: non_neg_integer()
        }

  @type model_status :: %{
          ewma_level: float(),
          ewma_trend: float(),
          last_update: graphql_datetime() | nil,
          training_samples: non_neg_integer(),
          model_accuracy: float(),
          parameters: map()
        }

  @type prediction_dashboard :: %{
          current_alert_level: alert_level(),
          predictions: [quality_prediction()],
          features: feature_set(),
          score_history: [%{timestamp: graphql_datetime(), score: float()}],
          model: model_status(),
          statistics: %{
            prediction_count: non_neg_integer(),
            alert_count: non_neg_integer(),
            uptime_hours: float()
          },
          timestamp: graphql_datetime()
        }

  # ==========================================================================
  # Quality Guardian Types
  # ==========================================================================

  @type predictive_alert :: %{
          type: atom(),
          severity: severity_level(),
          message: String.t(),
          detected_at: graphql_datetime()
        }

  @type quality_guardian_status :: %{
          score: non_neg_integer() | nil,
          level: enforcement_level() | nil,
          last_check: graphql_datetime() | nil,
          check_count: non_neg_integer(),
          emergency_active: boolean(),
          auto_evolutions: non_neg_integer(),
          history_count: non_neg_integer()
        }

  @type quality_dashboard_metrics :: %{
          quality_score: non_neg_integer(),
          enforcement_level: enforcement_level(),
          last_check: graphql_datetime() | nil,
          check_count: non_neg_integer(),
          emergency_active: boolean(),
          auto_evolutions: non_neg_integer(),
          violation_trend: [non_neg_integer()],
          quality_ceiling: non_neg_integer(),
          regression_risk_score: float(),
          domain_health: map(),
          last_violation_count: non_neg_integer(),
          trend_direction: trend_direction(),
          predictive_alerts: [predictive_alert()],
          ceiling_margin: non_neg_integer(),
          health_status: health_status_enum(),
          quality_trajectory: trend_direction(),
          alert_count: non_neg_integer()
        }

  @type trend_analysis :: %{
          trend_direction: trend_direction(),
          regression_risk_score: float(),
          violation_history: [non_neg_integer()],
          predictive_alerts: [predictive_alert()],
          recommendation: String.t()
        }

  # ==========================================================================
  # Self-Healing Types
  # ==========================================================================

  @type component_health :: %{
          name: String.t(),
          status: health_level(),
          score: float(),
          last_check: graphql_datetime() | nil,
          issues: [String.t()]
        }

  @type healing_event :: %{
          id: String.t(),
          type: String.t(),
          status: String.t(),
          started_at: graphql_datetime(),
          completed_at: graphql_datetime() | nil,
          details: map()
        }

  @type healing_status :: %{
          health_level: health_level(),
          health_score: float(),
          healing_mode: healing_mode(),
          active_healings: non_neg_integer(),
          pending_issues_count: non_neg_integer(),
          healing_count: non_neg_integer(),
          success_count: non_neg_integer(),
          failure_count: non_neg_integer(),
          success_rate: float(),
          last_health_check: graphql_datetime() | nil,
          component_health: [component_health()],
          uptime_seconds: non_neg_integer()
        }

  # ==========================================================================
  # Failure Pattern Types
  # ==========================================================================

  @type failure_pattern :: %{
          id: String.t(),
          name: String.t(),
          category: failure_category(),
          frequency: non_neg_integer(),
          last_seen: graphql_datetime(),
          confidence: float(),
          recovery_strategy: String.t() | nil,
          causes: [String.t()],
          effects: [String.t()]
        }

  @type failure_prediction :: %{
          pattern_id: String.t(),
          probability: float(),
          estimated_time: graphql_datetime() | nil,
          confidence: float(),
          recommended_action: String.t(),
          prevention_possible: boolean()
        }

  @type anomaly :: %{
          type: String.t(),
          severity: severity_level(),
          description: String.t(),
          detected_at: graphql_datetime(),
          deviation_score: float()
        }

  @type failure_engine_status :: %{
          event_count: non_neg_integer(),
          pattern_count: non_neg_integer(),
          prediction_count: non_neg_integer(),
          last_analysis: graphql_datetime() | nil,
          uptime_seconds: non_neg_integer()
        }

  # ==========================================================================
  # Composite Types
  # ==========================================================================

  @type intelligence_overview :: %{
          quality_prediction: prediction_dashboard() | nil,
          quality_guardian: quality_dashboard_metrics() | nil,
          self_healing: healing_status() | nil,
          failure_engine: failure_engine_status() | nil,
          system_health_score: float(),
          active_alerts_count: non_neg_integer(),
          timestamp: graphql_datetime()
        }

  # ==========================================================================
  # Schema Definitions (for GraphQL SDL generation)
  # ==========================================================================

  @doc """
  Returns the complete GraphQL schema definition for intelligence types.

  Used by the SchemaBuilder to generate SDL or register types with the
  GraphQL execution engine.
  """
  @spec schema_definitions() :: [map()]
  def schema_definitions do
    [
      # Enum types
      enum_type("PredictionHorizon", ~w(HOUR_1 HOUR_4 HOUR_24 DAY_7), "Time horizon for quality predictions"),
      enum_type("AlertLevel", ~w(OPTIMAL WATCH WARNING CRITICAL EMERGENCY), "Alert severity classification"),
      enum_type("TrendDirection", ~w(IMPROVING STABLE DEGRADING CRITICAL), "Direction of quality score movement"),
      enum_type("EnforcementLevel", ~w(OPTIMAL WARNING CRITICAL EMERGENCY), "Quality enforcement severity"),
      enum_type("HealthLevel", ~w(OPTIMAL HEALTHY DEGRADED CRITICAL EMERGENCY), "System health classification"),
      enum_type("HealingMode", ~w(AUTONOMOUS SUPERVISED MANUAL EMERGENCY), "Self-healing automation level"),
      enum_type("SeverityLevel", ~w(LOW MEDIUM HIGH CRITICAL), "Generic severity classification"),
      enum_type(
        "FailureCategory",
        ~w(PROCESS_CRASH MEMORY_PRESSURE TIMEOUT CONNECTION CASCADE DEGRADATION),
        "Failure event categorization"
      ),

      # Object types
      object_type(
        "ConfidenceInterval",
        [
          field("lower", :float, "Lower bound of the confidence interval"),
          field("upper", :float, "Upper bound of the confidence interval"),
          field("confidence", :float, "Confidence level (0.90, 0.95, 0.99)")
        ],
        "Statistical confidence interval for a prediction"
      ),
      object_type(
        "Recommendation",
        [
          field("type", :string, "Recommendation category"),
          field("priority", :string, "Priority level"),
          field("message", :string, "Human-readable recommendation"),
          field("action", :string, "Suggested automated action")
        ],
        "Actionable recommendation from intelligence analysis"
      ),
      object_type(
        "QualityPrediction",
        [
          field("id", {:non_null, :id}, "Unique prediction identifier"),
          field("horizon", :string, "Prediction time horizon"),
          field("horizonSeconds", :integer, "Horizon duration in seconds"),
          field("predictedScore", :float, "Predicted quality score (0-100)"),
          field("confidenceIntervals", {:list, {:object, "ConfidenceInterval"}}, "Statistical confidence intervals"),
          field("trend", :string, "Quality trend direction"),
          field("featuresUsed", {:list, :string}, "Features contributing to prediction"),
          field("modelType", :string, "ML model used for prediction"),
          field("predictionTime", :string, "When the prediction was generated (ISO 8601)"),
          field("targetTime", :string, "When the prediction targets (ISO 8601)"),
          field("alertLevel", :string, "Predicted alert level"),
          field("recommendations", {:list, {:object, "Recommendation"}}, "Actionable recommendations")
        ],
        "ML-based quality score prediction for a specific time horizon"
      ),
      object_type(
        "FeatureSet",
        [
          field("timestamp", :string, "Feature extraction timestamp (ISO 8601)"),
          field("qualityScore", :float, "Current quality score"),
          field("violationCount", :integer, "Active quality violations"),
          field("trendDirection", :string, "Current trend direction"),
          field(
            "integrationHealth",
            :float,
            "Cross-app integration health (0-1); null when not measured"
          ),
          field("couplingScore", :float, "Component coupling score (0-1); null when not measured"),
          field("healingRate", :float, "Self-healing success rate (0-1)"),
          field("failureRate", :float, "System failure rate (0-1)"),
          field("memoryUsage", :float, "Memory utilization ratio (0-1)"),
          field("processCount", :integer, "BEAM process count")
        ],
        "Current system feature values used for ML predictions"
      ),
      object_type(
        "ModelStatus",
        [
          field("ewmaLevel", :float, "Exponentially weighted moving average level"),
          field("ewmaTrend", :float, "EWMA trend component"),
          field("lastUpdate", :string, "Last model update timestamp (ISO 8601)"),
          field("trainingSamples", :integer, "Number of training data points"),
          field("modelAccuracy", :float, "Model accuracy score (0-1)"),
          field("parameters", :json, "Model hyperparameters")
        ],
        "ML model training status and accuracy metrics"
      ),
      object_type(
        "ScoreHistoryEntry",
        [
          field("timestamp", :string, "Observation timestamp (ISO 8601)"),
          field("score", :float, "Quality score at this point")
        ],
        "Historical quality score data point"
      ),
      object_type(
        "PredictionStatistics",
        [
          field("predictionCount", :integer, "Total predictions generated"),
          field("alertCount", :integer, "Total alerts triggered"),
          field("uptimeHours", :float, "Engine uptime in hours")
        ],
        "Prediction engine operational statistics"
      ),
      object_type(
        "PredictionDashboard",
        [
          field("currentAlertLevel", :string, "Current overall alert level"),
          field("predictions", {:list, {:object, "QualityPrediction"}}, "Predictions for all horizons"),
          field("features", {:object, "FeatureSet"}, "Current feature values"),
          field("scoreHistory", {:list, {:object, "ScoreHistoryEntry"}}, "Recent quality score history"),
          field("model", {:object, "ModelStatus"}, "ML model status"),
          field("statistics", {:object, "PredictionStatistics"}, "Engine statistics"),
          field("timestamp", :string, "Dashboard data timestamp (ISO 8601)")
        ],
        "Complete prediction dashboard data for visualization"
      ),
      object_type(
        "PredictiveAlert",
        [
          field("type", :string, "Alert type identifier"),
          field("severity", :string, "Alert severity level"),
          field("message", :string, "Human-readable alert description"),
          field("detectedAt", :string, "Detection timestamp (ISO 8601)")
        ],
        "Predictive quality alert from trend analysis"
      ),
      object_type(
        "QualityGuardianStatus",
        [
          field("score", :integer, "Current quality score (0-100)"),
          field("level", :string, "Current enforcement level"),
          field("lastCheck", :string, "Last quality check timestamp (ISO 8601)"),
          field("checkCount", :integer, "Total quality checks performed"),
          field("emergencyActive", :boolean, "Whether emergency blocks are active"),
          field("autoEvolutions", :integer, "Auto-evolution triggers count"),
          field("historyCount", :integer, "Quality history entries count")
        ],
        "Quality Floor Guardian current status"
      ),
      object_type(
        "QualityDashboardMetrics",
        [
          field("qualityScore", :integer, "Current quality score"),
          field("enforcementLevel", :string, "Current enforcement level"),
          field("lastCheck", :string, "Last check timestamp (ISO 8601)"),
          field("checkCount", :integer, "Total checks performed"),
          field("emergencyActive", :boolean, "Emergency blocks active"),
          field("autoEvolutions", :integer, "Auto-evolution count"),
          field("violationTrend", {:list, :integer}, "Recent violation counts"),
          field("qualityCeiling", :integer, "Maximum acceptable violations"),
          field("regressionRiskScore", :float, "Regression risk (0-1)"),
          field("domainHealth", :json, "Per-domain health status"),
          field("lastViolationCount", :integer, "Most recent violation count"),
          field("trendDirection", :string, "Current trend direction"),
          field("predictiveAlerts", {:list, {:object, "PredictiveAlert"}}, "Active predictive alerts"),
          field("ceilingMargin", :integer, "Margin to quality ceiling"),
          field("healthStatus", :string, "Computed health status"),
          field("qualityTrajectory", :string, "Quality trajectory direction"),
          field("alertCount", :integer, "Active alert count")
        ],
        "Comprehensive quality dashboard metrics"
      ),
      object_type(
        "TrendAnalysis",
        [
          field("trendDirection", :string, "Trend direction"),
          field("regressionRiskScore", :float, "Regression risk score (0-1)"),
          field("violationHistory", {:list, :integer}, "Recent violation counts"),
          field("predictiveAlerts", {:list, {:object, "PredictiveAlert"}}, "Predictive alerts"),
          field("recommendation", :string, "Actionable recommendation")
        ],
        "Quality trend analysis with regression risk assessment"
      ),
      object_type(
        "ComponentHealth",
        [
          field("name", :string, "Component identifier"),
          field("status", :string, "Health status"),
          field("score", :float, "Health score (0-1)"),
          field("lastCheck", :string, "Last health check (ISO 8601)"),
          field("issues", {:list, :string}, "Active issues")
        ],
        "Individual component health assessment"
      ),
      object_type(
        "HealingEvent",
        [
          field("id", {:non_null, :id}, "Event identifier"),
          field("type", :string, "Healing event type"),
          field("status", :string, "Event status"),
          field("startedAt", :string, "Start timestamp (ISO 8601)"),
          field("completedAt", :string, "Completion timestamp (ISO 8601)"),
          field("details", :json, "Event details")
        ],
        "Self-healing event record"
      ),
      object_type(
        "HealingStatus",
        [
          field("healthLevel", :string, "Overall platform health level"),
          field("healthScore", :float, "Numeric health score (0-1)"),
          field("healingMode", :string, "Current healing automation mode"),
          field("activeHealings", :integer, "In-progress healing operations"),
          field("pendingIssuesCount", :integer, "Issues awaiting resolution"),
          field("healingCount", :integer, "Total healing operations"),
          field("successCount", :integer, "Successful healings"),
          field("failureCount", :integer, "Failed healings"),
          field("successRate", :float, "Healing success rate (0-1)"),
          field("lastHealthCheck", :string, "Last health check (ISO 8601)"),
          field("componentHealth", {:list, {:object, "ComponentHealth"}}, "Per-component health"),
          field("uptimeSeconds", :integer, "Coordinator uptime in seconds")
        ],
        "Self-Healing Coordinator comprehensive status"
      ),
      object_type(
        "FailurePattern",
        [
          field("id", {:non_null, :id}, "Pattern identifier"),
          field("name", :string, "Pattern name"),
          field("category", :string, "Failure category"),
          field("frequency", :integer, "Occurrence count"),
          field("lastSeen", :string, "Last occurrence (ISO 8601)"),
          field("confidence", :float, "Pattern match confidence (0-1)"),
          field("recoveryStrategy", :string, "Recommended recovery strategy"),
          field("causes", {:list, :string}, "Known causes"),
          field("effects", {:list, :string}, "Known effects")
        ],
        "Recognized failure pattern with ML-detected signature"
      ),
      object_type(
        "FailurePrediction",
        [
          field("patternId", :string, "Associated pattern identifier"),
          field("probability", :float, "Failure probability (0-1)"),
          field("estimatedTime", :string, "Estimated failure time (ISO 8601)"),
          field("confidence", :float, "Prediction confidence (0-1)"),
          field("recommendedAction", :string, "Recommended preventive action"),
          field("preventionPossible", :boolean, "Whether prevention is feasible")
        ],
        "Predicted failure event with probability and prevention options"
      ),
      object_type(
        "Anomaly",
        [
          field("type", :string, "Anomaly classification"),
          field("severity", :string, "Anomaly severity"),
          field("description", :string, "Human-readable description"),
          field("detectedAt", :string, "Detection timestamp (ISO 8601)"),
          field("deviationScore", :float, "Statistical deviation from baseline")
        ],
        "Detected anomaly in system behavior patterns"
      ),
      object_type(
        "FailureEngineStatus",
        [
          field("eventCount", :integer, "Total failure events recorded"),
          field("patternCount", :integer, "Known failure patterns"),
          field("predictionCount", :integer, "Predictions generated"),
          field("lastAnalysis", :string, "Last analysis timestamp (ISO 8601)"),
          field("uptimeSeconds", :integer, "Engine uptime in seconds")
        ],
        "Failure Pattern Engine operational status"
      ),
      object_type(
        "IntelligenceOverview",
        [
          field("qualityPrediction", {:object, "PredictionDashboard"}, "Quality Prediction Engine dashboard data"),
          field("qualityGuardian", {:object, "QualityDashboardMetrics"}, "Quality Floor Guardian metrics"),
          field("selfHealing", {:object, "HealingStatus"}, "Self-Healing Coordinator status"),
          field("failureEngine", {:object, "FailureEngineStatus"}, "Failure Pattern Engine status"),
          field("systemHealthScore", :float, "Composite system health score (0-1)"),
          field("activeAlertsCount", :integer, "Total active alerts across all systems"),
          field("timestamp", :string, "Overview timestamp (ISO 8601)")
        ],
        "Unified intelligence overview aggregating all subsystem data"
      )
    ]
  end

  # ==========================================================================
  # Schema Definition Helpers
  # ==========================================================================

  @doc false
  @spec enum_type(String.t(), [String.t()], String.t()) :: map()
  def enum_type(name, values, description) do
    %{
      kind: :enum,
      name: name,
      values: values,
      description: description
    }
  end

  @doc false
  @spec object_type(String.t(), [map()], String.t()) :: map()
  def object_type(name, fields, description) do
    %{
      kind: :object,
      name: name,
      fields: fields,
      description: description
    }
  end

  @doc false
  @spec field(String.t(), term(), String.t()) :: map()
  def field(name, type, description) do
    %{
      name: name,
      type: type,
      description: description
    }
  end
end

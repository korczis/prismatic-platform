defmodule PrismaticWeb.GraphQL.Intelligence.SerializerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.GraphQL.Intelligence.Serializer

  describe "serialize_prediction/1" do
    test "serializes a complete prediction map" do
      prediction = %{
        id: "pred_abc123",
        horizon: :hour_1,
        horizon_seconds: 3600,
        predicted_score: 98.5,
        confidence_intervals: [
          %{lower: 96.0, upper: 100.0, confidence: 0.95}
        ],
        trend: :stable,
        features_used: [:quality_score, :violation_count],
        model_type: :holt_winters_with_features,
        prediction_time: ~U[2026-01-31 12:00:00Z],
        target_time: ~U[2026-01-31 13:00:00Z],
        alert_level: :optimal,
        recommendations: [
          %{type: :monitor, priority: :low, message: "All clear", action: :none}
        ]
      }

      result = Serializer.serialize_prediction(prediction)

      assert result["id"] == "pred_abc123"
      assert result["horizon"] == "hour_1"
      assert result["horizonSeconds"] == 3600
      assert result["predictedScore"] == 98.5
      assert length(result["confidenceIntervals"]) == 1
      assert result["trend"] == "stable"
      assert result["featuresUsed"] == ["quality_score", "violation_count"]
      assert result["modelType"] == "holt_winters_with_features"
      assert result["predictionTime"] == "2026-01-31T12:00:00Z"
      assert result["targetTime"] == "2026-01-31T13:00:00Z"
      assert result["alertLevel"] == "optimal"
      assert length(result["recommendations"]) == 1
    end

    test "handles missing optional fields gracefully" do
      prediction = %{
        id: "pred_minimal",
        horizon: :hour_4,
        predicted_score: 95.0,
        alert_level: :watch
      }

      result = Serializer.serialize_prediction(prediction)

      assert result["id"] == "pred_minimal"
      assert result["horizon"] == "hour_4"
      assert result["confidenceIntervals"] == []
      assert result["recommendations"] == []
    end
  end

  describe "serialize_confidence_interval/1" do
    test "serializes confidence interval correctly" do
      ci = %{lower: 92.5, upper: 99.8, confidence: 0.95}
      result = Serializer.serialize_confidence_interval(ci)

      assert result["lower"] == 92.5
      assert result["upper"] == 99.8
      assert result["confidence"] == 0.95
    end
  end

  describe "serialize_feature_set/1" do
    test "serializes feature set with camelCase keys" do
      features = %{
        timestamp: ~U[2026-01-31 12:00:00Z],
        quality_score: 100.0,
        violation_count: 0,
        trend_direction: :stable,
        integration_health: 1.0,
        coupling_score: 0.2,
        healing_rate: 0.95,
        failure_rate: 0.01,
        memory_usage: 0.45,
        process_count: 1234
      }

      result = Serializer.serialize_feature_set(features)

      assert result["timestamp"] == "2026-01-31T12:00:00Z"
      assert result["qualityScore"] == 100.0
      assert result["violationCount"] == 0
      assert result["trendDirection"] == "stable"
      assert result["integrationHealth"] == 1.0
      assert result["couplingScore"] == 0.2
      assert result["healingRate"] == 0.95
      assert result["failureRate"] == 0.01
      assert result["memoryUsage"] == 0.45
      assert result["processCount"] == 1234
    end
  end

  describe "serialize_guardian_status/1" do
    test "serializes guardian status" do
      status = %{
        score: 100,
        level: :optimal,
        last_check: ~U[2026-01-31 12:00:00Z],
        check_count: 42,
        emergency_active: false,
        auto_evolutions: 3,
        history_count: 100
      }

      result = Serializer.serialize_guardian_status(status)

      assert result["score"] == 100
      assert result["level"] == "optimal"
      assert result["lastCheck"] == "2026-01-31T12:00:00Z"
      assert result["checkCount"] == 42
      assert result["emergencyActive"] == false
      assert result["autoEvolutions"] == 3
      assert result["historyCount"] == 100
    end
  end

  describe "serialize_quality_dashboard/1" do
    test "serializes quality dashboard metrics" do
      metrics = %{
        quality_score: 100,
        enforcement_level: :optimal,
        last_check: ~U[2026-01-31 12:00:00Z],
        check_count: 50,
        emergency_active: false,
        auto_evolutions: 0,
        violation_trend: [0, 0, 0, 1, 0],
        quality_ceiling: 163,
        regression_risk_score: 0.05,
        domain_health: %{},
        last_violation_count: 0,
        trend_direction: :stable,
        predictive_alerts: [],
        ceiling_margin: 163,
        health_status: :healthy,
        quality_trajectory: :stable,
        alert_count: 0
      }

      result = Serializer.serialize_quality_dashboard(metrics)

      assert result["qualityScore"] == 100
      assert result["enforcementLevel"] == "optimal"
      assert result["violationTrend"] == [0, 0, 0, 1, 0]
      assert result["qualityCeiling"] == 163
      assert result["regressionRiskScore"] == 0.05
      assert result["healthStatus"] == "healthy"
    end
  end

  describe "serialize_healing_status/1" do
    test "serializes self-healing coordinator status" do
      status = %{
        started_at: ~U[2026-01-31 10:00:00Z],
        health_level: :optimal,
        health_score: 1.0,
        healing_mode: :autonomous,
        active_healings: 0,
        pending_issues: [],
        healing_count: 10,
        success_count: 9,
        failure_count: 1,
        last_health_check: ~U[2026-01-31 12:00:00Z],
        component_health: %{}
      }

      result = Serializer.serialize_healing_status(status)

      assert result["healthLevel"] == "optimal"
      assert result["healthScore"] == 1.0
      assert result["healingMode"] == "autonomous"
      assert result["activeHealings"] == 0
      assert result["pendingIssuesCount"] == 0
      assert result["healingCount"] == 10
      assert result["successCount"] == 9
      assert result["failureCount"] == 1
      assert result["successRate"] == 0.9
      assert is_integer(result["uptimeSeconds"])
    end

    test "handles zero healing count without division error" do
      status = %{
        started_at: DateTime.utc_now(),
        health_level: :optimal,
        health_score: 1.0,
        healing_mode: :autonomous,
        healing_count: 0,
        success_count: 0,
        failure_count: 0,
        component_health: %{}
      }

      result = Serializer.serialize_healing_status(status)

      assert result["successRate"] == 1.0
    end
  end

  describe "serialize_failure_engine_status/1" do
    test "serializes failure engine status" do
      status = %{
        started_at: ~U[2026-01-31 10:00:00Z],
        event_count: 42,
        pattern_count: 15,
        prediction_count: 100,
        last_analysis: ~U[2026-01-31 12:00:00Z]
      }

      result = Serializer.serialize_failure_engine_status(status)

      assert result["eventCount"] == 42
      assert result["patternCount"] == 15
      assert result["predictionCount"] == 100
      assert result["lastAnalysis"] == "2026-01-31T12:00:00Z"
      assert is_integer(result["uptimeSeconds"])
    end
  end

  describe "serialize_failure_pattern/1" do
    test "serializes a failure pattern" do
      pattern = %{
        id: "pat_001",
        name: "Memory Leak Pattern",
        category: :memory_pressure,
        frequency: 5,
        last_seen: ~U[2026-01-31 11:30:00Z],
        confidence: 0.85,
        recovery_strategy: :restart_process,
        causes: ["Unbounded ETS table growth"],
        effects: ["OOM kill", "Process crash"]
      }

      result = Serializer.serialize_failure_pattern(pattern)

      assert result["id"] == "pat_001"
      assert result["name"] == "Memory Leak Pattern"
      assert result["category"] == "memory_pressure"
      assert result["frequency"] == 5
      assert result["confidence"] == 0.85
      assert result["recoveryStrategy"] == "restart_process"
      assert length(result["causes"]) == 1
      assert length(result["effects"]) == 2
    end
  end

  describe "serialize_failure_prediction/1" do
    test "serializes a failure prediction" do
      prediction = %{
        pattern_id: "pat_001",
        probability: 0.72,
        estimated_time: ~U[2026-01-31 14:00:00Z],
        confidence: 0.80,
        recommended_action: :increase_monitoring,
        prevention_possible: true
      }

      result = Serializer.serialize_failure_prediction(prediction)

      assert result["patternId"] == "pat_001"
      assert result["probability"] == 0.72
      assert result["estimatedTime"] == "2026-01-31T14:00:00Z"
      assert result["confidence"] == 0.80
      assert result["recommendedAction"] == "increase_monitoring"
      assert result["preventionPossible"] == true
    end
  end

  describe "serialize_anomaly/1" do
    test "serializes an anomaly" do
      anomaly = %{
        type: :statistical_deviation,
        severity: :medium,
        description: "Process count 3 sigma above baseline",
        detected_at: ~U[2026-01-31 12:30:00Z],
        z_score: 3.2
      }

      result = Serializer.serialize_anomaly(anomaly)

      assert result["type"] == "statistical_deviation"
      assert result["severity"] == "medium"
      assert result["description"] == "Process count 3 sigma above baseline"
      assert result["detectedAt"] == "2026-01-31T12:30:00Z"
      assert result["deviationScore"] == 3.2
    end
  end

  describe "serialize_overview/1" do
    test "serializes a complete overview with nil subsystems" do
      overview = %{
        quality_prediction: nil,
        quality_guardian: nil,
        self_healing: nil,
        failure_engine: nil,
        system_health_score: 0.0,
        active_alerts_count: 0,
        timestamp: "2026-01-31T12:00:00Z"
      }

      result = Serializer.serialize_overview(overview)

      assert result["qualityPrediction"] == nil
      assert result["qualityGuardian"] == nil
      assert result["selfHealing"] == nil
      assert result["failureEngine"] == nil
      assert result["systemHealthScore"] == 0.0
      assert result["activeAlertsCount"] == 0
      assert is_binary(result["timestamp"])
    end
  end

  describe "datetime serialization" do
    test "handles DateTime structs" do
      prediction = %{
        id: "test",
        prediction_time: ~U[2026-01-31 12:00:00Z]
      }

      result = Serializer.serialize_prediction(prediction)
      assert result["predictionTime"] == "2026-01-31T12:00:00Z"
    end

    test "handles nil datetimes" do
      prediction = %{
        id: "test",
        prediction_time: nil
      }

      result = Serializer.serialize_prediction(prediction)
      assert result["predictionTime"] == nil
    end

    test "handles string datetimes (passthrough)" do
      prediction = %{
        id: "test",
        prediction_time: "2026-01-31T12:00:00Z"
      }

      result = Serializer.serialize_prediction(prediction)
      assert result["predictionTime"] == "2026-01-31T12:00:00Z"
    end
  end
end

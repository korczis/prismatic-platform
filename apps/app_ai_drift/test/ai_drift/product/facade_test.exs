defmodule AppAiDrift.Product.FacadeTest do
  @moduledoc """
  Tests for the AI Drift Product Facade.
  """

  use ExUnit.Case, async: true

  alias AppAiDrift.Product.Facade

  describe "product_manifest/0" do
    test "returns complete manifest" do
      manifest = Facade.product_manifest()
      assert manifest.product == "AI Drift Governance"
      assert is_binary(manifest.tagline)
      assert is_binary(manifest.version)
      assert is_list(manifest.capabilities)
      assert is_list(manifest.compliance_frameworks)
      assert is_map(manifest.api_surface)
      assert is_map(manifest.demo_scenario)
    end

    test "tagline reflects positioning" do
      manifest = Facade.product_manifest()
      assert manifest.tagline =~ "audit-grade"
      assert manifest.tagline =~ "governance"
    end
  end

  describe "capabilities/0" do
    test "returns list of capabilities" do
      caps = Facade.capabilities()
      assert is_list(caps)
      assert length(caps) > 0
    end

    test "each capability has required fields" do
      Enum.each(Facade.capabilities(), fn cap ->
        assert Map.has_key?(cap, :id)
        assert Map.has_key?(cap, :name)
        assert Map.has_key?(cap, :description)
        assert Map.has_key?(cap, :status)
        assert Map.has_key?(cap, :confidence)
      end)
    end

    test "includes core capabilities" do
      ids = Facade.capabilities() |> Enum.map(& &1.id)
      assert :drift_detection in ids
      assert :risk_scoring in ids
      assert :governance_pipeline in ids
      assert :compliance_reporting in ids
      assert :enterprise_audit in ids
    end

    test "all capabilities are operational" do
      Enum.each(Facade.capabilities(), fn cap ->
        assert cap.status == :operational
      end)
    end
  end

  describe "drift_assessment_for_entity/2" do
    test "returns assessment for valid system" do
      {:ok, assessment} = Facade.drift_assessment_for_entity("sys_test_001")
      assert assessment.system_id == "sys_test_001"
      assert is_boolean(assessment.drift_detected)
      assert is_float(assessment.drift_magnitude)
      assert is_float(assessment.drift_confidence)
      assert assessment.confidence_level in [:very_high, :high, :medium, :low, :insufficient]
      assert is_float(assessment.risk_score)
      assert assessment.risk_severity in [:critical, :high, :medium, :low, :negligible]
    end

    test "includes recommendation" do
      {:ok, assessment} = Facade.drift_assessment_for_entity("sys_test_001")
      assert is_map(assessment.recommendation)
      assert Map.has_key?(assessment.recommendation, :action)
      assert Map.has_key?(assessment.recommendation, :urgency)
      assert Map.has_key?(assessment.recommendation, :message)
    end

    test "includes governance context by default" do
      {:ok, assessment} = Facade.drift_assessment_for_entity("sys_test_001")
      assert Map.has_key?(assessment, :governance)
    end

    test "excludes governance context when requested" do
      {:ok, assessment} =
        Facade.drift_assessment_for_entity("sys_test_001", include_governance: false)

      refute Map.has_key?(assessment, :governance)
    end

    test "includes assessed_at timestamp" do
      {:ok, assessment} = Facade.drift_assessment_for_entity("sys_test_001")
      assert %DateTime{} = assessment.assessed_at
    end

    test "includes algorithms used" do
      {:ok, assessment} = Facade.drift_assessment_for_entity("sys_test_001")
      assert is_list(assessment.algorithms_used)
      assert length(assessment.algorithms_used) > 0
    end
  end

  describe "risk_context_for_scoring/2" do
    test "returns risk context for scoring model" do
      {:ok, context} = Facade.risk_context_for_scoring("sys_scoring_001")
      assert context.system_id == "sys_scoring_001"
      assert is_map(context.drift_assessment)
      assert is_map(context.scoring_adjustment)
      assert context.confidence_level in [:very_high, :high, :medium, :low, :insufficient]
    end

    test "scoring adjustment has valid factor" do
      {:ok, context} = Facade.risk_context_for_scoring("sys_scoring_001")
      adj = context.scoring_adjustment
      assert adj.adjustment_factor >= 0.5
      assert adj.adjustment_factor <= 1.0
      assert is_float(adj.drift_penalty)
      assert is_float(adj.risk_penalty)
    end

    test "flags high risk above threshold" do
      {:ok, context} = Facade.risk_context_for_scoring("sys_scoring_001", threshold: 0.01)
      # With default low risk (0.15), should be flagged at threshold 0.01
      assert context.should_flag == true
      assert is_binary(context.flag_reason)
    end

    test "does not flag low risk below threshold" do
      {:ok, context} = Facade.risk_context_for_scoring("sys_scoring_001", threshold: 0.99)
      assert context.should_flag == false
      assert context.flag_reason == nil
    end
  end

  describe "dashboard_data/1" do
    test "returns dashboard data structure" do
      {:ok, dashboard} = Facade.dashboard_data()
      assert is_map(dashboard)
      assert Map.has_key?(dashboard, :metrics)
      assert Map.has_key?(dashboard, :health)
      assert Map.has_key?(dashboard, :capabilities)
      assert Map.has_key?(dashboard, :contract_version)
      assert Map.has_key?(dashboard, :rendered_at)
    end

    test "accepts tenant_id option" do
      {:ok, dashboard} = Facade.dashboard_data(tenant_id: "tenant_custom")
      assert dashboard.tenant_id == "tenant_custom"
    end

    test "health includes component status" do
      {:ok, dashboard} = Facade.dashboard_data()
      assert dashboard.health.overall == :healthy
      assert is_map(dashboard.health.components)
    end
  end

  describe "telemetry_snapshot/0" do
    test "returns telemetry data" do
      snapshot = Facade.telemetry_snapshot()
      assert %DateTime{} = snapshot.timestamp
      assert is_map(snapshot.subsystems)
      assert is_map(snapshot.throughput)
      assert is_map(snapshot.quality)
    end

    test "includes all subsystems" do
      snapshot = Facade.telemetry_snapshot()
      assert Map.has_key?(snapshot.subsystems, :detection)
      assert Map.has_key?(snapshot.subsystems, :governance)
      assert Map.has_key?(snapshot.subsystems, :risk_scoring)
      assert Map.has_key?(snapshot.subsystems, :epistemic)
      assert Map.has_key?(snapshot.subsystems, :enterprise)
    end

    test "quality metrics are in valid range" do
      snapshot = Facade.telemetry_snapshot()
      assert snapshot.quality.detection_accuracy >= 0.0
      assert snapshot.quality.detection_accuracy <= 1.0
      assert snapshot.quality.false_positive_rate >= 0.0
      assert snapshot.quality.false_positive_rate <= 1.0
    end
  end

  describe "compliance_overview/1" do
    test "returns compliance overview for tenant" do
      {:ok, overview} = Facade.compliance_overview("tenant_test")
      assert overview.tenant_id == "tenant_test"
      assert is_list(overview.frameworks)
      assert length(overview.frameworks) > 0
    end

    test "includes framework details" do
      {:ok, overview} = Facade.compliance_overview("tenant_test")

      Enum.each(overview.frameworks, fn fw ->
        assert Map.has_key?(fw, :framework)
        assert Map.has_key?(fw, :mapping)
        assert Map.has_key?(fw, :status)
        assert Map.has_key?(fw, :last_assessed)
      end)
    end
  end
end

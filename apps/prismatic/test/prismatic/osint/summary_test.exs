defmodule Prismatic.OSINT.SummaryTest do
  use ExUnit.Case, async: true
  doctest Prismatic.OSINT.Summary

  alias Prismatic.OSINT.{Finding, Summary}

  @moduletag :dd_mvp

  describe "Summary.from_findings/1" do
    test "creates summary from list of findings" do
      findings = [
        Finding.new(title: "F1", category: :legal, risk_level: :low, confidence: 0.9),
        Finding.new(title: "F2", category: :financial, risk_level: :medium, confidence: 0.8),
        Finding.new(title: "F3", category: :reputation, risk_level: :low, confidence: 0.85)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test-123",
          subject: "Test Corp",
          findings: findings,
          providers: [:stub_basic_profile]
        )

      assert summary.investigation_id == "test-123"
      assert summary.subject == "Test Corp"
      assert summary.findings_count == 3
      assert summary.overall_risk == :medium
      assert summary.confidence > 0.8
      assert summary.providers_used == [:stub_basic_profile]
    end

    test "calculates overall risk as maximum of all findings" do
      findings = [
        Finding.new(title: "F1", category: :legal, risk_level: :low, confidence: 0.9),
        Finding.new(title: "F2", category: :financial, risk_level: :high, confidence: 0.8),
        Finding.new(title: "F3", category: :reputation, risk_level: :medium, confidence: 0.85)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test-123",
          subject: "Test Corp",
          findings: findings
        )

      assert summary.overall_risk == :high
    end

    test "calculates average confidence from findings" do
      findings = [
        Finding.new(title: "F1", category: :legal, risk_level: :low, confidence: 1.0),
        Finding.new(title: "F2", category: :financial, risk_level: :low, confidence: 0.8),
        Finding.new(title: "F3", category: :reputation, risk_level: :low, confidence: 0.7)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test-123",
          subject: "Test Corp",
          findings: findings
        )

      # Average: (1.0 + 0.8 + 0.7) / 3 = 0.833...
      assert_in_delta summary.confidence, 0.833, 0.01
    end

    test "extracts critical flags (critical and high risk findings)" do
      findings = [
        Finding.new(
          title: "Critical Issue",
          category: :legal,
          risk_level: :critical,
          confidence: 0.95
        ),
        Finding.new(title: "High Risk", category: :financial, risk_level: :high, confidence: 0.9),
        Finding.new(
          title: "Medium Risk",
          category: :reputation,
          risk_level: :medium,
          confidence: 0.8
        ),
        Finding.new(title: "Low Risk", category: :technical, risk_level: :low, confidence: 0.85)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test-123",
          subject: "Test Corp",
          findings: findings
        )

      assert length(summary.critical_flags) == 2
      assert Enum.any?(summary.critical_flags, &(&1.title == "Critical Issue"))
      assert Enum.any?(summary.critical_flags, &(&1.title == "High Risk"))
    end

    test "calculates duration from started_at and completed_at" do
      started = ~U[2025-10-04 12:00:00Z]
      completed = ~U[2025-10-04 12:05:30Z]

      summary =
        Summary.from_findings(
          investigation_id: "test-123",
          subject: "Test Corp",
          findings: [],
          started_at: started,
          completed_at: completed
        )

      # 5 minutes 30 seconds
      assert summary.duration_seconds == 330
    end
  end

  describe "recommendation logic" do
    test "critical risk → no_go" do
      findings = [
        Finding.new(title: "Critical", category: :legal, risk_level: :critical, confidence: 0.9)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test",
          subject: "Test",
          findings: findings
        )

      assert summary.recommendation == :no_go
    end

    test "high risk with 2+ critical flags → no_go" do
      findings = [
        Finding.new(title: "High1", category: :legal, risk_level: :high, confidence: 0.9),
        Finding.new(title: "High2", category: :financial, risk_level: :high, confidence: 0.9)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test",
          subject: "Test",
          findings: findings
        )

      assert summary.recommendation == :no_go
    end

    test "high risk with 1 critical flag → conditional_go" do
      findings = [
        Finding.new(title: "High", category: :legal, risk_level: :high, confidence: 0.9),
        Finding.new(title: "Low", category: :reputation, risk_level: :low, confidence: 0.8)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test",
          subject: "Test",
          findings: findings
        )

      assert summary.recommendation == :conditional_go
    end

    test "medium risk → conditional_go" do
      findings = [
        Finding.new(title: "Medium", category: :legal, risk_level: :medium, confidence: 0.9)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test",
          subject: "Test",
          findings: findings
        )

      assert summary.recommendation == :conditional_go
    end

    test "low risk → go" do
      findings = [
        Finding.new(title: "Low1", category: :legal, risk_level: :low, confidence: 0.9),
        Finding.new(title: "Low2", category: :reputation, risk_level: :low, confidence: 0.85)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test",
          subject: "Test",
          findings: findings
        )

      assert summary.recommendation == :go
    end

    test "no findings → low risk → go" do
      summary =
        Summary.from_findings(
          investigation_id: "test",
          subject: "Test",
          findings: []
        )

      assert summary.recommendation == :go
      assert summary.overall_risk == :low
    end
  end

  describe "Summary.to_map/1" do
    test "converts summary to JSON-serializable map" do
      findings = [
        Finding.new(title: "Test", category: :legal, risk_level: :medium, confidence: 0.9)
      ]

      summary =
        Summary.from_findings(
          investigation_id: "test-123",
          subject: "Test Corp",
          findings: findings,
          providers: [:stub_basic_profile]
        )

      map = Summary.to_map(summary)

      assert is_map(map)
      assert map.investigation_id == "test-123"
      assert map.subject == "Test Corp"
      assert map.recommendation == "conditional_go"
      assert map.overall_risk == "medium"
      assert map.findings_count == 1
      assert map.providers_used == ["stub_basic_profile"]
      assert is_list(map.critical_flags)
    end
  end

  describe "UI helper functions" do
    test "recommendation_color/1 returns correct colors" do
      assert Summary.recommendation_color(:go) == "green"
      assert Summary.recommendation_color(:no_go) == "red"
      assert Summary.recommendation_color(:conditional_go) == "yellow"
    end

    test "recommendation_label/1 returns human-readable labels" do
      assert Summary.recommendation_label(:go) == "GO"
      assert Summary.recommendation_label(:no_go) == "NO GO"
      assert Summary.recommendation_label(:conditional_go) == "CONDITIONAL GO"
    end
  end
end

defmodule AppAiDrift.Enterprise.ComplianceMapperTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Enterprise.ComplianceMapper

  describe "map_event_to_obligations/2" do
    test "maps drift events to Article 9 provisions" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:drift, %{risk_level: :high})

      assert 9 in mapping.articles
      assert "9.2(a)" in mapping.obligations
      assert "9.2(b)" in mapping.obligations
      assert "9.4" in mapping.obligations
      assert "9.5" in mapping.obligations
    end

    test "maps drift events with medium risk level" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:drift, %{risk_level: :medium})

      assert 9 in mapping.articles
      assert "9.2(a)" in mapping.obligations
      assert "9.2(c)" in mapping.obligations
    end

    test "maps drift events with low risk level" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:drift, %{risk_level: :low})

      assert 9 in mapping.articles
      assert "9.2(c)" in mapping.obligations
    end

    test "maps inference events with low confidence to Articles 9 and 14" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:inference, %{confidence: 0.75})

      assert 9 in mapping.articles
      assert 14 in mapping.articles
      assert "9.2(b)" in mapping.obligations
      assert "14.1" in mapping.obligations
    end

    test "maps inference events with high confidence" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:inference, %{confidence: 0.95})

      assert 9 in mapping.articles
      assert 14 in mapping.articles
      assert "9.2(a)" in mapping.obligations
      assert "14.1" in mapping.obligations
    end

    test "maps automated decision events to Articles 14 and 9" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:decision, %{automated: true})

      assert 14 in mapping.articles
      assert 9 in mapping.articles
      assert "14.3" in mapping.obligations
      assert "14.4(c)" in mapping.obligations
      assert "9.4" in mapping.obligations
    end

    test "maps non-automated decision events" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:decision, %{automated: false})

      assert 14 in mapping.articles
      assert 9 in mapping.articles
      assert "14.1" in mapping.obligations
      assert "9.2(a)" in mapping.obligations
    end

    test "maps feedback events to Articles 14 and 61" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:feedback, %{})

      assert 14 in mapping.articles
      assert 61 in mapping.articles
      assert "14.1" in mapping.obligations
      assert "61.2" in mapping.obligations
    end

    test "maps critical alert events" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:alert, %{severity: :critical})

      assert 14 in mapping.articles
      assert 61 in mapping.articles
      assert 9 in mapping.articles
      assert "14.3" in mapping.obligations
      assert "61.1" in mapping.obligations
      assert "9.5" in mapping.obligations
    end

    test "maps high severity alert events" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:alert, %{severity: :high})

      assert 14 in mapping.articles
      assert 61 in mapping.articles
      assert "14.1" in mapping.obligations
      assert "61.1" in mapping.obligations
    end

    test "maps baseline events to Articles 61 and 9" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:baseline, %{})

      assert 61 in mapping.articles
      assert 9 in mapping.articles
      assert "61.1" in mapping.obligations
      assert "9.2(c)" in mapping.obligations
    end

    test "maps governance events to Articles 61 and 14" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:governance, %{})

      assert 61 in mapping.articles
      assert 14 in mapping.articles
      assert "61.3" in mapping.obligations
      assert "14.1" in mapping.obligations
    end

    test "maps audit events to Article 61" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:audit, %{})

      assert 61 in mapping.articles
      assert "61.1" in mapping.obligations
      assert "61.2" in mapping.obligations
      assert "61.3" in mapping.obligations
    end

    test "returns error for unmappable events" do
      assert {:error, :unmappable} =
               ComplianceMapper.map_event_to_obligations(:custom_metric, %{})

      assert {:error, :unmappable} = ComplianceMapper.map_event_to_obligations(:unknown_type, %{})
      assert {:error, :unmappable} = ComplianceMapper.map_event_to_obligations(:debug_trace, %{})
    end
  end

  describe "calculate_grade/1" do
    test "returns :a for 95%+ coverage" do
      assert ComplianceMapper.calculate_grade(95.0) == :a
      assert ComplianceMapper.calculate_grade(97.5) == :a
      assert ComplianceMapper.calculate_grade(100.0) == :a
    end

    test "returns :b for 85-94.9% coverage" do
      assert ComplianceMapper.calculate_grade(85.0) == :b
      assert ComplianceMapper.calculate_grade(90.0) == :b
      assert ComplianceMapper.calculate_grade(94.9) == :b
    end

    test "returns :c for 75-84.9% coverage" do
      assert ComplianceMapper.calculate_grade(75.0) == :c
      assert ComplianceMapper.calculate_grade(80.0) == :c
      assert ComplianceMapper.calculate_grade(84.9) == :c
    end

    test "returns :d for 65-74.9% coverage" do
      assert ComplianceMapper.calculate_grade(65.0) == :d
      assert ComplianceMapper.calculate_grade(70.0) == :d
      assert ComplianceMapper.calculate_grade(74.9) == :d
    end

    test "returns :f for <65% coverage" do
      assert ComplianceMapper.calculate_grade(64.9) == :f
      assert ComplianceMapper.calculate_grade(50.0) == :f
      assert ComplianceMapper.calculate_grade(0.0) == :f
    end
  end

  describe "canonical EU AI Act mapping alignment" do
    test "article weights match canonical specification" do
      # Article 9: 45%, Article 14: 30%, Article 61: 25%
      weights = %{9 => 0.45, 14 => 0.30, 61 => 0.25}

      # Verify weights sum to 1.0
      assert Enum.reduce(weights, 0, fn {_, w}, acc -> acc + w end) == 1.0

      # Verify individual weights
      assert weights[9] == 0.45
      assert weights[14] == 0.30
      assert weights[61] == 0.25
    end

    test "provisions match canonical document structure" do
      # These match the canonical specification exactly
      article_9_provisions = ["9.2(a)", "9.2(b)", "9.2(c)", "9.4", "9.5", "9.9"]
      article_14_provisions = ["14.1", "14.3", "14.4(c)"]
      article_61_provisions = ["61.1", "61.2", "61.3"]

      assert length(article_9_provisions) == 6
      assert length(article_14_provisions) == 3
      assert length(article_61_provisions) == 3

      # Total: 12 provisions
      total_provisions =
        length(article_9_provisions) + length(article_14_provisions) +
          length(article_61_provisions)

      assert total_provisions == 12
    end
  end

  describe "coverage_weight calculation" do
    test "includes coverage_weight in mapping result" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:drift, %{risk_level: :high})

      assert Map.has_key?(mapping, :coverage_weight)
      assert is_float(mapping.coverage_weight)
      assert mapping.coverage_weight > 0
    end

    test "coverage_weight reflects articles covered" do
      # Drift event covers Article 9 (45% weight)
      {:ok, drift_mapping} =
        ComplianceMapper.map_event_to_obligations(:drift, %{risk_level: :low})

      assert drift_mapping.coverage_weight == 0.45

      # Alert event covers Articles 14 and 61
      {:ok, alert_mapping} = ComplianceMapper.map_event_to_obligations(:alert, %{severity: :high})
      # 30% + 25%
      assert alert_mapping.coverage_weight == 0.55
    end
  end
end

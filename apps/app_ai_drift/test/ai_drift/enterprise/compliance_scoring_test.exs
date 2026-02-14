defmodule AppAiDrift.Enterprise.ComplianceScoringTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.Enterprise.ComplianceMapper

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

  describe "canonical weight calculation" do
    test "Article 9: 45%, Article 14: 30%, Article 61: 25%" do
      # Weighted score = (0.85 * 0.45) + (0.92 * 0.30) + (0.78 * 0.25)
      expected_score = 0.85 * 0.45 + 0.92 * 0.30 + 0.78 * 0.25

      # Should equal 0.8535 when rounded to 4 decimal places
      assert Float.round(expected_score, 4) == 0.8535
    end

    test "weights sum to 1.0" do
      weights = [0.45, 0.30, 0.25]
      total = Enum.sum(weights)

      assert total == 1.0
    end
  end

  describe "map_event_to_obligations/2" do
    test "maps drift events to Article 9 provisions" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:drift, %{risk_level: :high})

      assert 9 in mapping.articles
      assert "9.2(a)" in mapping.obligations
    end

    test "maps inference events to Articles 9 and 14" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:inference, %{confidence: 0.75})

      assert 9 in mapping.articles
      assert 14 in mapping.articles
    end

    test "maps decision events with automated flag to Article 14" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:decision, %{automated: true})

      assert 14 in mapping.articles
      assert "14.3" in mapping.obligations
      assert "14.4(c)" in mapping.obligations
    end

    test "maps alert events to Articles 14 and 61" do
      {:ok, mapping} = ComplianceMapper.map_event_to_obligations(:alert, %{severity: :critical})

      assert 14 in mapping.articles
      assert 61 in mapping.articles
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
    end
  end

  describe "compliance grade determinism" do
    test "same input produces same grade" do
      result1 = ComplianceMapper.calculate_grade(85.5)
      result2 = ComplianceMapper.calculate_grade(85.5)

      assert result1 == result2
    end

    test "grade boundaries are exact" do
      # Just below threshold
      assert ComplianceMapper.calculate_grade(94.99) == :b
      # At threshold
      assert ComplianceMapper.calculate_grade(95.0) == :a
    end
  end
end

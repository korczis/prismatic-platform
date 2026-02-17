defmodule PrismaticOsintCore.Intelligence.CorrelationEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Intelligence.CorrelationEngine
  alias PrismaticOsintCore.Schemas.Finding

  describe "correlate/2" do
    test "correlates findings with matching ICO identifiers" do
      findings = [
        Finding.new(
          title: "ARES Registration",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          metadata: %{ico: "21893641", company_name: "Navigara AI"}
        ),
        Finding.new(
          title: "Court Record Clean",
          category: :legal,
          risk_level: :low,
          confidence: 0.90,
          metadata: %{ico: "21893641"}
        )
      ]

      assert {:ok, result} = CorrelationEngine.correlate(findings)
      assert length(result.entities) >= 1
      assert result.statistics.total_findings == 2
      assert result.statistics.unique_entities >= 1
    end

    test "keeps separate entities for different ICOs" do
      findings = [
        Finding.new(
          title: "Company A",
          category: :identity,
          risk_level: :low,
          confidence: 0.90,
          metadata: %{ico: "12345678"}
        ),
        Finding.new(
          title: "Company B",
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          metadata: %{ico: "87654321"}
        )
      ]

      assert {:ok, result} = CorrelationEngine.correlate(findings)
      assert result.statistics.unique_entities == 2
    end

    test "handles empty findings list" do
      assert {:ok, result} = CorrelationEngine.correlate([])
      assert result.entities == []
      assert result.statistics.total_findings == 0
    end

    test "returns correlation statistics" do
      findings = [
        Finding.new(
          title: "Finding 1",
          category: :legal,
          risk_level: :low,
          confidence: 0.9,
          metadata: %{ico: "21893641"}
        )
      ]

      assert {:ok, result} = CorrelationEngine.correlate(findings)
      assert is_map(result.statistics)
      assert is_integer(result.statistics.processing_time_ms)
      assert result.statistics.processing_time_ms >= 0
    end

    test "filters by minimum confidence" do
      findings = [
        Finding.new(
          title: "High Confidence",
          category: :legal,
          risk_level: :low,
          confidence: 0.9,
          metadata: %{ico: "11111111"}
        ),
        Finding.new(
          title: "Low Confidence",
          category: :legal,
          risk_level: :low,
          confidence: 0.1,
          metadata: %{ico: "22222222"}
        )
      ]

      assert {:ok, result} = CorrelationEngine.correlate(findings, min_confidence: 0.5)
      assert Enum.all?(result.entities, fn e -> e.confidence >= 0.5 end)
    end
  end

  describe "resolve_entities/2" do
    test "returns resolved entity list" do
      findings = [
        Finding.new(
          title: "Test Entity",
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          metadata: %{ico: "21893641"}
        )
      ]

      assert {:ok, entities} = CorrelationEngine.resolve_entities(findings)
      assert is_list(entities)
      assert length(entities) >= 1
    end
  end

  describe "bayesian_fusion/1" do
    test "returns prior for empty list" do
      assert CorrelationEngine.bayesian_fusion([]) == 0.5
    end

    test "single high confidence increases from prior" do
      result = CorrelationEngine.bayesian_fusion([0.9])
      assert result > 0.5
    end

    test "multiple agreeing sources increase confidence" do
      single = CorrelationEngine.bayesian_fusion([0.8])
      double = CorrelationEngine.bayesian_fusion([0.8, 0.8])
      triple = CorrelationEngine.bayesian_fusion([0.8, 0.8, 0.8])

      assert double > single
      assert triple > double
    end

    test "result is bounded between 0 and 1" do
      result = CorrelationEngine.bayesian_fusion([0.99, 0.99, 0.99, 0.99])
      assert result >= 0.0
      assert result <= 1.0
    end

    test "low confidence sources still increase from prior" do
      result = CorrelationEngine.bayesian_fusion([0.6, 0.6])
      assert result > 0.5
    end
  end

  describe "apply_time_decay/2" do
    test "recent timestamp has minimal decay" do
      recent = DateTime.utc_now() |> DateTime.add(-1, :day)
      result = CorrelationEngine.apply_time_decay(0.95, recent)
      assert result > 0.9
    end

    test "old timestamp has significant decay" do
      old = DateTime.utc_now() |> DateTime.add(-365, :day)
      result = CorrelationEngine.apply_time_decay(0.95, old)
      assert result < 0.5
    end

    test "decay is monotonically decreasing" do
      base = 0.95
      t1 = DateTime.utc_now() |> DateTime.add(-30, :day)
      t2 = DateTime.utc_now() |> DateTime.add(-60, :day)
      t3 = DateTime.utc_now() |> DateTime.add(-90, :day)

      r1 = CorrelationEngine.apply_time_decay(base, t1)
      r2 = CorrelationEngine.apply_time_decay(base, t2)
      r3 = CorrelationEngine.apply_time_decay(base, t3)

      assert r1 > r2
      assert r2 > r3
    end
  end

  describe "build_timeline/2" do
    test "groups findings by month" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      findings = [
        Finding.new(
          title: "January Finding",
          category: :legal,
          risk_level: :low,
          confidence: 0.9,
          inserted_at: now
        ),
        Finding.new(
          title: "January Finding 2",
          category: :financial,
          risk_level: :medium,
          confidence: 0.85,
          inserted_at: now
        )
      ]

      assert {:ok, timeline} = CorrelationEngine.build_timeline(findings)
      assert is_list(timeline.periods)
      assert length(timeline.periods) >= 1
    end

    test "handles empty findings" do
      assert {:ok, timeline} = CorrelationEngine.build_timeline([])
      assert timeline.periods == []
    end
  end
end

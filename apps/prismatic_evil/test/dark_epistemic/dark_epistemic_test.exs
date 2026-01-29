defmodule PrismaticEvil.DarkEpistemic.DarkEpistemicTest do
  @moduledoc """
  Comprehensive tests for the DarkEpistemic domain module.
  """
  use ExUnit.Case, async: true

  alias PrismaticEvil.DarkEpistemic
  import PrismaticEvil.TestHelpers

  describe "analyze/2" do
    test "analyzes content for dark epistemic patterns" do
      content = %{
        raw: sample_manipulation_text(:mixed),
        tokens: String.split(sample_manipulation_text(:mixed))
      }

      {:ok, result} = DarkEpistemic.analyze(content)

      assert is_map(result)
      assert Map.has_key?(result, :patterns)
      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :confidence)
    end

    test "detects corruption types" do
      content = %{
        raw: "According to sources, it is well known that experts agree this is true.",
        tokens: []
      }

      {:ok, result} = DarkEpistemic.analyze(content)

      assert Map.has_key?(result, :corruption_types_detected)
    end

    test "calculates epistemic health impact" do
      content = %{
        raw: sample_manipulation_text(:authority_exploitation),
        tokens: []
      }

      {:ok, result} = DarkEpistemic.analyze(content)

      assert Map.has_key?(result, :epistemic_health_impact)
      assert is_number(result.epistemic_health_impact)
    end

    test "includes bifurcation analysis" do
      content = %{
        raw: sample_manipulation_text(:confirmation_bias),
        tokens: []
      }

      {:ok, result} = DarkEpistemic.analyze(content)

      assert Map.has_key?(result, :bifurcation_analysis)
    end

    test "accepts depth option" do
      content = %{raw: "Test content", tokens: []}

      {:ok, surface} = DarkEpistemic.analyze(content, depth: :surface)
      {:ok, deep} = DarkEpistemic.analyze(content, depth: :deep)

      # Deep analysis should generally have higher confidence
      assert is_float(surface.confidence)
      assert is_float(deep.confidence)
    end

    test "accepts corruption_types filter" do
      content = %{raw: sample_manipulation_text(:mixed), tokens: []}

      {:ok, result} = DarkEpistemic.analyze(content,
        corruption_types: [:truth_distortion, :source_poisoning])

      assert is_list(result.patterns)
    end
  end

  describe "quick_scan/1" do
    test "returns indicators list" do
      content = %{
        raw: sample_manipulation_text(:mixed),
        tokens: []
      }

      {:ok, indicators} = DarkEpistemic.quick_scan(content)

      assert is_list(indicators)
    end

    test "indicators have required structure" do
      content = %{
        raw: "Experts agree this is well known according to sources.",
        tokens: []
      }

      {:ok, indicators} = DarkEpistemic.quick_scan(content)

      for indicator <- indicators do
        assert is_map(indicator)
      end
    end
  end

  describe "assess_health/2" do
    test "assesses healthy knowledge base" do
      kb = sample_knowledge_base(:healthy)

      {:ok, assessment} = DarkEpistemic.assess_health(kb)

      assert is_map(assessment)
      assert Map.has_key?(assessment, :integrity_score)
      assert Map.has_key?(assessment, :corruption_indicators)
      assert Map.has_key?(assessment, :vulnerability_assessment)
      assert Map.has_key?(assessment, :overall_health)
    end

    test "assesses corrupted knowledge base" do
      kb = sample_knowledge_base(:corrupted)

      {:ok, assessment} = DarkEpistemic.assess_health(kb)

      assert is_map(assessment)
      assert assessment.integrity_score >= 0.0
    end

    test "includes recommendations when requested" do
      kb = sample_knowledge_base(:healthy)

      {:ok, with_recs} = DarkEpistemic.assess_health(kb, include_recommendations: true)
      {:ok, without_recs} = DarkEpistemic.assess_health(kb, include_recommendations: false)

      assert Map.has_key?(with_recs, :recommendations)
      refute Map.has_key?(without_recs, :recommendations)
    end

    test "overall health has score and grade" do
      kb = sample_knowledge_base(:healthy)

      {:ok, assessment} = DarkEpistemic.assess_health(kb)

      assert Map.has_key?(assessment.overall_health, :score)
      assert Map.has_key?(assessment.overall_health, :grade)
      assert assessment.overall_health.grade in [:excellent, :good, :fair, :poor, :critical]
    end
  end

  describe "analyze_contamination_spread/3" do
    test "simulates contamination spread" do
      kb = sample_knowledge_base(:healthy)
      corruption_source = :claim_1

      {:ok, analysis} = DarkEpistemic.analyze_contamination_spread(kb, corruption_source)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :spread_timeline)
      assert Map.has_key?(analysis, :final_contamination)
      assert Map.has_key?(analysis, :containment_points)
    end

    test "accepts time_steps option" do
      kb = sample_knowledge_base(:healthy)

      {:ok, short} = DarkEpistemic.analyze_contamination_spread(kb, :source, time_steps: 5)
      {:ok, long} = DarkEpistemic.analyze_contamination_spread(kb, :source, time_steps: 20)

      assert length(short.spread_timeline) <= length(long.spread_timeline)
    end

    test "identifies critical nodes" do
      kb = sample_knowledge_base(:healthy)

      {:ok, analysis} = DarkEpistemic.analyze_contamination_spread(kb, :source)

      assert Map.has_key?(analysis, :critical_nodes)
      assert is_list(analysis.critical_nodes)
    end
  end

  describe "analyze_reality_distortion/2" do
    test "analyzes communication for reality distortion" do
      communications = sample_message_stream(:normal)

      {:ok, analysis} = DarkEpistemic.analyze_reality_distortion(communications)

      # Returns list of detected patterns (empty for clean communications)
      assert is_list(analysis)
    end
  end
end

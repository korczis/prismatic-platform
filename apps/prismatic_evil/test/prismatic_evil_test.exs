defmodule PrismaticEvilTest do
  @moduledoc """
  Comprehensive test suite for the main PrismaticEvil module API.
  Tests the primary analysis interface and integration across all domains.
  """
  use ExUnit.Case, async: true

  import PrismaticEvil.TestHelpers

  describe "analyze/2" do
    test "analyzes text content successfully" do
      text = sample_manipulation_text(:mixed)

      {:ok, result} = PrismaticEvil.analyze(text)

      assert is_map(result)
      assert Map.has_key?(result, :content_hash)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :domain_results)
      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :countermeasures)
    end

    test "analyzes message list content" do
      messages = sample_message_stream(:normal)

      {:ok, result} = PrismaticEvil.analyze(messages)

      assert is_map(result)
      assert Map.has_key?(result, :domain_results)
    end

    test "accepts depth option" do
      text = sample_manipulation_text(:confirmation_bias)

      {:ok, surface} = PrismaticEvil.analyze(text, depth: :surface)
      {:ok, deep} = PrismaticEvil.analyze(text, depth: :deep)

      assert surface.analysis_depth == :surface
      assert deep.analysis_depth == :deep
    end

    test "accepts domain filter option" do
      text = sample_manipulation_text(:mixed)

      {:ok, result} = PrismaticEvil.analyze(text, domains: [:dark_epistemic, :manipulation])

      # Should only analyze specified domains
      domain_keys = Map.keys(result.domain_results)
      assert :dark_epistemic in domain_keys
      assert :manipulation in domain_keys
    end

    test "calculates severity from patterns" do
      text = sample_manipulation_text(:gaslighting)

      {:ok, result} = PrismaticEvil.analyze(text)

      # Severity can be from either scale depending on pattern detection
      valid_severities = [:benign, :concerning, :harmful, :severe, :critical, :low, :medium, :high]
      assert result.severity in valid_severities
    end

    test "calculates confidence score" do
      text = sample_manipulation_text(:clean)

      {:ok, result} = PrismaticEvil.analyze(text)

      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "generates countermeasures" do
      text = sample_manipulation_text(:mixed)

      {:ok, result} = PrismaticEvil.analyze(text)

      assert is_list(result.countermeasures)
    end

    test "returns error for unsupported content type" do
      {:error, reason} = PrismaticEvil.analyze({:unsupported, :tuple})

      assert reason == :unsupported_content_type
    end

    test "generates content hash" do
      text = sample_manipulation_text(:confirmation_bias)

      {:ok, result} = PrismaticEvil.analyze(text)

      assert is_binary(result.content_hash)
      assert String.length(result.content_hash) == 64  # SHA256 hex
    end
  end

  describe "detect_patterns/1" do
    test "detects patterns in manipulation text" do
      text = sample_manipulation_text(:mixed)

      {:ok, patterns} = PrismaticEvil.detect_patterns(text)

      assert is_list(patterns)
    end

    test "returns sorted patterns by confidence" do
      text = sample_manipulation_text(:mixed)

      {:ok, patterns} = PrismaticEvil.detect_patterns(text)

      if length(patterns) >= 2 do
        confidences = Enum.map(patterns, & &1.confidence)
        assert confidences == Enum.sort(confidences, :desc)
      end
    end

    test "clean text returns minimal patterns" do
      text = sample_manipulation_text(:clean)

      {:ok, patterns} = PrismaticEvil.detect_patterns(text)

      assert is_list(patterns)
      # Clean text should have fewer high-confidence patterns
      high_confidence = Enum.filter(patterns, &(&1.confidence > 0.8))
      assert length(high_confidence) < 5
    end
  end

  describe "simulate_attack/3" do
    test "simulates epistemic capture attack" do
      profile = sample_target_profile(:medium)

      {:ok, simulation} = PrismaticEvil.simulate_attack(:epistemic_capture, profile)

      assert is_map(simulation)
    end

    test "simulates consensus manufacturing" do
      profile = sample_target_profile(:high)

      {:ok, simulation} = PrismaticEvil.simulate_attack(:consensus_manufacturing, profile)

      assert is_map(simulation)
    end

    test "simulates cognitive overload" do
      profile = sample_target_profile(:medium)

      {:ok, simulation} = PrismaticEvil.simulate_attack(:cognitive_overload, profile)

      assert is_map(simulation)
    end
  end

  describe "generate_defense/2" do
    test "generates defense strategy for patterns" do
      patterns = [
        %{type: :truth_distortion, severity: :high, confidence: 0.8},
        %{type: :manipulation, severity: :medium, confidence: 0.7}
      ]

      {:ok, defense} = PrismaticEvil.generate_defense(patterns)

      assert is_map(defense)
      assert Map.has_key?(defense, :priority_defenses)
      assert Map.has_key?(defense, :long_term_recommendations)
    end

    test "generates defense with context" do
      patterns = [%{type: :cognitive_warfare, severity: :high, confidence: 0.8}]
      context = %{target_vulnerability: :high}

      {:ok, defense} = PrismaticEvil.generate_defense(patterns, context)

      assert is_map(defense)
    end
  end

  describe "analyze_discourse/2" do
    test "analyzes message discourse" do
      messages = sample_message_stream(:normal)

      {:ok, analysis} = PrismaticEvil.analyze_discourse(messages)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :message_count)
    end

    test "analyzes escalation discourse" do
      messages = sample_message_stream(:escalation)

      {:ok, analysis} = PrismaticEvil.analyze_discourse(messages)

      assert is_map(analysis)
    end
  end

  describe "detect_gaslighting/1" do
    test "analyzes communication for gaslighting" do
      history = sample_message_stream(:normal)

      {:ok, analysis} = PrismaticEvil.detect_gaslighting(history)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :detected)
      assert Map.has_key?(analysis, :patterns)
    end
  end

  describe "epistemic_health/2" do
    test "assesses healthy knowledge base" do
      kb = sample_knowledge_base(:healthy)

      {:ok, assessment} = PrismaticEvil.epistemic_health(kb)

      assert is_map(assessment)
      assert Map.has_key?(assessment, :integrity_score)
    end

    test "assesses corrupted knowledge base" do
      kb = sample_knowledge_base(:corrupted)

      {:ok, assessment} = PrismaticEvil.epistemic_health(kb)

      assert is_map(assessment)
    end

    test "assesses circular knowledge base" do
      kb = sample_knowledge_base(:circular)

      {:ok, assessment} = PrismaticEvil.epistemic_health(kb)

      assert is_map(assessment)
    end
  end
end

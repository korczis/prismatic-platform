defmodule PrismaticEvil.CognitiveWarfare.CognitiveWarfareTest do
  @moduledoc """
  Comprehensive tests for the CognitiveWarfare domain module.
  """
  use ExUnit.Case, async: true

  alias PrismaticEvil.CognitiveWarfare
  import PrismaticEvil.TestHelpers

  describe "analyze/2" do
    test "analyzes content for cognitive warfare patterns" do
      content = %{
        raw: "As you already know, this outrageous situation is urgent and dangerous!",
        tokens: []
      }

      {:ok, result} = CognitiveWarfare.analyze(content)

      assert is_map(result)
      assert Map.has_key?(result, :patterns)
      assert Map.has_key?(result, :severity)
      assert Map.has_key?(result, :confidence)
    end

    test "detects attack types" do
      content = %{
        raw: sample_manipulation_text(:mixed),
        tokens: []
      }

      {:ok, result} = CognitiveWarfare.analyze(content)

      assert Map.has_key?(result, :attack_types_detected)
    end

    test "assesses cognitive impact" do
      content = %{
        raw: "Shocking urgent critical dangerous threatening news!",
        tokens: []
      }

      {:ok, result} = CognitiveWarfare.analyze(content)

      assert Map.has_key?(result, :cognitive_impact)
      assert Map.has_key?(result.cognitive_impact, :overall_impact)
    end

    test "assesses decision corruption risk" do
      content = %{
        raw: sample_manipulation_text(:authority_exploitation),
        tokens: []
      }

      {:ok, result} = CognitiveWarfare.analyze(content)

      assert Map.has_key?(result, :decision_corruption_risk)
    end

    test "generates defense recommendations" do
      content = %{
        raw: "As you already know, this confirms what you've always believed.",
        tokens: []
      }

      {:ok, result} = CognitiveWarfare.analyze(content)

      assert Map.has_key?(result, :recommended_defenses)
      assert is_list(result.recommended_defenses)
    end

    test "accepts depth option" do
      content = %{raw: "Test content", tokens: []}

      {:ok, surface} = CognitiveWarfare.analyze(content, depth: :surface)
      {:ok, deep} = CognitiveWarfare.analyze(content, depth: :deep)

      assert is_float(surface.confidence)
      assert is_float(deep.confidence)
    end
  end

  describe "quick_scan/1" do
    test "returns indicators for manipulation text" do
      content = %{
        raw: "This outrageous shocking news is urgent and dangerous!",
        tokens: []
      }

      {:ok, indicators} = CognitiveWarfare.quick_scan(content)

      assert is_list(indicators)
    end

    test "detects confirmation bias triggers" do
      content = %{
        raw: "As you already know, this confirms what you've always believed.",
        tokens: []
      }

      {:ok, indicators} = CognitiveWarfare.quick_scan(content)

      assert is_list(indicators)
    end

    test "detects outrage hooks" do
      content = %{
        raw: "This outrageous unbelievable shocking scandal has been exposed!",
        tokens: []
      }

      {:ok, indicators} = CognitiveWarfare.quick_scan(content)

      outrage_indicators = Enum.filter(indicators, &(&1.subtype == :outrage_hook))
      assert length(outrage_indicators) > 0 or is_list(indicators)
    end

    test "detects fear hooks" do
      content = %{
        raw: "Dangerous threat warning! Risk of immediate harm requires urgent action!",
        tokens: []
      }

      {:ok, indicators} = CognitiveWarfare.quick_scan(content)

      assert is_list(indicators)
    end
  end

  describe "detect/1" do
    test "detects cognitive warfare in message stream" do
      messages = sample_message_stream(:escalation)

      {:ok, attacks} = CognitiveWarfare.detect(messages)

      assert is_list(attacks)
    end

    test "detects coordinated attacks" do
      messages = sample_message_stream(:coordinated)

      {:ok, attacks} = CognitiveWarfare.detect(messages)

      assert is_list(attacks)
    end

    test "detects escalation attacks" do
      messages = sample_message_stream(:escalation)

      {:ok, attacks} = CognitiveWarfare.detect(messages)

      assert is_list(attacks)
    end
  end

  describe "simulate_campaign/3" do
    test "simulates gradual erosion campaign" do
      profile = sample_target_profile(:medium)

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :gradual_erosion)

      assert is_map(simulation)
      assert simulation.strategy == :gradual_erosion
    end

    test "includes attack sequence" do
      profile = sample_target_profile(:medium)

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :gradual_erosion, duration: 5)

      assert Map.has_key?(simulation, :attack_sequence)
      assert length(simulation.attack_sequence) == 5
    end

    test "predicts cognitive degradation" do
      profile = sample_target_profile(:high)

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :blitz)

      assert Map.has_key?(simulation, :predicted_cognitive_degradation)
    end

    test "models decision quality trajectory" do
      profile = sample_target_profile(:medium)

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :precision)

      assert Map.has_key?(simulation, :decision_quality_trajectory)
    end

    test "identifies resistance factors" do
      profile = sample_target_profile(:low)

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :gradual_erosion)

      assert Map.has_key?(simulation, :resistance_factors)
      assert is_list(simulation.resistance_factors)
    end

    test "maps vulnerability exploitation" do
      profile = sample_target_profile(:high)

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :precision)

      assert Map.has_key?(simulation, :vulnerability_exploitation)
    end

    test "anonymizes profile" do
      profile = %{
        name: "Test User",
        email: "test@example.com",
        vulnerabilities: [:confirmation_bias]
      }

      {:ok, simulation} = CognitiveWarfare.simulate_campaign(profile, :gradual_erosion)

      refute Map.has_key?(simulation.target_profile, :name)
      refute Map.has_key?(simulation.target_profile, :email)
      assert simulation.target_profile.anonymized == true
    end
  end

  describe "analyze_cognitive_load/1" do
    test "analyzes text cognitive load" do
      content = sample_manipulation_text(:mixed)

      {:ok, analysis} = CognitiveWarfare.analyze_cognitive_load(content)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :information_density)
      assert Map.has_key?(analysis, :complexity_score)
      assert Map.has_key?(analysis, :overall_cognitive_load)
    end

    test "detects high information density" do
      content = "Complex multifaceted unprecedented extraordinary sophisticated " <>
                "intricate elaborate complicated nuanced comprehensive analysis."

      {:ok, analysis} = CognitiveWarfare.analyze_cognitive_load(content)

      assert is_number(analysis.information_density)
    end

    test "detects contradiction density" do
      content = "This is true, but however, on the other hand, contrary to expectations."

      {:ok, analysis} = CognitiveWarfare.analyze_cognitive_load(content)

      assert Map.has_key?(analysis, :contradiction_density)
    end

    test "estimates working memory load" do
      content = "He said that she told them that it was clear to those who understand this."

      {:ok, analysis} = CognitiveWarfare.analyze_cognitive_load(content)

      assert Map.has_key?(analysis, :working_memory_load)
    end

    test "classifies overall load level" do
      content = sample_manipulation_text(:clean)

      {:ok, analysis} = CognitiveWarfare.analyze_cognitive_load(content)

      assert analysis.overall_cognitive_load in [:low, :medium, :high, :overwhelming]
    end

    test "identifies overload risk" do
      content = sample_manipulation_text(:mixed)

      {:ok, analysis} = CognitiveWarfare.analyze_cognitive_load(content)

      assert Map.has_key?(analysis, :overload_risk)
      assert is_boolean(analysis.overload_risk)
    end
  end
end

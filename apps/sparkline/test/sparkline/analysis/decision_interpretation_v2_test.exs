defmodule Sparkline.Analysis.DecisionInterpretationV2Test do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.{
    DecisionInterpretationV2,
    InterpretationBridge,
    InterpretationTemplates
  }

  describe "interpret/1" do
    test "generates all required sections" do
      analysis = sample_analysis_result()
      interpretation = DecisionInterpretationV2.interpret(analysis)

      assert Map.has_key?(interpretation, :what_this_means)
      assert Map.has_key?(interpretation, :limiting_factors)
      assert Map.has_key?(interpretation, :improvement_levers)
      assert Map.has_key?(interpretation, :recommended_action)
      assert Map.has_key?(interpretation, :confidence_and_limits)
    end

    test "normalizes baseline performance correctly" do
      analysis = sample_analysis_result(viral_potential: 0.48, platform: "x")
      interpretation = DecisionInterpretationV2.interpret(analysis)

      # Should recognize ~50% as baseline normal
      assert String.contains?(interpretation.what_this_means, "baseline")
      assert String.contains?(interpretation.what_this_means, "48%")
      assert String.contains?(interpretation.what_this_means, "50%")
    end

    test "identifies weak signals correctly" do
      analysis =
        sample_analysis_result(
          subscores: %{
            emotional_contagion: 0.2,
            social_amplification: 0.7,
            content_shareability: 0.3,
            engagement_triggers: 0.8
          }
        )

      interpretation = DecisionInterpretationV2.interpret(analysis)

      # Should identify emotional_contagion as weakest
      assert String.contains?(interpretation.limiting_factors, "signal")
      assert String.contains?(interpretation.improvement_levers, "emotional")
    end

    test "handles missing data gracefully" do
      minimal_analysis = %{viral_potential: 0.45}
      interpretation = DecisionInterpretationV2.interpret(minimal_analysis)

      assert interpretation.what_this_means
      assert interpretation.confidence_and_limits
      assert String.contains?(interpretation.confidence_and_limits, "limit")
    end
  end

  describe "epistemic integrity" do
    test "never reinterprets scores as probabilities" do
      analysis = sample_analysis_result(viral_potential: 0.75)
      interpretation = DecisionInterpretationV2.interpret(analysis)
      text = format_all_text(interpretation)

      refute String.contains?(String.downcase(text), "75% chance")
      refute String.contains?(String.downcase(text), "75% likely")
      refute String.contains?(String.downcase(text), "75% probability")
    end

    test "avoids marketing language" do
      analysis = sample_analysis_result(viral_potential: 0.85)
      interpretation = DecisionInterpretationV2.interpret(analysis)
      text = format_all_text(interpretation)

      refute String.contains?(String.downcase(text), "go viral")
      refute String.contains?(String.downcase(text), "guaranteed")
      refute String.contains?(String.downcase(text), "explosive")
      refute String.contains?(String.downcase(text), "massive reach")
    end

    test "always includes uncertainty communication" do
      analysis = sample_analysis_result()
      interpretation = DecisionInterpretationV2.interpret(analysis)

      assert String.contains?(interpretation.confidence_and_limits, "measure")
      assert String.contains?(interpretation.confidence_and_limits, "confidence")
    end

    test "grounds recommendations in signals" do
      analysis =
        sample_analysis_result(
          subscores: %{
            emotional_contagion: 0.3,
            social_amplification: 0.6,
            content_shareability: 0.5,
            engagement_triggers: 0.2
          }
        )

      interpretation = DecisionInterpretationV2.interpret(analysis)

      # Should recommend based on weakest signals
      assert String.contains?(interpretation.improvement_levers, "trigger") or
               String.contains?(interpretation.improvement_levers, "emotional")
    end
  end

  describe "template system" do
    test "selects high-performing template correctly" do
      analysis =
        sample_analysis_result(
          viral_potential: 0.72,
          confidence: 0.75,
          subscores: all_strong_subscores()
        )

      measurements = extract_measurements(analysis)
      signal_analysis = analyze_signals(measurements)

      template = InterpretationTemplates.get_template(signal_analysis, measurements)

      assert String.contains?(template.what_this_means, "strong engagement signals")
      assert String.contains?(template.recommended_action, "Publish during peak")
    end

    test "selects baseline template correctly" do
      analysis =
        sample_analysis_result(
          viral_potential: 0.51,
          confidence: 0.6
        )

      measurements = extract_measurements(analysis)
      signal_analysis = analyze_signals(measurements)

      template = InterpretationTemplates.get_template(signal_analysis, measurements)

      assert String.contains?(template.what_this_means, "aligns with typical")
      assert String.contains?(template.recommended_action, "standard expectations")
    end

    test "selects improvable template correctly" do
      analysis =
        sample_analysis_result(
          viral_potential: 0.35,
          confidence: 0.6,
          subscores: weak_subscores(),
          counterfactuals: high_improvement_scenarios()
        )

      measurements = extract_measurements(analysis)
      signal_analysis = analyze_signals(measurements)

      template = InterpretationTemplates.get_template(signal_analysis, measurements)

      assert String.contains?(template.what_this_means, "below")
      assert String.contains?(template.recommended_action, "Revise")
    end
  end

  describe "InterpretationBridge" do
    test "maintains backward compatibility" do
      analysis = sample_analysis_result()

      # Both paths should work
      enhanced = InterpretationBridge.interpret_analysis(analysis, use_enhanced: true)
      legacy = InterpretationBridge.interpret_analysis(analysis, use_enhanced: false)

      assert enhanced.what_this_means
      assert legacy.what_this_means
      assert enhanced.recommended_action
      assert legacy.recommended_action
    end

    test "generates API response correctly" do
      analysis = sample_analysis_result()
      response = InterpretationBridge.build_api_response(analysis)

      assert response.engine_output.viral_potential
      assert response.interpretation
      assert response.decision_brief
      assert response.metadata.interpretation_method
    end

    test "comparison mode works" do
      analysis = sample_analysis_result()
      comparison = InterpretationBridge.compare_interpretations(analysis)

      assert comparison.enhanced
      assert comparison.legacy
      assert comparison.differences
    end
  end

  describe "validate_interpretation/1" do
    test "accepts valid interpretation" do
      interpretation = %{
        what_this_means: "Content measures at 50% baseline.",
        limiting_factors: "Platform algorithms determine reach.",
        improvement_levers: "Add specific examples.",
        recommended_action: "Publish during peak hours.",
        confidence_and_limits:
          "Moderate confidence (0.6). Measurements indicate signals, not guarantees."
      }

      assert {:ok, ^interpretation} =
               DecisionInterpretationV2.validate_interpretation(interpretation)
    end

    test "rejects probability reinterpretation" do
      interpretation = %{
        what_this_means: "75% chance of going viral.",
        limiting_factors: "Nothing",
        improvement_levers: "Nothing",
        recommended_action: "Post it",
        confidence_and_limits: "High"
      }

      assert {:error, violations} =
               DecisionInterpretationV2.validate_interpretation(interpretation)

      assert Enum.any?(violations, &String.contains?(&1, "probabilities"))
    end

    test "rejects marketing language" do
      interpretation = %{
        what_this_means: "Will go viral guaranteed.",
        limiting_factors: "Nothing",
        improvement_levers: "Nothing",
        recommended_action: "Post for massive reach",
        confidence_and_limits: "High"
      }

      assert {:error, violations} =
               DecisionInterpretationV2.validate_interpretation(interpretation)

      assert Enum.any?(violations, &String.contains?(&1, "marketing"))
    end
  end

  # Helper functions

  defp sample_analysis_result(overrides \\ []) do
    base = %{
      viral_potential: 0.52,
      subscores: %{
        emotional_contagion: 0.5,
        social_amplification: 0.5,
        content_shareability: 0.5,
        engagement_triggers: 0.5
      },
      platform_intelligence: %{
        primary_platform: "x",
        platform_scores: %{
          "x" => 0.52,
          "instagram" => 0.45,
          "linkedin" => 0.58
        }
      },
      confidence: 0.6,
      confidence_score: 0.6,
      epistemic_warnings: [],
      weak_signals: [],
      counterfactuals: %{
        scenarios: []
      },
      features: %{
        word_count: 100,
        has_question: false
      },
      platform_gates: %{
        user_requested_platform: "x"
      }
    }

    deep_merge(base, Enum.into(overrides, %{}))
  end

  defp all_strong_subscores do
    %{
      emotional_contagion: 0.75,
      social_amplification: 0.8,
      content_shareability: 0.7,
      engagement_triggers: 0.72
    }
  end

  defp weak_subscores do
    %{
      emotional_contagion: 0.25,
      social_amplification: 0.3,
      content_shareability: 0.35,
      engagement_triggers: 0.2
    }
  end

  defp high_improvement_scenarios do
    [
      %{description: "Add emotional hook", predicted_improvement: 0.25},
      %{description: "Include question", predicted_improvement: 0.20}
    ]
  end

  defp format_all_text(interpretation) do
    interpretation
    |> Map.values()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp extract_measurements(analysis) do
    # Simplified version of DecisionInterpretationV2's extract_measurements
    %{
      viral_potential: analysis[:viral_potential] || 0.5,
      subscores: analysis[:subscores] || %{},
      platform: get_in(analysis, [:platform_intelligence, :primary_platform]) || "x",
      platform_scores: get_in(analysis, [:platform_intelligence, :platform_scores]) || %{},
      confidence: analysis[:confidence] || 0.5,
      uncertainty_indicators: %{},
      counterfactuals: analysis[:counterfactuals] || [],
      features: analysis[:features] || %{},
      gates: analysis[:platform_gates] || %{}
    }
  end

  defp analyze_signals(measurements) do
    # Simplified signal analysis for testing
    %{
      baseline: 0.50,
      relative_position: :at_baseline,
      signal_categories: %{strong: [], moderate: [], weak: [], absent: []},
      weakest_signals: [],
      strongest_signals: [],
      improvement_potential: :moderate,
      signal_completeness: 0.75,
      platform_fit: 0.5
    }
  end

  defp deep_merge(base, overrides) do
    Map.merge(base, overrides, fn
      _k, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _k, _v1, v2 -> v2
    end)
  end
end

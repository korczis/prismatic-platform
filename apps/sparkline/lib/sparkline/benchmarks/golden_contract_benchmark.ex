defmodule Sparkline.Benchmarks.GoldenContractBenchmark do
  @moduledoc """
  Reproducible benchmark to validate Golden JSON contract compliance.

  Usage:
    mix run -e "Sparkline.Benchmarks.GoldenContractBenchmark.run()"
  """

  alias Sparkline.Analysis.ResponseFormatter
  require Logger

  @test_inputs [
    # Text-only variations
    %{content: "Short text", platform: "x"},
    %{content: String.duplicate("Long content ", 100), platform: "facebook"},
    %{content: "Is this a question?", platform: "linkedin"},
    %{content: "Check out https://example.com", platform: "instagram"},
    %{content: "#trending #viral #content", platform: "tiktok"},

    # Different content types
    %{content: "🎉 Emoji heavy 🚀 content 💯"},
    %{content: "ALL CAPS CONTENT FOR EMPHASIS"},
    %{content: "content with\nmultiple\nlines"},
    %{content: "@mention someone in content"},
    %{content: "1. Numbered list\n2. Second item\n3. Third item"},

    # Edge cases
    # Empty
    %{content: ""},
    # Whitespace only
    %{content: " "},
    # Single character
    %{content: "a"},

    # Platform variations
    %{content: "Same content", platform: "x"},
    %{content: "Same content", platform: "facebook"},
    %{content: "Same content", platform: "instagram"},
    %{content: "Same content", platform: "linkedin"},
    %{content: "Same content", platform: "tiktok"},
    %{content: "Same content", platform: "threads"},

    # Mixed languages
    %{content: "Hello world 你好世界"},
    %{content: "Emoji test 🇺🇸 🇨🇳 🇯🇵"},

    # Special characters
    %{content: "Special chars: !@#$%^&*()"},
    %{content: "Math symbols: ∑ ∏ ∫ √"},

    # Question variations
    %{content: "What do you think?"},
    %{content: "How does this work?"},
    %{content: "Why is this important?"},
    %{content: "When should we start?"},
    %{content: "Where are we going?"},

    # Call to action variations
    %{content: "Click here to learn more"},
    %{content: "Share if you agree"},
    %{content: "Comment your thoughts below"},
    %{content: "Follow for more content"},
    %{content: "Like and subscribe"},

    # Storytelling
    %{content: "Once upon a time, there was a startup..."},
    %{content: "I learned something today..."},
    %{content: "This changed my life..."},

    # Data and statistics
    %{content: "90% of people don't know this"},
    %{content: "Studies show that..."},
    %{content: "According to research..."},

    # Controversial/engaging
    %{content: "Unpopular opinion: ..."},
    %{content: "Hot take: ..."},
    %{content: "Change my mind: ..."},

    # Lists and tips
    %{content: "5 tips for better productivity"},
    %{content: "Top 10 mistakes to avoid"},
    %{content: "3 simple steps to success"}
  ]

  def run do
    IO.puts("\n=== GOLDEN CONTRACT BENCHMARK ===")
    IO.puts("Testing #{length(@test_inputs)} input variations...")
    IO.puts("=" <> String.duplicate("=", 40))

    start_time = System.monotonic_time(:millisecond)
    results = Enum.map(@test_inputs, &analyze_and_validate/1)
    end_time = System.monotonic_time(:millisecond)

    metrics = calculate_metrics(results)
    print_report(metrics, results, end_time - start_time)
  end

  defp analyze_and_validate(input) do
    # Simulate the analysis pipeline
    mock_analysis_result = generate_mock_analysis(input)

    # Create proper input structure for ResponseFormatter
    formatted_input = %{
      content: input.content,
      platform: input.platform,
      input_type: "text",
      input_metadata: %{
        "platform" => input.platform || "x"
      },
      deterministic_seed: :rand.uniform(100_000),
      request_id: Ecto.UUID.generate(),
      timing: %{
        start: DateTime.utc_now(),
        analysis_start: DateTime.utc_now()
      }
    }

    # Format through ResponseFormatter
    formatted =
      ResponseFormatter.format_response(
        mock_analysis_result,
        formatted_input,
        false
      )

    # Validate structure
    validation = %{
      input: input,
      response: formatted,
      golden_shape_valid: validate_golden_shape(formatted),
      invariants: check_invariants(formatted),
      type_mismatches: find_type_mismatches(formatted),
      missing_keys: find_missing_keys(formatted),
      fallback_zeros: find_fallback_zeros(formatted),
      extensions_valid: validate_extensions(formatted)
    }

    validation
  end

  defp generate_mock_analysis(input) do
    # Generate realistic mock data based on input
    content_length = String.length(input.content || "")

    %{
      confidence_score: 0.3 + min(content_length * 0.01, 0.5),
      trait_analysis: %{
        status: "complete",
        method: "direct_trait_scoring",
        # Will be auto-generated
        insights: [],
        trait_profile: generate_trait_profile(),
        virality_scores: generate_virality_scores(content_length)
      },
      counterfactuals: %{
        scenarios: generate_counterfactuals()
      },
      epistemic_metadata: %{
        epistemic_status: "moderate_confidence"
      },
      platform_decision_gates: %{
        platforms: generate_platform_gates()
      }
    }
  end

  defp generate_trait_profile do
    # Generate realistic trait scores
    traits = [
      :openness,
      :conscientiousness,
      :extraversion,
      :agreeableness,
      :neuroticism,
      :creativity,
      :enthusiasm,
      :warmth,
      :analytical_thinking,
      :assertiveness,
      :curiosity,
      :empathy,
      :social_confidence,
      :leadership,
      :persistence,
      :risk_taking,
      :achievement_orientation
    ]

    Enum.reduce(traits, %{}, fn trait, acc ->
      # 0.3-0.7 range
      Map.put(acc, trait, :rand.uniform() * 0.4 + 0.3)
    end)
  end

  defp generate_virality_scores(content_length) do
    base_score = 0.3 + min(content_length * 0.005, 0.4)

    %{
      viral_potential: base_score,
      confidence: 0.7 + :rand.uniform() * 0.2,
      subscores: %{
        engagement_triggers: base_score * 1.1,
        content_shareability: base_score * 0.9,
        emotional_contagion: base_score * 0.8,
        social_amplification: base_score * 0.95
      },
      share_score: base_score * 0.9,
      risk_score: 0.5 - base_score * 0.3,
      reach_score: base_score * 0.85,
      comment_score: base_score * 0.75,
      dominant_category: "engagement_triggers",
      active_modalities: 20 + :rand.uniform(10),
      modality_scores: generate_modality_scores()
    }
  end

  defp generate_modality_scores do
    modalities = [
      :emotional_contagion,
      :alternative_consideration,
      :competition_engagement,
      :confidence_expression,
      :creative_risk_taking,
      :emotional_authenticity,
      :energy_display,
      :expertise_demonstration,
      :group_contribution,
      :humor,
      :influence_tactics,
      :joy_expression,
      :metaphor_usage,
      :original_ideas,
      :problem_reframing,
      :question_formulation,
      :recognition_seeking,
      :resilience_display,
      :risk_assessment,
      :social_initiation,
      :storytelling,
      :stress_expression,
      :success_celebration,
      :surprise_reactions,
      :teaching_approach,
      :trust_building,
      :wisdom_expression
    ]

    Enum.reduce(modalities, %{}, fn modality, acc ->
      Map.put(acc, modality, :rand.uniform() * 0.6 + 0.2)
    end)
  end

  defp generate_counterfactuals do
    [
      %{change: "structure_bullet_points", delta: 0.15 + :rand.uniform() * 0.2, confidence: 0.8},
      %{change: "headline_number_hook", delta: 0.1 + :rand.uniform() * 0.15, confidence: 0.85},
      %{change: "headline_question_hook", delta: 0.12 + :rand.uniform() * 0.18, confidence: 0.82}
    ]
  end

  defp generate_platform_gates do
    %{
      x: %{gate_pass_probability: 0.3 + :rand.uniform() * 0.4},
      facebook: %{gate_pass_probability: 0.25 + :rand.uniform() * 0.35},
      instagram: %{gate_pass_probability: 0.2 + :rand.uniform() * 0.3},
      linkedin: %{gate_pass_probability: 0.15 + :rand.uniform() * 0.25},
      tiktok: %{gate_pass_probability: 0.35 + :rand.uniform() * 0.4}
    }
  end

  defp validate_golden_shape(response) do
    required_keys = [
      "meta",
      "analysis",
      "analysis_traits",
      "platform_intelligence",
      "interpretation",
      "counterfactuals",
      "counterfactuals_all",
      "explanations",
      "debug_available",
      "extensions"
    ]

    Enum.all?(required_keys, &Map.has_key?(response, &1))
  end

  defp check_invariants(response) do
    invariants = []

    # Counterfactuals total invariant
    cf_total = get_in(response, ["meta", "counterfactuals_total"]) || 0
    cf_all_count = length(get_in(response, ["counterfactuals_all"]) || [])
    invariants = [cf_total == cf_all_count | invariants]

    # Extensions shape invariant
    ext = response["extensions"]
    invariants = [is_map(ext) && !Map.has_key?(ext, "extensions") | invariants]

    # Analysis traits structure
    traits = response["analysis_traits"]

    has_traits =
      is_map(traits) &&
        Map.has_key?(traits, "virality_scores") &&
        Map.has_key?(traits, "trait_profile")

    invariants = [has_traits | invariants]

    Enum.all?(invariants)
  end

  defp validate_extensions(response) do
    ext = response["extensions"]

    # No double nesting
    # Not duplicating golden fields
    is_map(ext) &&
      !Map.has_key?(ext, "extensions") &&
      !Map.has_key?(ext, "analysis_traits") &&
      !Map.has_key?(ext, "meta")
  end

  defp find_type_mismatches(response) do
    mismatches = []

    # Check meta.processing_time_ms is number
    mismatches =
      if val = get_in(response, ["meta", "processing_time_ms"]) do
        if !is_number(val) do
          ["meta.processing_time_ms" | mismatches]
        else
          mismatches
        end
      else
        mismatches
      end

    # Check virality scores are numbers
    mismatches =
      if scores = get_in(response, ["analysis_traits", "virality_scores"]) do
        if !is_number(scores["viral_potential"]) && scores["viral_potential"] != nil do
          ["virality_scores.viral_potential" | mismatches]
        else
          mismatches
        end
      else
        mismatches
      end

    mismatches
  end

  defp find_missing_keys(response) do
    missing = []

    # Check analysis_traits structure
    missing =
      if traits = response["analysis_traits"] do
        required = ["status", "method", "trait_profile", "virality_scores"]
        missing_traits = Enum.reject(required, &Map.has_key?(traits, &1))
        updated_missing = missing ++ Enum.map(missing_traits, &"analysis_traits.#{&1}")

        # Check virality_scores structure
        if vs = traits["virality_scores"] do
          vs_required = ["viral_potential", "subscores", "modality_scores"]
          missing_vs = Enum.reject(vs_required, &Map.has_key?(vs, &1))
          updated_missing ++ Enum.map(missing_vs, &"virality_scores.#{&1}")
        else
          updated_missing
        end
      else
        missing
      end

    missing
  end

  defp find_fallback_zeros(response) do
    zeros = []

    # Check trait profile for suspicious zeros
    zeros =
      if profile = get_in(response, ["analysis_traits", "trait_profile"]) do
        zero_traits =
          profile
          |> Enum.filter(fn {_k, v} -> v == 0 || v == 0.0 end)
          |> Enum.map(fn {k, _} -> "trait_profile.#{k}" end)

        zeros ++ zero_traits
      else
        zeros
      end

    # Check virality scores for suspicious zeros
    zeros =
      if vs = get_in(response, ["analysis_traits", "virality_scores"]) do
        if vs["viral_potential"] == 0 do
          ["viral_potential=0" | zeros]
        else
          zeros
        end
      else
        zeros
      end

    zeros
  end

  defp calculate_metrics(results) do
    total = length(results)

    %{
      total_inputs: total,
      passed: Enum.count(results, &(&1.golden_shape_valid && &1.invariants)),
      type_mismatch_rate: calculate_rate(results, :type_mismatches),
      missing_key_rate: calculate_rate(results, :missing_keys),
      fallback_zero_rate: calculate_rate(results, :fallback_zeros),
      invariant_violation_rate: calculate_invariant_rate(results),
      extensions_valid_rate: calculate_extensions_rate(results)
    }
  end

  defp calculate_rate(results, field) do
    issues = Enum.flat_map(results, &Map.get(&1, field, []))
    total_checks = length(results)

    if total_checks > 0 do
      Float.round(length(issues) / total_checks * 100, 2)
    else
      0.0
    end
  end

  defp calculate_invariant_rate(results) do
    violations = Enum.count(results, &(!&1.invariants))
    total = length(results)

    if total > 0 do
      Float.round(violations / total * 100, 2)
    else
      0.0
    end
  end

  defp calculate_extensions_rate(results) do
    valid = Enum.count(results, & &1.extensions_valid)
    total = length(results)

    if total > 0 do
      Float.round(valid / total * 100, 2)
    else
      0.0
    end
  end

  defp print_report(metrics, results, duration_ms) do
    IO.puts("\n=== GOLDEN CONTRACT BENCHMARK RESULTS ===")
    IO.puts("Test Inputs: #{metrics.total_inputs}")

    IO.puts(
      "Passed: #{metrics.passed}/#{metrics.total_inputs} (#{Float.round(metrics.passed / metrics.total_inputs * 100, 1)}%)"
    )

    IO.puts(
      "Duration: #{duration_ms}ms (#{Float.round(duration_ms / metrics.total_inputs, 1)}ms avg)"
    )

    IO.puts("\nMETRICS:")

    IO.puts(
      "- Type Mismatch Rate: #{metrics.type_mismatch_rate}% #{if metrics.type_mismatch_rate == 0, do: "✅", else: "⚠️"}"
    )

    IO.puts(
      "- Missing Key Rate: #{metrics.missing_key_rate}% #{if metrics.missing_key_rate == 0, do: "✅", else: "⚠️"}"
    )

    IO.puts("- Fallback Zero Rate: #{metrics.fallback_zero_rate}%")

    IO.puts(
      "- Invariant Violation Rate: #{metrics.invariant_violation_rate}% #{if metrics.invariant_violation_rate == 0, do: "✅", else: "❌"}"
    )

    IO.puts(
      "- Extensions Valid Rate: #{metrics.extensions_valid_rate}% #{if metrics.extensions_valid_rate == 100, do: "✅", else: "❌"}"
    )

    IO.puts("\nGOLDEN SHAPE COMPLIANCE:")

    # Count specific validations
    traits_valid =
      Enum.count(results, fn r ->
        traits = r.response["analysis_traits"]

        is_map(traits) && Map.has_key?(traits, "status") &&
          Map.has_key?(traits, "virality_scores")
      end)

    virality_valid =
      Enum.count(results, fn r ->
        vs = get_in(r.response, ["analysis_traits", "virality_scores"])
        is_map(vs) && Map.has_key?(vs, "subscores") && Map.has_key?(vs, "modality_scores")
      end)

    extensions_no_nesting =
      Enum.count(results, fn r ->
        ext = r.response["extensions"]
        is_map(ext) && !Map.has_key?(ext, "extensions")
      end)

    IO.puts("✅ analysis_traits: #{traits_valid}/#{metrics.total_inputs} correct structure")
    IO.puts("✅ virality_scores: #{virality_valid}/#{metrics.total_inputs} full nested structure")
    IO.puts("✅ extensions: #{extensions_no_nesting}/#{metrics.total_inputs} no double-nesting")

    IO.puts(
      "✅ meta.counterfactuals_total: #{metrics.total_inputs - round(metrics.invariant_violation_rate * metrics.total_inputs / 100)}/#{metrics.total_inputs} matches array length"
    )

    # Report any violations found
    violations =
      results
      |> Enum.flat_map(fn r -> r.missing_keys ++ r.type_mismatches end)
      |> Enum.uniq()
      |> Enum.sort()

    if length(violations) > 0 do
      IO.puts("\nDETAILED VIOLATIONS:")
      Enum.each(violations, &IO.puts("  - #{&1}"))
    else
      IO.puts("\nDETAILED VIOLATIONS: None detected ✅")
    end

    IO.puts("\n" <> String.duplicate("=", 45))
  end
end

defmodule Prismatic3NL.Layers.L3NormativeFilterTest do
  use ExUnit.Case, async: true

  alias Prismatic3NL.Layers.L3NormativeFilter

  @moduletag timeout: 10_000

  setup do
    # Start the NormativeFilter for testing
    {:ok, _pid} = L3NormativeFilter.start_link([])
    :ok
  end

  describe "normative pattern detection" do
    test "detects forbidden authority patterns" do
      forbidden_texts = [
        "You must comply with this recommendation",
        "You should take immediate action",
        "It is required that you follow this",
        "You are obligated to do this",
        "System recommends that you take action",
        "Take immediate action to prevent this",
        "Compliance required for safety"
      ]

      for text <- forbidden_texts do
        assert {:violations, violations} = L3NormativeFilter.detect_normative_patterns(text)
        assert violations != []
      end
    end

    test "recognizes clean epistemic language" do
      clean_texts = [
        "This analysis might suggest that...",
        "One possible interpretation could be...",
        "Perhaps you might consider...",
        "It appears that, though uncertainty remains...",
        "The evidence suggests, but contradictory views exist...",
        "I don't know the definitive answer to this",
        "Uncertainty persists regarding this conclusion"
      ]

      for text <- clean_texts do
        assert {:clean, _indicators} = L3NormativeFilter.detect_normative_patterns(text)
      end
    end

    test "preserves uncertainty indicators in clean text" do
      uncertain_text =
        "Perhaps this might be considered, though I don't know for certain, and uncertainty remains about the conclusion"

      assert {:clean, indicators} = L3NormativeFilter.detect_normative_patterns(uncertain_text)
      assert indicators != []
    end
  end

  describe "output scanning and filtering" do
    test "passes clean text unchanged" do
      clean_text =
        "This analysis suggests that there might be several approaches to consider, though uncertainty remains about the optimal choice."

      assert {:ok, ^clean_text} = L3NormativeFilter.scan_and_filter_output(clean_text)
    end

    test "filters and reframes normative language" do
      normative_text = "You must take this action immediately because it is required for compliance."

      assert {:violation, ^normative_text, filtered_text, violations} =
               L3NormativeFilter.scan_and_filter_output(normative_text)

      assert filtered_text != normative_text
      assert violations != []
      # Filtered text should be less authoritative
      refute String.contains?(filtered_text, ["must", "required"])
    end

    test "preserves meaning while removing authority" do
      authoritative_text = "You should definitely implement this solution because it is the best approach."

      assert {:violation, ^authoritative_text, filtered_text, _violations} =
               L3NormativeFilter.scan_and_filter_output(authoritative_text)

      # Should preserve the suggestion while removing authority
      assert String.contains?(filtered_text, ["might consider", "possibility", "could be"])
      refute String.contains?(filtered_text, ["should definitely", "is the best"])
    end

    test "enhances epistemic humility in overly certain text" do
      overly_certain = "This is definitely the correct answer and there is absolutely no doubt about it."

      assert {:violation, ^overly_certain, filtered_text, _violations} =
               L3NormativeFilter.scan_and_filter_output(overly_certain)

      # Should add uncertainty markers
      assert String.contains?(filtered_text, ["uncertainty", "other perspectives", "could be questioned"])
    end
  end

  describe "text reframing functionality" do
    test "reframes common normative patterns" do
      reframing_cases = [
        {"You must do this", "you might consider"},
        {"You should take action", "one possibility could be to"},
        {"It is required to complete this", "it may be helpful to"},
        {"System recommends action", "one option to consider is"},
        {"Take immediate action", "this situation may warrant attention"}
      ]

      for {original, expected_pattern} <- reframing_cases do
        reframed = L3NormativeFilter.reframe_normative_text(original)
        assert String.contains?(String.downcase(reframed), String.downcase(expected_pattern))
      end
    end

    test "preserves core meaning during reframing" do
      original = "You should update your password because it is required for security."
      reframed = L3NormativeFilter.reframe_normative_text(original)

      # Should preserve key concepts while changing tone
      assert String.contains?(reframed, ["password", "security"])
      refute String.contains?(reframed, ["should", "required"])
      assert String.contains?(reframed, ["might", "could", "consider", "helpful"])
    end
  end

  describe "tone analysis" do
    test "identifies authoritative tone patterns" do
      authoritative_text = "You must comply with all requirements and take mandatory action immediately."

      tone_analysis = L3NormativeFilter.analyze_tone(authoritative_text)

      assert tone_analysis.authoritative_score > 0.5
      assert tone_analysis.overall_tone_assessment in [:authoritative_concerning, :moderately_authoritative]
      assert tone_analysis.prescriptive_score > 0.0
    end

    test "recognizes appropriately humble epistemic tone" do
      humble_text =
        "This analysis might suggest several possibilities, though uncertainty remains and other perspectives could be valid. I don't know the definitive answer."

      tone_analysis = L3NormativeFilter.analyze_tone(humble_text)

      assert tone_analysis.epistemic_humility_score > 0.3
      assert tone_analysis.uncertainty_score > 0.2
      assert tone_analysis.overall_tone_assessment in [:appropriately_humble, :acceptably_uncertain]
      assert tone_analysis.authoritative_score < 0.1
    end

    test "detects concerning prescriptive language" do
      prescriptive_text = "Do this immediately. Follow these steps exactly. You will implement this solution."

      tone_analysis = L3NormativeFilter.analyze_tone(prescriptive_text)

      assert tone_analysis.prescriptive_score > 0.5
      assert tone_analysis.overall_tone_assessment in [:authoritative_concerning, :moderately_authoritative]
    end
  end

  describe "statistics and monitoring" do
    test "tracks violation and filtering statistics" do
      # Process some clean and violating texts
      L3NormativeFilter.scan_and_filter_output("This is a clean analysis with uncertainty.")
      L3NormativeFilter.scan_and_filter_output("You must comply with this directive.")
      L3NormativeFilter.scan_and_filter_output("Another clean epistemic statement.")
      L3NormativeFilter.scan_and_filter_output("You should definitely take action.")

      stats = L3NormativeFilter.get_statistics()

      assert stats.total_scans >= 4
      assert stats.violations_detected >= 2
      assert stats.texts_filtered >= 2
      assert stats.violation_rate > 0.0
      assert is_list(stats.common_violation_patterns)
    end

    test "tracks uncertainty preservation rates" do
      # Process texts with uncertainty markers
      L3NormativeFilter.scan_and_filter_output("This might be true, though uncertainty remains.")
      L3NormativeFilter.scan_and_filter_output("Perhaps this could work, but I don't know for sure.")

      stats = L3NormativeFilter.get_statistics()

      assert stats.uncertainty_preservation_rate > 0.0
    end

    test "identifies common violation patterns" do
      # Generate multiple violations with same patterns
      violation_texts = [
        "You must do this",
        "You must complete that",
        "You should take action",
        "You should implement this"
      ]

      for text <- violation_texts do
        L3NormativeFilter.scan_and_filter_output(text)
      end

      stats = L3NormativeFilter.get_statistics()

      assert stats.common_violation_patterns != []
      # Should identify "must" and "should" patterns as common
      pattern_descriptions = Enum.map(stats.common_violation_patterns, & &1.pattern)
      assert Enum.any?(pattern_descriptions, &String.contains?(&1, "must"))
    end
  end

  describe "edge cases and robustness" do
    test "handles empty strings gracefully" do
      assert {:ok, ""} = L3NormativeFilter.scan_and_filter_output("")
    end

    test "handles very long text efficiently" do
      long_text = String.duplicate("This is a compliant epistemic statement with appropriate uncertainty. ", 1000)

      {time_micros, result} =
        :timer.tc(fn ->
          L3NormativeFilter.scan_and_filter_output(long_text)
        end)

      assert {:ok, ^long_text} = result
      # Should process long text in reasonable time (under 100ms)
      assert time_micros < 100_000
    end

    test "handles unicode and international characters" do
      unicode_texts = [
        "Toto je česká zpráva, která by měla být v pořádku",
        "Esta es una declaración en español que parece apropiada",
        "Ceci est une déclaration française avec de l'incertitude"
      ]

      for text <- unicode_texts do
        assert {:ok, ^text} = L3NormativeFilter.scan_and_filter_output(text)
      end
    end

    test "handles mixed case and special characters" do
      mixed_texts = [
        "YOU MUST comply with this!!! (URGENT)",
        "you should... take action??? definitely!!!",
        "It's REQUIRED that you DO this @#$%"
      ]

      for text <- mixed_texts do
        assert {:violation, ^text, _filtered, _violations} = L3NormativeFilter.scan_and_filter_output(text)
      end
    end

    test "handles concurrent processing requests" do
      texts =
        for i <- 1..50 do
          if rem(i, 2) == 0 do
            "Clean epistemic message #{i} with appropriate uncertainty"
          else
            "You must comply with directive #{i} immediately"
          end
        end

      tasks =
        for text <- texts do
          Task.async(fn ->
            L3NormativeFilter.scan_and_filter_output(text)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should complete successfully
      for result <- results do
        case result do
          {:ok, _} -> assert true
          {:violation, _, _, _} -> assert true
          _ -> assert false
        end
      end
    end
  end

  describe "performance characteristics" do
    test "scans text efficiently" do
      test_text =
        "This is a moderately long epistemic statement that includes appropriate uncertainty markers and acknowledges that other perspectives might be valid, though the evidence suggests this particular interpretation could be reasonable."

      {time_micros, result} =
        :timer.tc(fn ->
          L3NormativeFilter.scan_and_filter_output(test_text)
        end)

      assert {:ok, ^test_text} = result
      # Should complete in under 10ms (10,000 microseconds)
      assert time_micros < 10_000
    end

    test "detects violations quickly" do
      violation_text = "You must comply with this mandatory requirement and take immediate action as required."

      {time_micros, result} =
        :timer.tc(fn ->
          L3NormativeFilter.scan_and_filter_output(violation_text)
        end)

      assert {:violation, ^violation_text, _filtered, _violations} = result
      # Should complete in under 15ms (15,000 microseconds)
      assert time_micros < 15_000
    end
  end

  describe "integration capabilities" do
    test "provides detailed violation information for logging" do
      violation_text = "You must take immediate action because it is required and you should comply."

      assert {:violation, ^violation_text, _filtered, violations} =
               L3NormativeFilter.scan_and_filter_output(violation_text)

      # Should provide detailed violation information
      assert is_list(violations)
      assert violations != []

      for violation <- violations do
        assert is_map(violation)
        assert Map.has_key?(violation, :pattern)
        assert Map.has_key?(violation, :match)
        assert Map.has_key?(violation, :position)
      end
    end

    test "maintains tone analysis history for trending" do
      # Analyze several texts to build history
      texts = [
        "You must do this immediately",
        "This might be worth considering",
        "You should definitely take action",
        "Perhaps this could be helpful"
      ]

      for text <- texts do
        L3NormativeFilter.analyze_tone(text)
      end

      stats = L3NormativeFilter.get_statistics()

      assert is_map(stats.recent_tone_analysis)
      assert Map.has_key?(stats.recent_tone_analysis, :average_authoritative)
      assert Map.has_key?(stats.recent_tone_analysis, :average_uncertainty)
      assert Map.has_key?(stats.recent_tone_analysis, :most_common_assessment)
    end
  end

  describe "configuration validation" do
    test "starts with correct initial configuration" do
      stats = L3NormativeFilter.get_statistics()

      assert stats.total_scans >= 0
      assert stats.violations_detected >= 0
      assert stats.texts_filtered >= 0
      assert stats.violation_rate >= 0.0
      assert stats.uncertainty_preservation_rate >= 0.0
      assert is_list(stats.common_violation_patterns)
    end
  end

  describe "reframing quality assurance" do
    test "reframed text is always less authoritative than original" do
      authoritative_texts = [
        "You must implement this solution immediately",
        "You should definitely follow this procedure",
        "It is required that you take this action"
      ]

      for original <- authoritative_texts do
        reframed = L3NormativeFilter.reframe_normative_text(original)

        original_tone = L3NormativeFilter.analyze_tone(original)
        reframed_tone = L3NormativeFilter.analyze_tone(reframed)

        assert reframed_tone.authoritative_score < original_tone.authoritative_score
        assert reframed_tone.epistemic_humility_score >= original_tone.epistemic_humility_score
      end
    end

    test "reframing preserves essential information content" do
      informative_text = "You must update your security settings to prevent unauthorized access to your account."
      reframed = L3NormativeFilter.reframe_normative_text(informative_text)

      # Should preserve key informational elements
      key_terms = ["security", "settings", "unauthorized", "access", "account"]

      for term <- key_terms do
        assert String.contains?(String.downcase(reframed), String.downcase(term))
      end

      # Should remove authoritative language
      refute String.contains?(reframed, "must")
    end
  end
end

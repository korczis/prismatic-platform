defmodule Sparkline.Analysis.InterpretationLayerTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.InterpretationLayer

  describe "interpret/1" do
    test "generates correct output for approval decision" do
      input = %{
        decision: :approve,
        confidence: 0.95,
        platform: :twitter,
        failure_reasons: []
      }

      result = InterpretationLayer.interpret(input)

      assert result.headline == "Content analysis: Ready to post (Very high confidence)"
      assert result.what_is_happening == "No specific issues identified in content"
      assert result.why_this_limits == "Content meets platform engagement patterns"
      assert result.summary == "Content analysis complete without identified issues"
    end

    test "generates correct output for rejection decision with single failure reason" do
      input = %{
        decision: :reject,
        confidence: 0.85,
        platform: :linkedin,
        failure_reasons: [
          %{code: :content_closed, confidence: 0.9}
        ]
      }

      result = InterpretationLayer.interpret(input)

      assert result.headline == "Content analysis: Editorial review available (High confidence)"

      assert result.what_is_happening ==
               "The post states facts without opening interpretation space"

      assert result.why_this_limits ==
               "Closed observations generate fewer responses than open questions"

      assert result.summary == "Post written as statement rather than invitation"
    end

    test "generates correct output for review decision with multiple failure reasons" do
      input = %{
        decision: :review,
        confidence: 0.65,
        platform: :facebook,
        failure_reasons: [
          %{code: :conflict_absent, confidence: 0.7},
          %{code: :weak_opening_hook, confidence: 0.85}
        ]
      }

      result = InterpretationLayer.interpret(input)

      assert result.headline ==
               "Content analysis: Content revision available (Moderate confidence)"

      # Should use the highest confidence failure reason (weak_opening_hook)
      assert result.what_is_happening == "First lines do not create curiosity or urgency"
      assert result.why_this_limits == "Weak openings reduce read-through rates"
      assert result.summary == "Opening does not establish engagement momentum"
    end

    test "handles all failure reason codes correctly" do
      failure_codes = [
        :content_closed,
        :conflict_absent,
        :author_interpretation_missing,
        :emotional_range_narrow,
        :engagement_trigger_absent,
        :observational_only,
        :weak_opening_hook,
        :low_social_signal_density,
        :time_sensitivity_underutilized,
        :audience_role_undefined
      ]

      Enum.each(failure_codes, fn code ->
        input = %{
          decision: :reject,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: [%{code: code, confidence: 0.9}]
        }

        result = InterpretationLayer.interpret(input)

        assert is_binary(result.headline)
        assert is_binary(result.what_is_happening)
        assert is_binary(result.why_this_limits)
        assert is_binary(result.summary)

        # Ensure no empty strings
        assert String.length(result.headline) > 0
        assert String.length(result.what_is_happening) > 0
        assert String.length(result.why_this_limits) > 0
        assert String.length(result.summary) > 0
      end)
    end

    test "formats confidence levels correctly" do
      confidence_tests = [
        {0.95, "Very high"},
        {0.9, "Very high"},
        {0.85, "High"},
        {0.75, "High"},
        {0.65, "Moderate"},
        {0.6, "Moderate"},
        {0.5, "Low"},
        {0.4, "Low"},
        {0.3, "Very low"},
        {0.1, "Very low"}
      ]

      Enum.each(confidence_tests, fn {confidence, expected_text} ->
        input = %{
          decision: :approve,
          confidence: confidence,
          platform: :twitter,
          failure_reasons: []
        }

        result = InterpretationLayer.interpret(input)
        assert String.contains?(result.headline, expected_text)
      end)
    end

    test "deterministic output - same input produces same output" do
      input = %{
        decision: :reject,
        confidence: 0.75,
        platform: :linkedin,
        failure_reasons: [
          %{code: :emotional_range_narrow, confidence: 0.8},
          %{code: :conflict_absent, confidence: 0.6}
        ]
      }

      result1 = InterpretationLayer.interpret(input)
      result2 = InterpretationLayer.interpret(input)
      result3 = InterpretationLayer.interpret(input)

      assert result1 == result2
      assert result2 == result3
    end

    test "selects primary reason based on highest confidence" do
      input = %{
        decision: :reject,
        confidence: 0.7,
        platform: :twitter,
        failure_reasons: [
          %{code: :content_closed, confidence: 0.5},
          %{code: :weak_opening_hook, confidence: 0.9},
          %{code: :conflict_absent, confidence: 0.7}
        ]
      }

      result = InterpretationLayer.interpret(input)

      # Should use weak_opening_hook (confidence 0.9)
      assert result.what_is_happening == "First lines do not create curiosity or urgency"
      assert result.why_this_limits == "Weak openings reduce read-through rates"
    end
  end

  describe "validate_text/1" do
    test "accepts text without forbidden words" do
      valid_texts = [
        "This content is ready for posting",
        "Analysis indicates high engagement potential",
        "The post follows platform patterns",
        "Engagement metrics are within expected range"
      ]

      Enum.each(valid_texts, fn text ->
        assert {:ok, ^text} = InterpretationLayer.validate_text(text)
      end)
    end

    test "rejects text with forbidden words" do
      invalid_texts = [
        {"You should revise this", ["should"]},
        {"Consider adding more detail", ["consider"]},
        {"This could be better", ["could", "better"]},
        {"Try to improve the opening", ["try", "improve"]},
        {"I recommend changing this", ["recommend"]},
        {"Perhaps you might want to", ["perhaps", "want"]},
        {"This needs optimization", ["need", "optimization"]}
      ]

      Enum.each(invalid_texts, fn {text, expected_words} ->
        assert {:error, found_words} = InterpretationLayer.validate_text(text)

        Enum.each(expected_words, fn word ->
          assert word in found_words
        end)
      end)
    end

    test "case-insensitive detection of forbidden words" do
      texts = [
        "You SHOULD change this",
        "You Should Change This",
        "you should change this"
      ]

      Enum.each(texts, fn text ->
        assert {:error, found_words} = InterpretationLayer.validate_text(text)
        assert "should" in found_words
      end)
    end
  end

  describe "input validation" do
    test "raises on invalid decision value" do
      input = %{
        decision: :maybe,
        confidence: 0.8,
        platform: :twitter,
        failure_reasons: []
      }

      assert_raise ArgumentError, ~r/Decision must be/, fn ->
        InterpretationLayer.interpret(input)
      end
    end

    test "raises on invalid confidence value" do
      invalid_confidences = [-0.1, 1.1, "0.8", nil]

      Enum.each(invalid_confidences, fn confidence ->
        input = %{
          decision: :approve,
          confidence: confidence,
          platform: :twitter,
          failure_reasons: []
        }

        assert_raise ArgumentError, ~r/Confidence must be/, fn ->
          InterpretationLayer.interpret(input)
        end
      end)
    end

    test "raises on invalid platform type" do
      input = %{
        decision: :approve,
        confidence: 0.8,
        # Should be atom
        platform: "twitter",
        failure_reasons: []
      }

      assert_raise ArgumentError, ~r/Platform must be an atom/, fn ->
        InterpretationLayer.interpret(input)
      end
    end

    test "raises on invalid failure reasons structure" do
      invalid_inputs = [
        # Not a list
        %{
          decision: :reject,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: "invalid"
        },
        # Missing code
        %{
          decision: :reject,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: [%{confidence: 0.8}]
        },
        # Invalid code
        %{
          decision: :reject,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: [%{code: :unknown_code, confidence: 0.8}]
        },
        # Non-float confidence
        %{
          decision: :reject,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: [%{code: :content_closed, confidence: "0.8"}]
        }
      ]

      Enum.each(invalid_inputs, fn input ->
        assert_raise ArgumentError, fn ->
          InterpretationLayer.interpret(input)
        end
      end)
    end

    test "raises on missing required fields" do
      assert_raise ArgumentError, fn ->
        InterpretationLayer.interpret(%{})
      end
    end
  end

  describe "output validation" do
    test "ensures no forbidden words in output" do
      # This should work correctly as our templates don't contain forbidden words
      input = %{
        decision: :reject,
        confidence: 0.8,
        platform: :twitter,
        failure_reasons: [
          %{code: :content_closed, confidence: 0.9}
        ]
      }

      result = InterpretationLayer.interpret(input)

      # Verify each field passes validation
      assert {:ok, _} = InterpretationLayer.validate_text(result.headline)
      assert {:ok, _} = InterpretationLayer.validate_text(result.what_is_happening)
      assert {:ok, _} = InterpretationLayer.validate_text(result.why_this_limits)
      assert {:ok, _} = InterpretationLayer.validate_text(result.summary)
    end
  end

  describe "all failure codes have complete templates" do
    test "each failure code has all required template fields" do
      expected_codes = [
        :content_closed,
        :conflict_absent,
        :author_interpretation_missing,
        :emotional_range_narrow,
        :engagement_trigger_absent,
        :observational_only,
        :weak_opening_hook,
        :low_social_signal_density,
        :time_sensitivity_underutilized,
        :audience_role_undefined
      ]

      Enum.each(expected_codes, fn code ->
        input = %{
          decision: :reject,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: [%{code: code, confidence: 0.9}]
        }

        result = InterpretationLayer.interpret(input)

        # Ensure all fields are populated with meaningful content
        assert String.length(result.headline) > 10
        assert String.length(result.what_is_happening) > 10
        assert String.length(result.why_this_limits) > 10
        assert String.length(result.summary) > 10

        # Ensure no placeholder text
        refute String.contains?(result.what_is_happening, "identified concerns")
        refute String.contains?(result.why_this_limits, "typically receives")
        refute String.contains?(result.summary, "Review indicates")
      end)
    end
  end

  describe "P0 FIX: Engine v1.6.2 validation error handling" do
    test "returns structured error tuple instead of raising on validation failure" do
      # Mock an input that would generate forbidden word "enhancement" in old code
      # With P0.1 fix, this should work fine now
      input = %{
        decision: :review,
        confidence: 0.7,
        platform: :twitter,
        failure_reasons: []
      }

      # This should now succeed with "Content revision available" instead of "enhancement"
      result = InterpretationLayer.interpret(input)

      # Verify the fix: no "enhancement" word
      assert result.headline ==
               "Content analysis: Content revision available (Moderate confidence)"

      refute String.contains?(result.summary, "enhancement")
      # For review with no failure reasons, we get the default summary
      assert result.summary == "Content analysis complete without identified issues"
    end

    test "validate_text properly detects forbidden word 'enhance'" do
      # Ensure "enhance" and its variations are forbidden
      forbidden_texts = [
        "Content enhancement available",
        "We can enhance this",
        "ENHANCE the content",
        "enhanced version"
      ]

      Enum.each(forbidden_texts, fn text ->
        assert {:error, found_words} = InterpretationLayer.validate_text(text)
        assert Enum.any?(found_words, &String.contains?(&1, "enhanc"))
      end)
    end

    test "no forbidden words in any decision format" do
      decisions = [:approve, :reject, :review]

      Enum.each(decisions, fn decision ->
        input = %{
          decision: decision,
          confidence: 0.8,
          platform: :twitter,
          failure_reasons: []
        }

        result = InterpretationLayer.interpret(input)

        # Verify each output field contains no forbidden words
        Enum.each(
          [result.headline, result.what_is_happening, result.why_this_limits, result.summary],
          fn text ->
            assert {:ok, _} = InterpretationLayer.validate_text(text)
          end
        )
      end)
    end
  end

  describe "edge cases" do
    test "handles empty failure reasons list" do
      input = %{
        decision: :approve,
        confidence: 0.9,
        platform: :twitter,
        failure_reasons: []
      }

      result = InterpretationLayer.interpret(input)

      assert result.what_is_happening == "No specific issues identified in content"
      assert result.why_this_limits == "Content meets platform engagement patterns"
      assert result.summary == "Content analysis complete without identified issues"
    end

    test "handles single failure reason" do
      input = %{
        decision: :reject,
        confidence: 0.7,
        platform: :linkedin,
        failure_reasons: [
          %{code: :audience_role_undefined, confidence: 0.85}
        ]
      }

      result = InterpretationLayer.interpret(input)

      assert result.what_is_happening ==
               "Content does not position reader in specific role or context"

      assert result.why_this_limits == "Undefined roles reduce personal investment in content"
      assert result.summary == "Audience positioning absent"
    end

    test "handles boundary confidence values" do
      boundary_tests = [
        {0.0, "Very low"},
        {0.4, "Low"},
        {0.6, "Moderate"},
        {0.75, "High"},
        {0.9, "Very high"},
        {1.0, "Very high"}
      ]

      Enum.each(boundary_tests, fn {confidence, expected} ->
        input = %{
          decision: :approve,
          confidence: confidence,
          platform: :twitter,
          failure_reasons: []
        }

        result = InterpretationLayer.interpret(input)
        assert String.contains?(result.headline, expected)
      end)
    end
  end
end

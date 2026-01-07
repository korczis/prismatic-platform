defmodule Sparkline.Analysis.SemanticClarityIntegrationTest do
  use Sparkline.DataCase
  alias Sparkline.Analysis.Analyzer
  alias SparklineWeb.Presenters.AnalysisResultPresenter

  describe "End-to-End Semantic Clarity Validation" do
    test "Full pipeline: vision confidence flows through to UI correctly" do
      # Create a realistic analysis result (as would come from the backend)
      result = %{
        "vision_analysis" => %{
          "confidence" => %{
            # This should become epistemic_confidence
            "final" => 0.75,
            "ocr" => 0.8,
            "vision" => 0.7
          },
          "perception" => %{
            "extracted_text" => "Some text from image",
            "scene_description" => "A tech conference presentation"
          }
        },
        "analysis" => %{
          # Performance score
          "score" => 82,
          "confidence" => %{
            # Analysis confidence (should be overridden by vision)
            "total" => 0.6,
            "content" => 0.5,
            "model" => 0.7
          },
          "decision" => "high_quality"
        }
      }

      # Test presenter normalization
      presented = AnalysisResultPresenter.normalize_analysis_result(result)

      # Verify presenter extracts vision confidence as epistemic confidence
      assert presented[:epistemic_confidence] == 0.75,
             "Should use vision confidence when available"

      # Verify performance score is separate
      assert presented[:score] == 82, "Performance score should be preserved"
      assert presented[:performance_score] == 82, "Performance score should be in new field too"

      # Verify epistemic status is calculated correctly
      assert presented[:epistemic_status] == "high_confidence",
             "Status should reflect high confidence"

      # Verify semantic clarity: epistemic != performance
      assert presented[:epistemic_confidence] != presented[:score],
             "Epistemic and performance should differ"
    end

    test "Decision mapping reserves 'Do not post' for safety violations only" do
      test_cases = [
        {"low_quality", "Skip - focus on higher impact"},
        {"safety_violation", "Do not post"},
        {"needs_improvement", "Improve before posting"},
        {"high_quality", "Post immediately"}
      ]

      for {input, _expected} <- test_cases do
        mapped = AnalysisResultPresenter.map_decision(input)

        if input == "safety_violation" do
          assert mapped == "Do not post", "'safety_violation' should map to 'Do not post'"
        else
          assert mapped != "Do not post",
                 "Only safety violations should map to 'Do not post', not #{input}"
        end
      end
    end

    test "Epistemic status calculated from epistemic confidence, not performance" do
      # Test with high performance but low epistemic confidence
      result = %{
        "analysis" => %{
          # High performance score
          "score" => 95,
          "confidence" => %{
            # Low epistemic confidence
            "total" => 0.3
          }
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result)

      # Status should reflect low epistemic confidence, not high performance
      epistemic_status = AnalysisResultPresenter.calculate_epistemic_status(0.3)
      assert epistemic_status == "low_confidence"

      # Verify it's NOT based on the high score
      wrong_status = AnalysisResultPresenter.calculate_epistemic_status(95 / 100)
      assert wrong_status != epistemic_status
    end

    test "Vision confidence prioritized when available" do
      # Case 1: With vision confidence
      with_vision = %{
        "vision_analysis" => %{
          "confidence" => %{"final" => 0.8}
        },
        "analysis" => %{
          "confidence" => %{"total" => 0.5}
        }
      }

      normalized_with = AnalysisResultPresenter.normalize_analysis_result(with_vision)

      assert normalized_with[:epistemic_confidence] == 0.8,
             "Should use vision confidence when available"

      # Case 2: Without vision confidence
      without_vision = %{
        "analysis" => %{
          "confidence" => %{"total" => 0.5}
        }
      }

      normalized_without = AnalysisResultPresenter.normalize_analysis_result(without_vision)

      assert normalized_without[:epistemic_confidence] == 0.5,
             "Should fall back to analysis confidence"
    end

    test "UI labels show semantic clarity" do
      # This test validates that the UI would show the correct labels
      # by checking the presenter output structure

      result = %{
        "vision_analysis" => %{
          "confidence" => %{"final" => 0.7}
        },
        "analysis" => %{
          "score" => 85,
          "confidence" => %{"total" => 0.7}
        }
      }

      presented = AnalysisResultPresenter.normalize_analysis_result(result)

      # Verify all semantic clarity fields are present for UI
      assert Map.has_key?(presented, :epistemic_confidence),
             "Should have epistemic_confidence for UI"

      assert Map.has_key?(presented, :score), "Should have score for UI"
      assert Map.has_key?(presented, :epistemic_status), "Should have epistemic_status for UI"

      # These should be different values with clear semantic meaning
      assert presented[:epistemic_confidence] <= 1.0, "Epistemic confidence should be 0-1"
      assert is_number(presented[:score]), "Score should be a number"

      assert presented[:epistemic_status] in [
               "high_confidence",
               "moderate_confidence",
               "low_confidence",
               "insufficient_signal"
             ],
             "Epistemic status should use clear labels"
    end
  end
end

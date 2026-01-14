#!/usr/bin/env elixir

# Test script to validate semantic clarity implementation end-to-end

defmodule SemanticClarityValidator do
  alias Sparkline.Analysis.Analyzer
  alias SparklineWeb.Presenters.AnalysisResultPresenter

  def validate_all do
    IO.puts("\n🔍 SEMANTIC CLARITY VALIDATION REPORT")
    IO.puts("=" <> String.duplicate("=", 60))

    # Test 1: Vision confidence extraction
    test_vision_confidence_extraction()

    # Test 2: Epistemic vs Performance separation
    test_epistemic_performance_separation()

    # Test 3: Decision mapping
    test_decision_mapping()

    # Test 4: Epistemic status calculation
    test_epistemic_status_calculation()

    IO.puts("\n✅ All semantic clarity validations complete!")
  end

  defp test_vision_confidence_extraction do
    IO.puts("\n📊 Test 1: Vision Confidence Extraction")
    IO.puts("-" <> String.duplicate("-", 40))

    # Create test data with vision confidence
    vision_result = %{
      "vision_analysis" => %{
        "confidence" => %{
          "final" => 0.75
        }
      },
      "analysis" => %{
        "confidence" => %{
          "content" => 0.4,
          "model" => 0.6
        }
      }
    }

    normalized = AnalysisResultPresenter.normalize_analysis_result(vision_result)

    IO.puts("Input: vision_analysis.confidence.final = 0.75")
    IO.puts("Result: epistemic_confidence = #{inspect(normalized[:epistemic_confidence])}")

    IO.puts(
      "✅ Vision confidence properly extracted: #{normalized[:epistemic_confidence] == 0.75}"
    )
  end

  defp test_epistemic_performance_separation do
    IO.puts("\n📊 Test 2: Epistemic vs Performance Separation")
    IO.puts("-" <> String.duplicate("-", 40))

    # Test data with both scores
    result = %{
      "vision_analysis" => %{
        "confidence" => %{"final" => 0.7}
      },
      "analysis" => %{
        "score" => 85,
        "confidence" => %{
          "content" => 0.4,
          "model" => 0.6
        }
      }
    }

    normalized = AnalysisResultPresenter.normalize_analysis_result(result)

    IO.puts("Input:")
    IO.puts("  - vision confidence: 0.7")
    IO.puts("  - performance score: 85")
    IO.puts("Output:")
    IO.puts("  - epistemic_confidence: #{inspect(normalized[:epistemic_confidence])}")
    IO.puts("  - score: #{inspect(normalized[:score])}")
    IO.puts("✅ Properly separated: #{normalized[:epistemic_confidence] != normalized[:score]}")
  end

  defp test_decision_mapping do
    IO.puts("\n📊 Test 3: Decision Mapping (Do not post reserved for safety)")
    IO.puts("-" <> String.duplicate("-", 40))

    # Test various decisions
    decisions = [
      {"low_quality", "Skip - focus on higher impact"},
      {"safety_violation", "Do not post"},
      {"needs_improvement", "Improve before posting"}
    ]

    for {input, expected} <- decisions do
      result = %{
        "analysis" => %{
          "decision" => input
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result)
      mapped = AnalysisResultPresenter.map_decision(input)

      IO.puts("  #{input} → #{mapped}")

      correct =
        (input == "safety_violation" && mapped == "Do not post") ||
          (input != "safety_violation" && mapped != "Do not post")

      IO.puts("    ✅ Correct: #{correct}")
    end
  end

  defp test_epistemic_status_calculation do
    IO.puts("\n📊 Test 4: Epistemic Status from Epistemic Confidence")
    IO.puts("-" <> String.duplicate("-", 40))

    # Test different confidence levels
    test_cases = [
      {0.8, "high_confidence"},
      {0.65, "moderate_confidence"},
      {0.4, "low_confidence"},
      {0.2, "insufficient_signal"}
    ]

    for {confidence, expected} <- test_cases do
      result = %{
        "vision_analysis" => %{
          "confidence" => %{"final" => confidence}
        }
      }

      normalized = AnalysisResultPresenter.normalize_analysis_result(result)
      status = AnalysisResultPresenter.calculate_epistemic_status(confidence)

      IO.puts("  Confidence: #{confidence} → Status: #{status}")
      IO.puts("    Expected: #{expected}, Got: #{status}")
      IO.puts("    ✅ Correct: #{status == expected}")
    end
  end
end

# Run validation
SemanticClarityValidator.validate_all()

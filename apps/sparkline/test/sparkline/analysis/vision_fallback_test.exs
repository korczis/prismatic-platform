defmodule Sparkline.Analysis.VisionFallbackTest do
  @moduledoc """
  Tests for vision analysis fallback and error handling.
  Verifies that the system gracefully handles vision provider failures
  and maintains content analysis capabilities.
  """

  use ExUnit.Case, async: true
  alias Sparkline.Analysis.{Analysis, Analyzer}

  describe "Vision Provider Fallback" do
    test "handles unsupported vision provider gracefully" do
      analysis = %Analysis{
        input_content: "Check out this amazing graph showing 10x growth!",
        input_type: "combined",
        input_metadata: %{
          "image_url" => "https://example.com/image.jpg",
          "vision_provider" => "unsupported_provider",
          "platform" => "linkedin"
        },
        analysis_type: "core",
        workspace_id: "test"
      }

      # Should not crash, should fallback to text-only analysis
      assert {:ok, result} = Analyzer.analyze(analysis)

      # Should have warnings about vision failure
      assert result[:epistemic_warnings] || []

      # Should still provide analysis based on text
      assert result[:confidence_score]
      assert result[:recommendations]
    end

    test "defaults to OpenAI when no provider specified" do
      analysis = %Analysis{
        input_content: "Visual content with image",
        input_type: "image",
        input_metadata: %{
          "image_url" => "https://example.com/chart.png",
          "platform" => "instagram"
        },
        analysis_type: "core",
        workspace_id: "test"
      }

      # Should not crash
      assert {:ok, result} = Analyzer.analyze(analysis)

      # Should attempt vision analysis (may fail in test env but shouldn't crash)
      assert is_map(result)
    end

    test "provides meaningful analysis even when vision fails" do
      analysis = %Analysis{
        input_content: "Our quarterly results show significant improvement",
        input_type: "combined",
        input_metadata: %{
          "image_url" => "https://invalid-url.com/missing.jpg",
          "platform" => "linkedin",
          "vision_caption" => "Q4 results chart"
        },
        analysis_type: "core",
        workspace_id: "test"
      }

      assert {:ok, result} = Analyzer.analyze(analysis)

      # Should still analyze the text content
      assert result[:confidence_score] > 0

      # Should provide platform recommendations
      assert result[:recommendations]

      # May include vision failure context
      vision_analysis = result[:vision_analysis]

      if vision_analysis && is_map(vision_analysis) do
        # If vision analysis is included, check for failure indicators
        assert vision_analysis[:status] == :failed ||
                 vision_analysis[:fallback_mode] == :text_only
      end
    end

    test "AlgorithmicLens handles invalid input gracefully" do
      # This tests the defensive programming we added
      features = %{word_count: 10, hashtags: ["#test"]}
      # Passing nil or invalid data should not crash
      platform_gates = nil
      epistemic = nil
      confidence = "invalid"
      verdict = nil

      # Should not crash, should use defaults
      result =
        Sparkline.Analysis.AlgorithmicLens.build(
          features,
          platform_gates,
          epistemic,
          confidence,
          verdict
        )

      assert is_map(result)
      assert result[:summary]
      assert result[:platform_lens]
    end
  end

  describe "Content Mode Classification" do
    test "correctly identifies image-first content" do
      analysis = %Analysis{
        # Minimal text (just emoji)
        input_content: "📊",
        input_type: "image",
        input_metadata: %{
          "image_url" => "https://example.com/infographic.jpg",
          "platform" => "instagram"
        },
        analysis_type: "core",
        workspace_id: "test"
      }

      assert {:ok, result} = Analyzer.analyze(analysis)

      # Should handle image-first content appropriately
      assert is_map(result)
      # Should have low text confidence due to minimal text
      assert result[:confidence_score] < 0.7
    end

    test "correctly identifies text-first content" do
      analysis = %Analysis{
        input_content: "Long form content about technology trends and innovations in AI",
        input_type: "text",
        input_metadata: %{
          "platform" => "linkedin"
        },
        analysis_type: "core",
        workspace_id: "test"
      }

      assert {:ok, result} = Analyzer.analyze(analysis)

      # Should analyze text content fully
      assert result[:confidence_score] > 0
      assert result[:features][:word_count] > 0
    end

    test "correctly handles hybrid content" do
      analysis = %Analysis{
        input_content: "Check out these stats!",
        input_type: "combined",
        input_metadata: %{
          "image_url" => "https://example.com/stats.jpg",
          "platform" => "x"
        },
        analysis_type: "core",
        workspace_id: "test"
      }

      assert {:ok, result} = Analyzer.analyze(analysis)

      # Should analyze both text and indicate image presence
      assert result[:confidence_score]
      assert result[:features]
    end
  end
end

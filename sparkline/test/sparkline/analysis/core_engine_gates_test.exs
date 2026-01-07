defmodule Sparkline.Analysis.CoreEngineGatesTest do
  @moduledoc """
  Test coverage for Platform Decision Gates integration in CoreEngine.

  Test Coverage:
  - platform_gates structure from evaluate_platform_gates/2
  - Integration with PlatformGates.evaluate_gates/2
  - Data flow from CoreEngine to API response
  - Error handling and edge cases
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Sparkline.Analysis.CoreEngine
  alias Sparkline.Core.PlatformGates

  describe "evaluate_platform_gates/2" do
    test "returns platform gates in analysis result" do
      analysis_request = %{
        content: "Breaking news: Major scientific breakthrough announced today!",
        platform: "x"
      }

      result = CoreEngine.analyze(analysis_request)

      # Verify platform_gates is included in result
      assert platform_gates = result[:platform_gates]
      assert platforms = platform_gates[:platforms]
      assert summary = platform_gates[:summary]

      # Verify structure matches PlatformGates.evaluate_gates output
      assert is_map(platforms)
      assert is_map(summary)

      # Check for expected fields in summary
      assert Map.has_key?(summary, :best_platform)
      assert Map.has_key?(summary, :average_gate_probability)
      assert Map.has_key?(summary, :recommended_platforms)
    end

    test "includes gate evaluation for each platform" do
      analysis_request = %{
        content: "AI breakthrough: New model achieves human-level reasoning",
        platform: "linkedin"
      }

      result = CoreEngine.analyze(analysis_request)
      platforms = result[:platform_gates][:platforms]

      # Should have evaluation for major platforms
      [:x, :linkedin, :instagram, :tiktok]
      |> Enum.each(fn platform ->
        assert gate = platforms[platform]
        assert Map.has_key?(gate, :gate_type)
        assert Map.has_key?(gate, :gate_pass_probability)
        assert is_float(gate[:gate_pass_probability])
        assert gate[:gate_pass_probability] >= 0.0
        assert gate[:gate_pass_probability] <= 1.0
      end)
    end

    test "gate probabilities vary based on content characteristics" do
      # Short, casual content
      casual_request = %{
        content: "Just had coffee",
        platform: "x"
      }

      casual_result = CoreEngine.analyze(casual_request)
      casual_x_prob = casual_result[:platform_gates][:platforms][:x][:gate_pass_probability]

      # Long, professional content
      professional_request = %{
        content: String.duplicate("Professional analysis of market trends. ", 20),
        platform: "linkedin"
      }

      professional_result = CoreEngine.analyze(professional_request)

      professional_linkedin_prob =
        professional_result[:platform_gates][:platforms][:linkedin][:gate_pass_probability]

      # Professional content should have higher LinkedIn probability
      assert professional_linkedin_prob > casual_x_prob
    end

    test "includes platform-specific features" do
      analysis_request = %{
        content: "Revolutionary breakthrough: Scientists discover cure for aging! 🚀",
        platform: "x"
      }

      result = CoreEngine.analyze(analysis_request)
      platforms = result[:platform_gates][:platforms]

      # X/Twitter specific features
      x_gate = platforms[:x]
      assert Map.has_key?(x_gate, :viral_amplification_likely)
      assert is_boolean(x_gate[:viral_amplification_likely])

      # LinkedIn specific features
      linkedin_gate = platforms[:linkedin]
      assert Map.has_key?(linkedin_gate, :professional_resonance)

      # Instagram specific features
      instagram_gate = platforms[:instagram]
      assert Map.has_key?(instagram_gate, :explore_page_potential)

      # TikTok specific features
      tiktok_gate = platforms[:tiktok]
      assert Map.has_key?(tiktok_gate, :delayed_viral_potential)
    end

    test "summary reflects best platform choice" do
      analysis_request = %{
        content: "🔥 BREAKING: Incredible discovery changes everything we know!",
        platform: "x"
      }

      result = CoreEngine.analyze(analysis_request)
      summary = result[:platform_gates][:summary]

      # Summary should identify best platform
      assert best_platform = summary[:best_platform]
      assert best_platform in [:x, :linkedin, :instagram, :tiktok, :youtube]

      # Best platform probability should match
      platforms = result[:platform_gates][:platforms]
      best_gate = platforms[best_platform]
      assert summary[:best_platform_probability] == best_gate[:gate_pass_probability]

      # Recommended platforms should include best platform
      assert best_platform in summary[:recommended_platforms]
    end

    test "calculates average gate probability correctly" do
      analysis_request = %{
        content: "Testing average probability calculation",
        platform: "instagram"
      }

      result = CoreEngine.analyze(analysis_request)
      platforms = result[:platform_gates][:platforms]
      summary = result[:platform_gates][:summary]

      # Calculate expected average
      probabilities =
        platforms
        |> Map.values()
        |> Enum.map(& &1[:gate_pass_probability])
        |> Enum.filter(&is_float/1)

      expected_average = Enum.sum(probabilities) / length(probabilities)

      # Should be close to calculated average (floating point tolerance)
      assert_in_delta summary[:average_gate_probability], expected_average, 0.01
    end

    test "detects viral potential based on thresholds" do
      # High viral potential content
      viral_request = %{
        content: "🚨 URGENT: Everyone needs to see this NOW! RT to save lives! 🔥",
        platform: "x"
      }

      viral_result = CoreEngine.analyze(viral_request)
      viral_summary = viral_result[:platform_gates][:summary]

      # Low viral potential content
      mundane_request = %{
        content: "Quarterly report summary for Q4 2024 fiscal year",
        platform: "linkedin"
      }

      mundane_result = CoreEngine.analyze(mundane_request)
      mundane_summary = mundane_result[:platform_gates][:summary]

      # Viral content should be detected
      assert viral_summary[:viral_potential_detected] == true
      assert mundane_summary[:viral_potential_detected] == false
    end

    test "includes metadata about gate evaluation" do
      analysis_request = %{
        content: "Test content for metadata",
        platform: "x"
      }

      result = CoreEngine.analyze(analysis_request)

      assert metadata = result[:platform_gates][:metadata]
      assert Map.has_key?(metadata, :gate_models_version)
      assert Map.has_key?(metadata, :processing_time_us)
      assert is_integer(metadata[:processing_time_us])
    end

    test "handles edge case with very short content" do
      analysis_request = %{
        content: "Hi",
        platform: "x"
      }

      result = CoreEngine.analyze(analysis_request)

      assert platform_gates = result[:platform_gates]
      assert platforms = platform_gates[:platforms]

      # Should still evaluate but with lower probabilities
      Enum.each(Map.values(platforms), fn gate ->
        assert gate[:gate_pass_probability] < 0.5
      end)
    end

    test "handles edge case with extremely long content" do
      analysis_request = %{
        content: String.duplicate("Very long content. ", 1000),
        platform: "linkedin"
      }

      result = CoreEngine.analyze(analysis_request)

      assert platform_gates = result[:platform_gates]

      # LinkedIn should favor long-form content
      linkedin_gate = platform_gates[:platforms][:linkedin]
      assert linkedin_gate[:gate_pass_probability] > 0.6
    end

    test "platform gates integrate with confidence scoring" do
      analysis_request = %{
        content: "AI will revolutionize healthcare by 2030",
        platform: "linkedin"
      }

      result = CoreEngine.analyze(analysis_request)

      # Platform gates should correlate with confidence
      confidence = result[:confidence]
      avg_gate_prob = result[:platform_gates][:summary][:average_gate_probability]

      # Higher confidence should correlate with higher gate probabilities
      if confidence > 0.7 do
        assert avg_gate_prob > 0.5
      end
    end

    test "recommended platforms list is sorted by probability" do
      analysis_request = %{
        content: "Exciting news about technology innovation!",
        platform: "x"
      }

      result = CoreEngine.analyze(analysis_request)

      platforms = result[:platform_gates][:platforms]
      recommended = result[:platform_gates][:summary][:recommended_platforms]

      # Get probabilities for recommended platforms
      recommended_probs =
        recommended
        |> Enum.map(fn p -> platforms[p][:gate_pass_probability] end)

      # Should be sorted in descending order
      assert recommended_probs == Enum.sort(recommended_probs, :desc)
    end

    test "handles nil platform gracefully" do
      analysis_request = %{
        content: "Test without specific platform",
        platform: nil
      }

      result = CoreEngine.analyze(analysis_request)

      # Should still evaluate gates for all platforms
      assert platform_gates = result[:platform_gates]
      assert map_size(platform_gates[:platforms]) >= 4
    end

    test "preserves backward compatibility with legacy fields" do
      analysis_request = %{
        content: "Testing backward compatibility",
        platform: "instagram"
      }

      result = CoreEngine.analyze(analysis_request)
      platform_gates = result[:platform_gates]

      # Should have new structured data
      assert platform_gates[:platforms]
      assert platform_gates[:summary]

      # Should also have legacy fields for compatibility
      assert platform_gates[:primary_platform]
      assert platform_gates[:platform_scores]

      # Legacy platform_scores should match new format
      platform_gates[:platforms]
      |> Enum.each(fn {platform, gate} ->
        platform_str = to_string(platform)
        assert platform_gates[:platform_scores][platform_str] == gate[:gate_pass_probability]
      end)
    end
  end

  describe "error handling in platform gates evaluation" do
    test "handles evaluation errors gracefully" do
      # Simulate error condition with invalid input
      analysis_request = %{
        # Invalid content
        content: nil,
        platform: "x"
      }

      # Should not crash but return default structure
      result =
        capture_log(fn ->
          CoreEngine.analyze(analysis_request)
        end)

      # Even with error, should have basic structure
      refute is_nil(result)
    end
  end
end

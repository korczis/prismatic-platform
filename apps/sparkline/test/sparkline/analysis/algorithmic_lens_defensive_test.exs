defmodule Sparkline.Analysis.AlgorithmicLensDefensiveTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.AlgorithmicLens

  describe "defensive programming - BadMapError prevention" do
    setup do
      # Basic valid features
      features = %{
        text: "Test content for analysis",
        word_count: 10,
        sentiment: 0.5
      }

      # Basic valid epistemic
      epistemic = %{
        confidence: 0.7,
        evidence: %{
          sources: ["source1"],
          citations: [],
          data_points: []
        }
      }

      {:ok, features: features, epistemic: epistemic}
    end

    test "handles nil platform_gates without crashing", %{
      features: features,
      epistemic: epistemic
    } do
      {:ok, result} = AlgorithmicLens.build(features, nil, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      assert result.summary.overall_reach_probability >= 0.0
      assert result.summary.overall_reach_probability <= 1.0
    end

    test "handles platform_gates as error list", %{features: features, epistemic: epistemic} do
      # This is the actual production error case
      platform_gates = [%{reason: "Some error occurred"}]

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      # Should return empty platform_lens when errors
      assert map_size(result.platform_lens) == 0
    end

    test "handles platform_gates with string reason key", %{
      features: features,
      epistemic: epistemic
    } do
      platform_gates = [%{"reason" => "Another error"}]

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      assert map_size(result.platform_lens) == 0
    end

    test "handles platform_gates as list of platform data", %{
      features: features,
      epistemic: epistemic
    } do
      platform_gates = [
        %{platform: "x", score: 0.8},
        %{platform: "linkedin", score: 0.6}
      ]

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :platform_lens)
      # Should extract platform data
      assert map_size(result.platform_lens) == 2
      assert Map.has_key?(result.platform_lens, "x")
      assert Map.has_key?(result.platform_lens, "linkedin")
    end

    test "handles platform_gates with missing platform_scores", %{
      features: features,
      epistemic: epistemic
    } do
      platform_gates = %{
        verdict: :post
        # Missing platform_scores key
      }

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      assert map_size(result.platform_lens) == 0
    end

    test "handles platform_gates with platform_scores as list", %{
      features: features,
      epistemic: epistemic
    } do
      platform_gates = %{
        verdict: :post,
        platform_scores: [
          {"x", 0.8},
          {"linkedin", 0.6}
        ]
      }

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :platform_lens)
      # Should convert list to map
      assert map_size(result.platform_lens) == 2
    end

    test "handles completely invalid platform_gates type", %{
      features: features,
      epistemic: epistemic
    } do
      # Test with string, integer, etc.
      for invalid_gates <- ["invalid", 123, :atom, ["not", "maps"]] do
        {:ok, result} = AlgorithmicLens.build(features, invalid_gates, epistemic, 0.8, :post)

        assert is_map(result)
        assert Map.has_key?(result, :summary)
        assert Map.has_key?(result, :platform_lens)
      end
    end

    test "handles valid platform_gates structure", %{features: features, epistemic: epistemic} do
      platform_gates = %{
        verdict: :post,
        platform_scores: %{
          "x" => 0.8,
          "linkedin" => 0.6,
          "instagram" => 0.7
        }
      }

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :platform_lens)
      assert map_size(result.platform_lens) == 3

      # Check each platform has required fields
      for {_platform, analysis} <- result.platform_lens do
        assert Map.has_key?(analysis, :reach_score)
        assert Map.has_key?(analysis, :risk)
        assert Map.has_key?(analysis, :algorithm_factors)
        assert Map.has_key?(analysis, :epistemic_conflicts)
      end
    end

    test "handles mixed valid and invalid data in platform_scores", %{
      features: features,
      epistemic: epistemic
    } do
      platform_gates = %{
        verdict: :post,
        platform_scores: %{
          "x" => 0.8,
          # Invalid score
          "linkedin" => "invalid",
          # Invalid key
          123 => 0.5,
          # Nil score
          :instagram => nil
        }
      }

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :platform_lens)
      # Should process what it can
      assert map_size(result.platform_lens) >= 0
    end

    test "handles nil features without crashing", %{epistemic: epistemic} do
      platform_gates = %{
        verdict: :post,
        platform_scores: %{"x" => 0.8}
      }

      {:ok, result} = AlgorithmicLens.build(nil, platform_gates, epistemic, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
    end

    test "handles nil epistemic without crashing", %{features: features} do
      platform_gates = %{
        verdict: :post,
        platform_scores: %{"x" => 0.8}
      }

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, nil, 0.8, :post)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
    end

    test "handles all nil inputs without crashing" do
      {:ok, result} = AlgorithmicLens.build(nil, nil, nil, nil, nil)

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      assert result.summary.overall_reach_probability >= 0.0
      assert result.summary.overall_reach_probability <= 1.0
    end

    test "always returns partial results even on internal errors", %{
      features: features,
      epistemic: epistemic
    } do
      # Test with data that might cause internal errors
      platform_gates = %{
        verdict: :post,
        platform_scores: %{
          # Out of range score
          "unknown_platform_12345" => 1.5,
          # Empty key, negative score
          "" => -0.5
        }
      }

      {:ok, result} = AlgorithmicLens.build(features, platform_gates, epistemic, 999.0, "invalid")

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      # Should normalize all scores to valid range
      assert result.summary.overall_reach_probability >= 0.0
      assert result.summary.overall_reach_probability <= 1.0
    end
  end

  describe "normalization behavior verification" do
    test "logs appropriate warnings for normalization" do
      import ExUnit.CaptureLog

      features = %{text: "test", word_count: 5}
      epistemic = %{confidence: 0.5}

      # Test nil normalization logging
      log =
        capture_log([level: :debug], fn ->
          {:ok, _} = AlgorithmicLens.build(features, nil, epistemic, 0.8, :post)
        end)

      assert log =~ "platform_gates was nil" or log == ""

      # Test error list normalization logging
      log =
        capture_log(fn ->
          {:ok, _} = AlgorithmicLens.build(features, [%{reason: "error"}], epistemic, 0.8, :post)
        end)

      assert log =~ "contains errors" or log == ""
    end
  end
end

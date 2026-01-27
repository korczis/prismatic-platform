defmodule Sparkline.Analysis.AlgorithmicLensRegressionTest do
  @moduledoc """
  Regression tests for AlgorithmicLens crash fixes.

  These tests ensure AlgorithmicLens never raises exceptions due to:
  - platform_gates being a list instead of expected map
  - platform_gates containing error structures
  - Missing or nil epistemic maps
  - Invalid input data types

  Previous crashes fixed:
  - BadMapError when platform_gates was [%{reason: "error"}]
  - KeyError when accessing missing platform_scores
  - FunctionClauseError with unexpected data shapes
  """
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.AlgorithmicLens

  describe "platform_gates list handling - BadMapError regression" do
    setup do
      # Minimal valid inputs for testing
      features = %{
        text: "Test content for algorithmic lens analysis",
        word_count: 8,
        sentiment: 0.5,
        hashtag_count: 0,
        mention_count: 0,
        url_count: 0
      }

      epistemic = %{
        confidence: 0.7,
        evidence: %{
          sources: ["test_source"],
          citations: [],
          data_points: []
        },
        truth_score: 0.8
      }

      {:ok, features: features, epistemic: epistemic}
    end

    test "accepts evidence as list and does not raise", %{
      features: features,
      epistemic: epistemic
    } do
      # This exact structure caused the production crash
      platform_gates_as_list = [%{reason: "Platform analysis error occurred"}]

      # Should NOT raise, should return {:ok, result}
      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 platform_gates_as_list,
                 epistemic,
                 0.75,
                 :post
               )

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)

      # When given error list, should return empty platform_lens
      assert map_size(result.platform_lens) == 0

      # Summary should still have valid data
      assert result.summary.overall_reach_probability >= 0.0
      assert result.summary.overall_reach_probability <= 1.0
    end

    test "handles platform_gates as list without crashing", %{
      features: features,
      epistemic: epistemic
    } do
      # Various list structures that might appear
      test_cases = [
        # Empty list
        [],
        # List with nil
        [nil],
        # Multiple errors
        [%{reason: "error"}, %{reason: "another error"}],
        # String keys
        [%{"reason" => "string key"}],
        # Non-map elements
        ["string element"],
        # Numeric elements
        [123, 456],
        # Atom elements
        [:atom1, :atom2]
      ]

      for platform_gates <- test_cases do
        # None of these should raise
        assert {:ok, result} =
                 AlgorithmicLens.build(
                   features,
                   platform_gates,
                   epistemic,
                   0.8,
                   :post
                 )

        assert is_map(result)
        assert Map.has_key?(result, :summary)
        assert Map.has_key?(result, :platform_lens)
      end
    end

    test "returns {:ok, result} or {:error, reason} format", %{
      features: features,
      epistemic: epistemic
    } do
      # Valid case
      valid_platform_gates = %{
        verdict: :post,
        platform_scores: %{
          "x" => 0.7,
          "linkedin" => 0.8
        }
      }

      result = AlgorithmicLens.build(features, valid_platform_gates, epistemic, 0.75, :post)

      # Should always return {:ok, result} tuple
      assert {:ok, data} = result
      assert is_map(data)

      # Even with invalid data, should return {:ok, result} with degraded output
      invalid_gates = "not a map or list"
      result2 = AlgorithmicLens.build(features, invalid_gates, epistemic, 0.75, :post)

      assert {:ok, data2} = result2
      assert is_map(data2)
    end

    test "never raises exceptions with invalid inputs", %{
      features: features,
      epistemic: epistemic
    } do
      # Test various invalid inputs that should NOT raise
      invalid_inputs = [
        # All nil
        {nil, nil, nil, nil, nil},
        # Wrong types for features/epistemic
        {"string", 123, :atom, [], %{}},
        # Wrong types
        {features, "invalid", epistemic, "not a number", :invalid_action},
        # Empty maps, out of range confidence
        {%{}, %{}, %{}, -999.0, nil},
        # Wrong structure
        {features, %{platform_gates: "wrong"}, epistemic, 2.0, :post}
      ]

      for input_tuple <- invalid_inputs do
        {f, pg, e, c, a} =
          case input_tuple do
            {f, pg, e, c, a} -> {f, pg, e, c, a}
            _ -> {nil, nil, nil, nil, nil}
          end

        # Should not raise any exception
        result = AlgorithmicLens.build(f, pg, e, c, a)

        # Should return {:ok, _} tuple
        assert {:ok, data} = result
        assert is_map(data)
        assert Map.has_key?(data, :summary)
        assert Map.has_key?(data, :platform_lens)
      end
    end

    test "handles nil epistemic maps gracefully", %{features: features} do
      platform_gates = %{
        verdict: :post,
        platform_scores: %{"x" => 0.7}
      }

      # nil epistemic should not crash
      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 platform_gates,
                 # nil epistemic
                 nil,
                 0.8,
                 :post
               )

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)

      # Should still process platforms
      assert map_size(result.platform_lens) > 0
      assert Map.has_key?(result.platform_lens, "x")
    end

    test "handles missing platform_scores key", %{features: features, epistemic: epistemic} do
      # platform_gates without platform_scores key
      platform_gates = %{
        verdict: :post
        # Missing platform_scores
      }

      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 platform_gates,
                 epistemic,
                 0.75,
                 :post
               )

      assert is_map(result)
      assert Map.has_key?(result, :platform_lens)
      # Should return empty platform_lens when platform_scores missing
      assert map_size(result.platform_lens) == 0
    end

    test "handles platform_scores as non-map types", %{features: features, epistemic: epistemic} do
      test_cases = [
        %{verdict: :post, platform_scores: nil},
        %{verdict: :post, platform_scores: []},
        %{verdict: :post, platform_scores: "string"},
        %{verdict: :post, platform_scores: 123},
        %{verdict: :post, platform_scores: :atom},
        # List of tuples
        %{verdict: :post, platform_scores: [{"x", 0.7}, {"linkedin", 0.8}]}
      ]

      for platform_gates <- test_cases do
        assert {:ok, result} =
                 AlgorithmicLens.build(
                   features,
                   platform_gates,
                   epistemic,
                   0.8,
                   :post
                 )

        assert is_map(result)
        assert Map.has_key?(result, :platform_lens)
        # Should handle gracefully, potentially empty or converted
        assert is_map(result.platform_lens)
      end
    end

    test "normalizes confidence values to valid range", %{
      features: features,
      epistemic: epistemic
    } do
      platform_gates = %{
        verdict: :post,
        platform_scores: %{
          # Out of range
          "x" => 2.5,
          # Negative
          "linkedin" => -0.3,
          # Invalid type
          "instagram" => "not a number"
        }
      }

      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 platform_gates,
                 epistemic,
                 # Out of range confidence
                 999.0,
                 :post
               )

      assert is_map(result)

      # Should normalize all probabilities to 0.0-1.0 range
      assert result.summary.overall_reach_probability >= 0.0
      assert result.summary.overall_reach_probability <= 1.0

      for {_platform, analysis} <- result.platform_lens do
        if Map.has_key?(analysis, :reach_score) do
          assert analysis.reach_score >= 0.0
          assert analysis.reach_score <= 1.0
        end
      end
    end

    test "provides partial results even with internal processing errors", %{
      features: features,
      epistemic: epistemic
    } do
      # Intentionally problematic data that might cause internal errors
      platform_gates = %{
        # Unknown verdict type
        verdict: :unknown_verdict,
        platform_scores: %{
          # Empty platform name
          "" => 0.5,
          # nil key
          nil => 0.6,
          # Score is not a number
          "x" => %{nested: "object"},
          # Non-string key
          123 => 0.7
        }
      }

      epistemic_with_errors = %{
        confidence: "not a number",
        evidence: "not a map",
        unknown_field: %{causes: "problems"}
      }

      result =
        AlgorithmicLens.build(
          features,
          platform_gates,
          epistemic_with_errors,
          # nil confidence
          nil,
          # Invalid action
          "invalid_action"
        )

      # Should return either {:ok, result} or {:error, reason} but not crash
      case result do
        {:ok, data} ->
          assert is_map(data)
          assert Map.has_key?(data, :summary)
          assert Map.has_key?(data, :platform_lens)
          assert Map.has_key?(data, :metadata)

          # Summary should have required fields
          assert Map.has_key?(data.summary, :overall_reach_probability)
          assert Map.has_key?(data.summary, :confidence_level)
          assert Map.has_key?(data.summary, :recommended_action)

        {:error, _reason} ->
          # Error response is acceptable - the key is it didn't crash
          assert true
      end
    end

    test "real-world crash scenario from production logs", %{features: features} do
      # Exact data structure that caused production crash
      platform_gates_error = [
        %{
          reason: "Platform gate analysis failed: timeout",
          error_type: :timeout,
          timestamp: ~U[2024-01-01 12:00:00Z]
        }
      ]

      epistemic_partial = %{
        confidence: 0.6,
        # Missing evidence key that was expected
        truth_score: 0.7,
        metadata: %{processor: "wave4"}
      }

      # This exact combination caused BadMapError in production
      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 platform_gates_error,
                 epistemic_partial,
                 0.65,
                 :post
               )

      assert is_map(result)
      assert result.summary.overall_reach_probability >= 0.0
      assert result.summary.overall_reach_probability <= 1.0

      # Should handle error list by returning empty platform_lens
      assert result.platform_lens == %{}
    end

    test "handles deeply nested error structures", %{features: features, epistemic: epistemic} do
      complex_error = [
        %{
          reason: "Outer error",
          details: %{
            inner_errors: [
              %{reason: "Inner error 1"},
              %{reason: "Inner error 2", code: 500}
            ],
            metadata: %{
              timestamp: ~U[2024-01-01 12:00:00Z],
              retry_count: 3
            }
          }
        }
      ]

      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 complex_error,
                 epistemic,
                 0.7,
                 :post
               )

      assert is_map(result)
      assert Map.has_key?(result, :summary)
      assert Map.has_key?(result, :platform_lens)
      # Complex errors should result in empty platform_lens
      assert map_size(result.platform_lens) == 0
    end

    test "handles mixed valid and invalid platform data", %{
      features: features,
      epistemic: epistemic
    } do
      # Some platforms valid, some not
      mixed_gates = %{
        verdict: :post,
        platform_scores: %{
          # Valid
          "x" => 0.8,
          # Invalid score type
          "linkedin" => "invalid",
          # nil score
          "instagram" => nil,
          # Valid
          "facebook" => 0.6,
          # nil key
          nil => 0.5,
          # Invalid key type
          123 => 0.7
        }
      }

      assert {:ok, result} =
               AlgorithmicLens.build(
                 features,
                 mixed_gates,
                 epistemic,
                 0.75,
                 :post
               )

      assert is_map(result)
      assert Map.has_key?(result, :platform_lens)

      # Should process valid platforms
      assert Map.has_key?(result.platform_lens, "x")
      assert Map.has_key?(result.platform_lens, "facebook")

      # Invalid ones should be filtered out or handled gracefully
      for {platform, analysis} <- result.platform_lens do
        assert is_binary(platform) or is_atom(platform)
        assert is_map(analysis)

        if Map.has_key?(analysis, :reach_score) do
          assert is_number(analysis.reach_score)
          assert analysis.reach_score >= 0.0
          assert analysis.reach_score <= 1.0
        end
      end
    end

    test "always includes required summary fields", %{features: features, epistemic: epistemic} do
      # Test with various problematic inputs
      test_cases = [
        nil,
        [],
        %{},
        "string",
        123,
        [%{error: "failed"}],
        %{platform_scores: nil}
      ]

      for platform_gates <- test_cases do
        assert {:ok, result} =
                 AlgorithmicLens.build(
                   features,
                   platform_gates,
                   epistemic,
                   0.7,
                   :post
                 )

        # Summary must have at least overall_reach_probability
        assert Map.has_key?(result.summary, :overall_reach_probability)

        # Values must be in valid ranges
        assert result.summary.overall_reach_probability >= 0.0
        assert result.summary.overall_reach_probability <= 1.0

        # Confidence level might be a string or atom
        confidence = result.summary[:confidence_level] || result.summary["confidence_level"]

        if confidence do
          assert confidence in [:high, :medium, :low, "high", "medium", "low"]
        end

        # Recommended action might be a string or atom
        action = result.summary[:recommended_action] || result.summary["recommended_action"]

        if action do
          assert action in [
                   :strong_post,
                   :post,
                   :review,
                   :skip,
                   "strong_post",
                   "post",
                   "review",
                   "skip"
                 ]
        end

        # Platform analysis available might be string or boolean
        available =
          result.summary[:platform_analysis_available] ||
            result.summary["platform_analysis_available"]

        if available != nil do
          assert is_boolean(available) or available in ["true", "false"]
        end
      end
    end
  end
end

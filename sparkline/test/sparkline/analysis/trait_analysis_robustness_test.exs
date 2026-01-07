defmodule Sparkline.Analysis.TraitAnalysisRobustnessTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Sparkline.Analysis.CoreEngine

  describe "trait analysis robustness" do
    test "handles nil weak_signals without ArgumentError" do
      input = %{
        content: "Test content",
        platform: "x",
        target_audience: "general",
        input_metadata: %{}
      }

      features = %{
        word_count: 10,
        length: 10,
        sentiment: "positive",
        hashtags: ["#test"],
        emojis: []
      }

      # Pass nil as weak_signals to trigger the issue
      log =
        capture_log(fn ->
          result = CoreEngine.analyze(input, features, nil)

          assert is_map(result)
          assert Map.has_key?(result, :trait_analysis)

          # Should have gracefully handled the nil
          trait_analysis = result.trait_analysis
          assert is_map(trait_analysis)
          assert trait_analysis.status in [:complete, :failed]

          # Should not have nil virality_scores if status is complete
          if trait_analysis.status == :complete do
            assert is_map(trait_analysis.virality_scores)
          end
        end)

      # Should not have ArgumentError in logs
      refute log =~ "ArgumentError"
      refute log =~ "not a list"
    end

    test "handles non-list weak_signals without ArgumentError" do
      input = %{
        content: "Test content",
        platform: "linkedin",
        target_audience: "professionals",
        input_metadata: %{}
      }

      features = %{
        word_count: 50,
        length: 50,
        sentiment: "neutral",
        hashtags: [],
        emojis: []
      }

      # Pass a map instead of list
      invalid_weak_signals = %{type: :invalid}

      log =
        capture_log(fn ->
          result = CoreEngine.analyze(input, features, invalid_weak_signals)

          assert is_map(result)
          assert Map.has_key?(result, :trait_analysis)

          # Should have gracefully handled the invalid input
          trait_analysis = result.trait_analysis
          assert is_map(trait_analysis)
        end)

      # Should not have ArgumentError in logs
      refute log =~ "ArgumentError"
      refute log =~ "errors were found at the given arguments"
      # Should have normalization warning
      assert log =~ "weak_signals normalization"
    end

    test "provides stable default values when trait analysis fails" do
      input = %{
        content: "",
        platform: "x",
        target_audience: "general",
        input_metadata: %{}
      }

      features = %{
        word_count: 0,
        length: 0,
        content: ""
      }

      weak_signals = []

      result = CoreEngine.analyze(input, features, weak_signals)

      assert is_map(result)
      assert Map.has_key?(result, :trait_analysis)

      trait_analysis = result.trait_analysis
      assert is_map(trait_analysis)

      # Should have trait_profile even if empty
      assert Map.has_key?(trait_analysis, :trait_profile)
      assert is_map(trait_analysis.trait_profile)

      # Should have virality_scores (can be nil or default map)
      assert Map.has_key?(trait_analysis, :virality_scores)

      # Should have insights (can be default message)
      assert Map.has_key?(trait_analysis, :insights)
      assert is_list(trait_analysis.insights)

      # Should have status indicator
      assert Map.has_key?(trait_analysis, :status)
      assert trait_analysis.status in [:complete, :failed]
    end

    test "properly integrates vision traits without crashes" do
      input = %{
        content: "Check out this image!",
        platform: "instagram",
        target_audience: "general",
        input_metadata: %{
          "vision_traits" => %{
            "visual_elements" => ["person", "smile"],
            "detected_text" => "Happy moments",
            "colors" => ["bright", "warm"]
          },
          "has_vision" => true
        }
      }

      features = %{
        word_count: 4,
        length: 4,
        sentiment: "positive",
        hashtags: [],
        emojis: ["📸"]
      }

      weak_signals = [
        %{
          type: :emotional,
          impact: :positive,
          confidence: 0.8,
          description: "Positive visual content"
        }
      ]

      result = CoreEngine.analyze(input, features, weak_signals)

      assert is_map(result)
      assert Map.has_key?(result, :trait_analysis)

      trait_analysis = result.trait_analysis
      assert is_map(trait_analysis)
      assert trait_analysis.status == :complete

      # Should have properly integrated vision traits
      assert is_map(trait_analysis.trait_profile)
      assert map_size(trait_analysis.trait_profile) > 0
    end

    test "returns consistent structure for API contract" do
      input = %{
        content: "Professional update about our latest achievement",
        platform: "linkedin",
        target_audience: "professionals",
        input_metadata: %{}
      }

      features = %{
        word_count: 7,
        length: 7,
        sentiment: "positive",
        hashtags: ["#success"],
        emojis: []
      }

      weak_signals = [
        %{
          type: :network,
          impact: :positive,
          confidence: 0.7,
          description: "Professional network signal"
        }
      ]

      result = CoreEngine.analyze(input, features, weak_signals)

      trait_analysis = result.trait_analysis

      # Verify consistent structure
      assert Map.has_key?(trait_analysis, :trait_profile)
      assert Map.has_key?(trait_analysis, :virality_scores)
      assert Map.has_key?(trait_analysis, :insights)
      assert Map.has_key?(trait_analysis, :status)

      # If status is complete, virality_scores should be a proper map
      if trait_analysis.status == :complete do
        virality = trait_analysis.virality_scores
        assert is_map(virality)
        assert Map.has_key?(virality, :viral_potential)
        assert is_number(virality.viral_potential)
        assert virality.viral_potential >= 0.0 and virality.viral_potential <= 1.0
      end
    end
  end
end

defmodule Sparkline.Analysis.TraitAnalysisWarningFixTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Sparkline.Analysis.CoreEngine

  describe "trait analysis warning fix" do
    test "no warnings when weak_signals is nil" do
      features = %{word_count: 100, hashtags: ["test"]}
      metadata = %{"text" => "Some test content"}

      # Capture any logs during execution
      log_output =
        capture_log(fn ->
          result = CoreEngine.run_trait_analysis(features, nil, metadata)
          assert is_map(result)
          assert result.status in [:complete, :failed]
        end)

      # The log should NOT contain the ArgumentError warning
      refute String.contains?(log_output, "ArgumentError")
      refute String.contains?(log_output, "not a list")
      refute String.contains?(log_output, "Trait analysis failed")
    end

    test "no warnings when weak_signals is not a list" do
      features = %{word_count: 100}
      metadata = %{"text" => "Test content"}

      # Test various non-list inputs
      for invalid_input <- ["string", %{}, 42, :atom] do
        log_output =
          capture_log(fn ->
            result = CoreEngine.run_trait_analysis(features, invalid_input, metadata)
            assert is_map(result)
            assert result.status in [:complete, :failed]
          end)

        # Should handle gracefully without warnings
        refute String.contains?(log_output, "ArgumentError")
        refute String.contains?(log_output, "not a list")
        refute String.contains?(log_output, "Trait analysis failed")
      end
    end

    test "works correctly with valid weak_signals list" do
      features = %{
        word_count: 150,
        hashtags: ["elixir"],
        emojis: ["😀"],
        engagement_triggers: [:question]
      }

      weak_signals = [
        %{type: :trend, confidence: 0.8, description: "trending", impact: :positive}
      ]

      metadata = %{"text" => "Test content with question?"}

      log_output =
        capture_log(fn ->
          result = CoreEngine.run_trait_analysis(features, weak_signals, metadata)

          assert is_map(result)
          assert result.status == :complete
          assert is_map(result.trait_profile)
          assert is_map(result.virality_scores)
          assert is_list(result.insights)
        end)

      # Should not have any warnings
      refute String.contains?(log_output, "[warning]")
      refute String.contains?(log_output, "ArgumentError")
    end

    test "handles malformed weak_signals entries gracefully" do
      features = %{word_count: 100}

      # Mix of valid and malformed entries
      weak_signals = [
        # Valid
        %{type: :trend, confidence: 0.8},
        # Missing type
        %{confidence: 0.5},
        # Missing confidence
        %{type: :network},
        # Empty map
        %{},
        # Nil entry (shouldn't happen but defensive)
        nil
      ]

      metadata = %{"text" => "Content"}

      log_output =
        capture_log(fn ->
          result = CoreEngine.run_trait_analysis(features, weak_signals, metadata)

          assert is_map(result)
          assert result.status in [:complete, :failed]

          if result.status == :complete do
            assert is_map(result.trait_profile)
          end
        end)

      # Should handle gracefully without crashing
      refute String.contains?(log_output, "** (KeyError)")
      refute String.contains?(log_output, "** (ArgumentError)")
    end
  end
end

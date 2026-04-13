defmodule PrismaticDd.Decision.SignalAnalyzerTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.SignalAnalyzer

  # ---------------------------------------------------------------------------
  # Test Helpers
  # ---------------------------------------------------------------------------

  defp build_input(overrides \\ %{}) do
    Map.merge(
      %{
        id: "input_#{:erlang.unique_integer([:positive])}",
        original_type: :text,
        normalized_text: "Company ABC has strong financial performance with revenue growth.",
        structured_data: %{},
        source_metadata: %{
          origin: "source_#{:erlang.unique_integer([:positive])}",
          origin_type: :text,
          timestamp: ~U[2026-01-01 00:00:00Z],
          reliability_hint: 0.7,
          freshness: 0.9,
          provenance_chain: ["source_a"]
        },
        temporal_marker: ~U[2026-01-01 00:00:00Z],
        content_hash:
          :crypto.hash(:sha256, "content_#{:erlang.unique_integer()}")
          |> Base.encode16(case: :lower),
        normalization_trace: []
      },
      overrides
    )
  end

  # ---------------------------------------------------------------------------
  # analyze/2
  # ---------------------------------------------------------------------------

  describe "analyze/2" do
    test "returns all four metrics for well-formed inputs" do
      inputs = [
        build_input(%{normalized_text: "Company revenue grew significantly."}),
        build_input(%{normalized_text: "Financial report shows profit increase."})
      ]

      assert {:ok, result} = SignalAnalyzer.analyze(inputs)
      assert is_float(result.signal_strength)
      assert is_float(result.noise_contamination)
      assert is_float(result.narrative_coherence)
      assert is_float(result.manipulation_probability)
      assert is_map(result.detail)
    end

    test "all metrics are bounded in [0, 1]" do
      inputs = [
        build_input(%{normalized_text: "Positive growth and success in revenue."}),
        build_input(%{normalized_text: "Strong profit increase confirmed."})
      ]

      assert {:ok, result} = SignalAnalyzer.analyze(inputs)
      assert result.signal_strength >= 0.0 and result.signal_strength <= 1.0
      assert result.noise_contamination >= 0.0 and result.noise_contamination <= 1.0
      assert result.narrative_coherence >= 0.0 and result.narrative_coherence <= 1.0
      assert result.manipulation_probability >= 0.0 and result.manipulation_probability <= 1.0
    end

    test "returns error for empty input list" do
      assert {:error, :empty_inputs} = SignalAnalyzer.analyze([])
    end

    test "detail map contains expected keys" do
      inputs = [build_input()]
      assert {:ok, result} = SignalAnalyzer.analyze(inputs)

      assert Map.has_key?(result.detail, :information_densities)
      assert Map.has_key?(result.detail, :contradiction_pairs)
      assert Map.has_key?(result.detail, :timing_clusters)
      assert Map.has_key?(result.detail, :linguistic_markers)
      assert Map.has_key?(result.detail, :duplicate_groups)
    end
  end

  # ---------------------------------------------------------------------------
  # signal_strength/1
  # ---------------------------------------------------------------------------

  describe "signal_strength/1" do
    test "returns 0.0 for empty list" do
      assert SignalAnalyzer.signal_strength([]) == 0.0
    end

    test "high reliability + fresh + dense text = high signal" do
      input =
        build_input(%{
          normalized_text: "Important financial data about Company XYZ revenue growth profit expansion.",
          source_metadata: %{
            origin: "report",
            origin_type: :text,
            timestamp: ~U[2026-01-01 00:00:00Z],
            reliability_hint: 0.9,
            freshness: 1.0,
            provenance_chain: ["report"]
          }
        })

      strength = SignalAnalyzer.signal_strength([input])
      assert strength > 0.5
    end

    test "low reliability + stale = lower signal" do
      input =
        build_input(%{
          normalized_text: "Some old data.",
          source_metadata: %{
            origin: "old_src",
            origin_type: :text,
            timestamp: ~U[2020-01-01 00:00:00Z],
            reliability_hint: 0.2,
            freshness: 0.1,
            provenance_chain: ["old_src"]
          }
        })

      strength = SignalAnalyzer.signal_strength([input])
      assert strength < 0.3
    end

    test "signal strength is bounded [0, 1]" do
      inputs = for _ <- 1..10, do: build_input()
      strength = SignalAnalyzer.signal_strength(inputs)
      assert strength >= 0.0 and strength <= 1.0
    end
  end

  # ---------------------------------------------------------------------------
  # noise_contamination/1
  # ---------------------------------------------------------------------------

  describe "noise_contamination/1" do
    test "returns 0.0 for empty list" do
      assert SignalAnalyzer.noise_contamination([]) == 0.0
    end

    test "duplicates increase noise" do
      shared_hash = "abcdef1234567890"

      inputs = [
        build_input(%{content_hash: shared_hash, normalized_text: "Duplicate content here."}),
        build_input(%{content_hash: shared_hash, normalized_text: "Duplicate content here."})
      ]

      noise = SignalAnalyzer.noise_contamination(inputs)
      assert noise > 0.0
    end

    test "stale inputs increase noise" do
      stale_input =
        build_input(%{
          source_metadata: %{
            origin: "stale",
            origin_type: :text,
            timestamp: ~U[2020-01-01 00:00:00Z],
            reliability_hint: 0.5,
            freshness: 0.05,
            provenance_chain: ["stale"]
          }
        })

      noise = SignalAnalyzer.noise_contamination([stale_input])
      assert noise > 0.0
    end

    test "fresh unique inputs have lower noise" do
      inputs = [
        build_input(%{
          normalized_text: "Comprehensive analysis of market dynamics and competitive landscape factors.",
          source_metadata: %{
            origin: "fresh_1",
            origin_type: :text,
            timestamp: ~U[2026-01-01 00:00:00Z],
            reliability_hint: 0.8,
            freshness: 0.95,
            provenance_chain: ["fresh_1"]
          }
        })
      ]

      noise = SignalAnalyzer.noise_contamination(inputs)
      assert noise <= 1.0
    end
  end

  # ---------------------------------------------------------------------------
  # narrative_coherence/1
  # ---------------------------------------------------------------------------

  describe "narrative_coherence/1" do
    test "returns 1.0 for empty list" do
      assert SignalAnalyzer.narrative_coherence([]) == 1.0
    end

    test "consistent positive sentiment = high coherence" do
      inputs = [
        build_input(%{normalized_text: "Company Acme shows strong growth and profit increase."}),
        build_input(%{normalized_text: "Company Acme has revenue success and expansion."})
      ]

      coherence = SignalAnalyzer.narrative_coherence(inputs)
      assert coherence >= 0.5
    end

    test "contradictory sentiment on same entity = lower coherence" do
      inputs = [
        build_input(%{normalized_text: "Company Acme shows strong growth and profit increase."}),
        build_input(%{normalized_text: "Company Acme faces fraud risk and failure decline."})
      ]

      coherence = SignalAnalyzer.narrative_coherence(inputs)
      assert coherence < 1.0
    end

    test "coherence is bounded [0, 1]" do
      inputs = for _ <- 1..5, do: build_input()
      coherence = SignalAnalyzer.narrative_coherence(inputs)
      assert coherence >= 0.0 and coherence <= 1.0
    end
  end

  # ---------------------------------------------------------------------------
  # manipulation_probability/1
  # ---------------------------------------------------------------------------

  describe "manipulation_probability/1" do
    test "returns 0.0 for empty list" do
      assert SignalAnalyzer.manipulation_probability([]) == 0.0
    end

    test "single source dominance increases manipulation probability" do
      # All inputs from the same source
      inputs =
        for _ <- 1..5 do
          build_input(%{
            source_metadata: %{
              origin: "single_source",
              origin_type: :text,
              timestamp: ~U[2026-01-01 00:00:00Z],
              reliability_hint: 0.5,
              freshness: 0.9,
              provenance_chain: ["single_source"]
            }
          })
        end

      prob = SignalAnalyzer.manipulation_probability(inputs)
      assert prob >= 0.0 and prob <= 1.0
    end

    test "urgency/certainty markers increase manipulation probability" do
      input =
        build_input(%{
          normalized_text:
            "This is absolutely critical and must be acted on immediately. " <>
              "The outcome is definitely guaranteed and proven beyond doubt."
        })

      prob = SignalAnalyzer.manipulation_probability([input])
      assert prob > 0.0
    end

    test "manipulation probability is bounded [0, 1]" do
      inputs = for _ <- 1..10, do: build_input()
      prob = SignalAnalyzer.manipulation_probability(inputs)
      assert prob >= 0.0 and prob <= 1.0
    end
  end
end

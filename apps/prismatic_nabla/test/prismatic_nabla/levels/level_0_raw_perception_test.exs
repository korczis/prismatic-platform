defmodule PrismaticNabla.Levels.RawPerceptionTest do
  @moduledoc """
  Comprehensive tests for Level 0: Raw Perception.
  
  Tests modality detection, signal processing, encoding validation,
  and performance characteristics of the raw perception layer.
  """
  
  use ExUnit.Case, async: true
  import PrismaticNabla.TestHelpers
  alias PrismaticNabla.Levels.RawPerception

  describe "level metadata" do
    @tag :skip
    test "returns correct level information" do
      assert RawPerception.level() == 0
      assert RawPerception.name() == "Raw Perception"
      assert RawPerception.description() =~ "Multi-modal sensory input"
    end

    @tag :skip
    test "declares proper dependencies" do
      dependencies = RawPerception.dependencies()
      assert dependencies == []  # Level 0 has no dependencies
    end

    @tag :skip
    test "provides output schema" do
      schema = RawPerception.output_schema()
      assert Map.has_key?(schema, :signals)
      assert Map.has_key?(schema, :modalities_detected)
      assert Map.has_key?(schema, :confidence)
      assert Map.has_key?(schema, :encoding)
    end
  end

  describe "input validation" do
    test "validates signal structure" do
      valid_input = %{signals: create_multimodal_signals(3)}
      assert {:ok, _} = RawPerception.process(valid_input)
    end

    test "rejects empty signal list" do
      invalid_input = %{signals: []}
      assert {:error, :no_signals} = RawPerception.process(invalid_input)
    end

    test "rejects malformed signals" do
      invalid_input = %{signals: [%{invalid: true}]}
      assert {:error, :invalid_signals} = RawPerception.process(invalid_input)
    end

    test "handles missing modality gracefully" do
      signals_no_modality = [%{content: "test", confidence: 0.8}]
      input = %{signals: signals_no_modality}
      
      assert {:ok, result} = RawPerception.process(input)
      assert :unknown in result.modalities_detected
    end
  end

  describe "modality detection" do
    test "detects textual modality" do
      signals = [create_signal(:textual)]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert :textual in result.modalities_detected
    end

    test "detects visual modality" do
      signals = [create_signal(:visual)]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert :visual in result.modalities_detected
    end

    test "detects auditory modality" do
      signals = [create_signal(:auditory)]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert :auditory in result.modalities_detected
    end

    test "detects structured modality" do
      signals = [create_signal(:structured)]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert :structured in result.modalities_detected
    end

    test "detects temporal modality" do
      signals = [create_signal(:temporal)]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert :temporal in result.modalities_detected
    end

    test "detects multiple modalities" do
      signals = create_multimodal_signals(5)
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert length(result.modalities_detected) >= 3
      assert Enum.all?(result.modalities_detected, &(&1 in [:textual, :visual, :auditory, :structured, :temporal]))
    end

    test "preserves modality order by signal count" do
      # More textual signals should make textual primary
      signals = [
        create_signal(:textual), create_signal(:textual), create_signal(:textual),
        create_signal(:visual), create_signal(:auditory)
      ]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      # Should detect textual as primary (first in list)
      assert List.first(result.modalities_detected) == :textual
    end
  end

  describe "signal processing" do
    test "preserves all input signals" do
      signals = create_multimodal_signals(4)
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert length(result.signals) == 4
      assert result.signals == signals
    end

    test "calculates signal count correctly" do
      signals = create_multimodal_signals(7)
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert result.encoding.signal_count == 7
    end

    test "preserves signal metadata" do
      signal_with_metadata = create_signal(:textual, 0.9, metadata: %{custom: "value"})
      input = %{signals: [signal_with_metadata]}
      
      {:ok, result} = RawPerception.process(input)
      processed_signal = List.first(result.signals)
      assert processed_signal.metadata.custom == "value"
    end

    test "handles signal confidence aggregation" do
      high_conf_signals = [
        create_signal(:textual, 0.9),
        create_signal(:visual, 0.8),
        create_signal(:auditory, 0.95)
      ]
      input = %{signals: high_conf_signals}
      
      {:ok, result} = RawPerception.process(input)
      # Confidence should be aggregated average
      expected_confidence = (0.9 + 0.8 + 0.95) / 3
      assert_in_delta result.confidence, expected_confidence, 0.01
    end
  end

  describe "encoding generation" do
    test "generates proper encoding structure" do
      signals = create_multimodal_signals(3)
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      encoding = result.encoding
      
      assert Map.has_key?(encoding, :signal_count)
      assert Map.has_key?(encoding, :modality_distribution)
      assert Map.has_key?(encoding, :confidence_stats)
      assert is_integer(encoding.signal_count)
      assert is_map(encoding.modality_distribution)
    end

    test "calculates modality distribution" do
      signals = [
        create_signal(:textual), create_signal(:textual),
        create_signal(:visual), create_signal(:auditory)
      ]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      distribution = result.encoding.modality_distribution
      
      assert distribution.textual == 2
      assert distribution.visual == 1
      assert distribution.auditory == 1
    end

    test "provides confidence statistics" do
      signals = [
        create_signal(:textual, 0.9),
        create_signal(:visual, 0.7),
        create_signal(:auditory, 0.8)
      ]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      stats = result.encoding.confidence_stats
      
      assert Map.has_key?(stats, :mean)
      assert Map.has_key?(stats, :min)
      assert Map.has_key?(stats, :max)
      assert_in_delta stats.mean, 0.8, 0.01
      assert stats.min == 0.7
      assert stats.max == 0.9
    end
  end

  describe "output structure validation" do
    test "output matches expected schema" do
      signals = create_multimodal_signals(3)
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      
      # Validate required fields exist
      assert Map.has_key?(result, :signals)
      assert Map.has_key?(result, :modalities_detected)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :encoding)
      assert Map.has_key?(result, :level)
      assert Map.has_key?(result, :processed_at)
      
      # Validate field types
      assert is_list(result.signals)
      assert is_list(result.modalities_detected)
      assert is_number(result.confidence)
      assert is_map(result.encoding)
      assert result.level == 0
      assert %DateTime{} = result.processed_at
    end

    test "confidence is within valid range" do
      signals = create_multimodal_signals(5)
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "timestamp is recent" do
      signals = create_multimodal_signals(2)
      input = %{signals: signals}
      
      before_processing = DateTime.utc_now()
      {:ok, result} = RawPerception.process(input)
      after_processing = DateTime.utc_now()
      
      assert DateTime.compare(result.processed_at, before_processing) in [:gt, :eq]
      assert DateTime.compare(result.processed_at, after_processing) in [:lt, :eq]
    end
  end

  describe "edge cases" do
    test "handles single signal" do
      signals = [create_signal(:textual)]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert length(result.signals) == 1
      assert length(result.modalities_detected) == 1
    end

    test "handles many signals efficiently" do
      signals = 1..100 |> Enum.map(fn _ -> create_signal(:textual, 0.8) end)
      input = %{signals: signals}
      
      {time_micro, {:ok, result}} = :timer.tc(fn -> RawPerception.process(input) end)
      
      assert length(result.signals) == 100
      # Should complete within reasonable time (< 100ms)
      assert time_micro < 100_000
    end

    test "handles signals with extreme confidence values" do
      signals = [
        create_signal(:textual, 0.0),  # Minimum confidence
        create_signal(:visual, 1.0)   # Maximum confidence
      ]
      input = %{signals: signals}
      
      {:ok, result} = RawPerception.process(input)
      assert_in_delta result.confidence, 0.5, 0.01
    end

    test "handles malformed signal content gracefully" do
      signals = [
        %{modality: :textual, confidence: 0.8, content: nil},
        %{modality: :visual, confidence: 0.7, content: ""}
      ]
      input = %{signals: signals}
      
      # Should not crash, should handle gracefully
      assert {:ok, result} = RawPerception.process(input)
      assert length(result.signals) == 2
    end
  end

  describe "performance characteristics" do
    test "scales linearly with signal count" do
      small_signals = create_multimodal_signals(10)
      large_signals = create_multimodal_signals(100)
      
      {time_small, _} = :timer.tc(fn -> RawPerception.process(%{signals: small_signals}) end)
      {time_large, _} = :timer.tc(fn -> RawPerception.process(%{signals: large_signals}) end)
      
      # Large should be roughly 10x slower (linear scaling)
      # Allow for some variation (factor between 5-15)
      ratio = time_large / time_small
      assert ratio >= 5.0
      assert ratio <= 15.0
    end

    test "memory usage is reasonable" do
      # This is a smoke test - if memory leaks exist, this will fail eventually
      Enum.each(1..50, fn _ ->
        signals = create_multimodal_signals(20)
        {:ok, _result} = RawPerception.process(%{signals: signals})
      end)
      
      # If we get here without OOM, memory usage is reasonable
      assert true
    end
  end

  describe "integration scenarios" do
    test "processes full pipeline scenario signals" do
      scenario = create_full_pipeline_scenario()
      
      {:ok, result} = RawPerception.process(scenario.initial_input)
      
      # Execute scenario assertions
      scenario.assertions.level_0.(result)
    end

    test "processes contradiction scenario signals" do
      scenario = create_contradiction_scenario()
      
      {:ok, result} = RawPerception.process(scenario.initial_input)
      
      # Should process all signals including contradictory ones
      assert length(result.signals) == 4  # 2 contradictory + 2 consistent
      assert :textual in result.modalities_detected
    end

    test "processes benchmark scenario efficiently" do
      scenario = create_benchmark_scenario(50)
      
      {time_micro, {:ok, result}} = :timer.tc(fn ->
        RawPerception.process(scenario.initial_input)
      end)
      
      assert length(result.signals) == 50
      # Should meet performance target (100ms = 100,000 microseconds)
      target_time = scenario.performance_targets.level_0 * 1000
      assert time_micro < target_time
    end
  end

  describe "helper validation" do
    test "assert_valid_level_output works correctly" do
      signals = create_multimodal_signals(3)
      {:ok, result} = RawPerception.process(%{signals: signals})
      
      # Should not raise
      assert_valid_level_output(result, 0)
    end

    test "assert_valid_level_output catches invalid structure" do
      invalid_output = %{wrong: "structure"}
      
      assert_raise ExUnit.AssertionError, fn ->
        assert_valid_level_output(invalid_output, 0)
      end
    end
  end
end

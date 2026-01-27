defmodule PrismaticBifurcation.DataPipelineTest do
  @moduledoc """
  Comprehensive tests for the DataPipeline module.

  Tests cover:
  - Input validation
  - Preprocessing pipeline stages
  - End-to-end analysis
  - Streaming analysis
  - Consensus analysis
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.DataPipeline
  alias PrismaticBifurcation.DecisionEnvelope

  # ============================================================================
  # Test Helpers
  # ============================================================================

  defp generate_sinusoidal_signal(length, frequency \\ 0.05) do
    for i <- 0..(length - 1), do: :math.sin(2 * :math.pi * frequency * i)
  end

  defp generate_noisy_signal(length, noise_level \\ 0.1) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi * 0.05 * i) + :rand.uniform() * noise_level
    end
  end

  defp generate_trending_signal(length, slope \\ 0.01) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi * 0.05 * i) + i * slope
    end
  end

  # ============================================================================
  # Validation Tests
  # ============================================================================

  describe "validate_input/2" do
    test "validates empty data" do
      assert {:error, :empty_data} = DataPipeline.validate_input([])
    end

    test "validates minimum length requirement" do
      short_data = [1.0, 2.0, 3.0]
      {:ok, result} = DataPipeline.validate_input(short_data)

      assert result.valid == false
      assert :insufficient_data in result.issues
    end

    test "accepts valid sinusoidal signal" do
      signal = generate_sinusoidal_signal(100)
      {:ok, result} = DataPipeline.validate_input(signal)

      assert result.valid == true
      assert Enum.empty?(result.issues)
      assert result.quality_score > 0.5
    end

    test "validates constant data" do
      constant_data = List.duplicate(5.0, 50)
      {:ok, result} = DataPipeline.validate_input(constant_data)

      assert result.valid == false
      assert :constant_data in result.issues
    end

    test "allows constant data when configured" do
      constant_data = List.duplicate(5.0, 50)
      {:ok, result} = DataPipeline.validate_input(constant_data, allow_constant: true)

      assert result.valid == true
      refute :constant_data in result.issues
    end

    test "detects non-numeric values" do
      mixed_data = [1.0, 2.0, :atom, 4.0, "string"] ++ List.duplicate(1.0, 25)
      {:ok, result} = DataPipeline.validate_input(mixed_data)

      assert :non_numeric_values in result.issues
      assert result.statistics.non_numeric_count == 2
    end

    test "computes quality score" do
      good_signal = generate_sinusoidal_signal(200)
      {:ok, good_result} = DataPipeline.validate_input(good_signal)

      short_signal = generate_sinusoidal_signal(25)
      {:ok, short_result} = DataPipeline.validate_input(short_signal)

      # Both should have quality scores in valid range
      assert good_result.quality_score >= 0.0 and good_result.quality_score <= 1.0
      assert short_result.quality_score >= 0.0 and short_result.quality_score <= 1.0

      # Good signal should have reasonable quality score
      assert good_result.quality_score > 0.5
    end

    test "computes statistics" do
      signal = generate_sinusoidal_signal(100)
      {:ok, result} = DataPipeline.validate_input(signal)

      assert Map.has_key?(result.statistics, :length)
      assert Map.has_key?(result.statistics, :mean)
      assert Map.has_key?(result.statistics, :variance)
      assert Map.has_key?(result.statistics, :std_dev)
      assert result.statistics.length == 100
    end

    test "detects outliers and adds warnings" do
      # Signal with extreme outliers
      signal = generate_sinusoidal_signal(80) ++ [100.0, -100.0] ++ generate_sinusoidal_signal(18)
      {:ok, result} = DataPipeline.validate_input(signal)

      assert result.statistics.outlier_ratio > 0
    end

    test "validates invalid data type" do
      assert {:error, :invalid_data_type} = DataPipeline.validate_input("not a list")
      assert {:error, :invalid_data_type} = DataPipeline.validate_input(123)
    end
  end

  # ============================================================================
  # Preprocessing Pipeline Tests
  # ============================================================================

  describe "prepare_data/2" do
    test "performs normalization by default" do
      signal = for i <- 1..100, do: i * 1.0
      {:ok, result} = DataPipeline.prepare_data(signal)

      # Check that mean is approximately zero
      mean = Enum.sum(result.data) / length(result.data)
      assert abs(mean) < 0.01

      # Check pipeline stages
      normalize_stage = Enum.find(result.pipeline_stages, &(&1.stage == :normalize))
      assert normalize_stage != nil
      refute normalize_stage.skipped
    end

    test "performs linear detrending" do
      # Signal with linear trend
      signal = generate_trending_signal(100, 0.1)
      {:ok, result} = DataPipeline.prepare_data(signal, detrend: :linear)

      detrend_stage = Enum.find(result.pipeline_stages, &(&1.stage == :detrend))
      assert detrend_stage != nil
      assert detrend_stage.mode == :linear
      refute detrend_stage.skipped
    end

    test "skips detrending when disabled" do
      signal = generate_sinusoidal_signal(100)
      {:ok, result} = DataPipeline.prepare_data(signal, detrend: :none)

      detrend_stage = Enum.find(result.pipeline_stages, &(&1.stage == :detrend))
      assert detrend_stage.skipped
      assert detrend_stage.mode == :none
    end

    test "performs polynomial detrending" do
      signal = generate_trending_signal(100)
      {:ok, result} = DataPipeline.prepare_data(signal, detrend: :polynomial, detrend_order: 3)

      detrend_stage = Enum.find(result.pipeline_stages, &(&1.stage == :detrend))
      assert detrend_stage.mode == :polynomial
      assert detrend_stage.order == 3
    end

    test "performs Takens embedding when enabled" do
      signal = generate_sinusoidal_signal(200)

      {:ok, result} =
        DataPipeline.prepare_data(signal, embed: true, embed_dimension: 3, embed_delay: 5)

      embed_stage = Enum.find(result.pipeline_stages, &(&1.stage == :embed))
      refute embed_stage.skipped
      assert embed_stage.dimension == 3
      assert embed_stage.delay == 5
      assert result.embedded != nil
      assert length(hd(result.embedded)) == 3
    end

    test "auto-determines embedding parameters" do
      signal = generate_sinusoidal_signal(300)

      {:ok, result} =
        DataPipeline.prepare_data(signal, embed: true, embed_dimension: :auto, embed_delay: :auto)

      embed_stage = Enum.find(result.pipeline_stages, &(&1.stage == :embed))
      refute embed_stage.skipped
      assert embed_stage.dimension >= 1
      assert embed_stage.delay >= 1
    end

    test "returns metadata" do
      signal = generate_sinusoidal_signal(100)
      {:ok, result} = DataPipeline.prepare_data(signal)

      assert result.metadata.original_length == 100
      assert result.metadata.processed_length == 100
      assert result.metadata.processing_time_us > 0
      assert result.metadata.timestamp != nil
    end

    test "returns config in result" do
      signal = generate_sinusoidal_signal(100)
      {:ok, result} = DataPipeline.prepare_data(signal, normalize: true, detrend: :linear)

      assert result.config.normalize == true
      assert result.config.detrend == :linear
    end

    test "fails validation for invalid data" do
      {:error, :empty_data} = DataPipeline.prepare_data([])

      short_data = [1.0, 2.0]
      {:error, {:validation_failed, issues}} = DataPipeline.prepare_data(short_data)
      assert :insufficient_data in issues
    end

    test "preserves data length through pipeline without embedding" do
      signal = generate_sinusoidal_signal(100)
      {:ok, result} = DataPipeline.prepare_data(signal)

      assert length(result.data) == 100
    end

    test "handles integer input" do
      signal = Enum.to_list(1..100)
      {:ok, result} = DataPipeline.prepare_data(signal)

      assert length(result.data) == 100
      assert is_float(hd(result.data))
    end
  end

  # ============================================================================
  # End-to-End Analysis Tests
  # ============================================================================

  describe "analyze_with_pipeline/3" do
    # Define a simple test detector
    # Note: Detection module validates detect/3 exists but calls detect/2
    defmodule TestDetector do
      defstruct [:type]

      # Called by run_detector (arity 2)
      def detect(_detector, time_series) do
        # Simple mock detection
        confidence =
          if length(time_series) > 50 do
            0.75
          else
            0.3
          end

        {:ok,
         %{
           bifurcation_type: :hopf,
           confidence: confidence,
           critical_parameter: 0.5,
           evidence: %{eigenvalues: [0.01, -0.02]}
         }}
      end

      # Validated by Detection.validate_detector (arity 3)
      def detect(detector, time_series, _opts), do: detect(detector, time_series)
    end

    test "performs end-to-end analysis" do
      detector = %TestDetector{type: :test}
      signal = generate_sinusoidal_signal(100)

      {:ok, envelope} = DataPipeline.analyze_with_pipeline(detector, signal, publish: false)

      assert %DecisionEnvelope{} = envelope
      assert envelope.decision_type == :bifurcation_detected
      assert envelope.confidence > 0
    end

    test "includes pipeline info in envelope" do
      detector = %TestDetector{type: :test}
      signal = generate_sinusoidal_signal(100)

      {:ok, envelope} = DataPipeline.analyze_with_pipeline(detector, signal, publish: false)

      assert Map.has_key?(envelope.payload, :pipeline_info)
      assert Map.has_key?(envelope.evidence, :pipeline_stages)
    end

    test "fails with invalid data" do
      detector = %TestDetector{type: :test}

      {:error, :empty_data} = DataPipeline.analyze_with_pipeline(detector, [], publish: false)
    end
  end

  # ============================================================================
  # Streaming Analysis Tests
  # ============================================================================

  describe "stream_analysis/2" do
    test "creates valid stream" do
      data = generate_sinusoidal_signal(512)
      stream = DataPipeline.stream_analysis(data, window_size: 64, step_size: 32)

      results = Enum.take(stream, 5)
      assert length(results) > 0
    end

    test "returns results with timestamps" do
      data = generate_sinusoidal_signal(256)
      stream = DataPipeline.stream_analysis(data, window_size: 64)

      [{:ok, result} | _] = Enum.take(stream, 1)

      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :window_index)
      assert Map.has_key?(result, :quality_score)
    end

    test "respects window and step size" do
      data = generate_sinusoidal_signal(320)
      stream = DataPipeline.stream_analysis(data, window_size: 64, step_size: 64)

      # With 320 points, 64 window, 64 step: should get 5 windows (0-63, 64-127, 128-191, 192-255, 256-319)
      results = Enum.to_list(stream)
      assert length(results) == 5
    end

    test "includes processing time" do
      data = generate_sinusoidal_signal(256)
      stream = DataPipeline.stream_analysis(data, window_size: 64)

      [{:ok, result} | _] = Enum.take(stream, 1)
      assert result.processing_time_us > 0
    end
  end

  # ============================================================================
  # Consensus Analysis Tests
  # ============================================================================

  describe "consensus_analysis/3" do
    defmodule MockDetectorA do
      defstruct []

      def new, do: {:ok, %__MODULE__{}}

      # Consensus uses detect/3 with opts
      def detect(_det, _ts, _opts) do
        {:ok,
         %{
           bifurcation_type: :hopf,
           confidence: 0.8,
           evidence: %{}
         }}
      end
    end

    defmodule MockDetectorB do
      defstruct []

      def new, do: {:ok, %__MODULE__{}}

      def detect(_det, _ts, _opts) do
        {:ok,
         %{
           bifurcation_type: :hopf,
           confidence: 0.7,
           evidence: %{}
         }}
      end
    end

    defmodule MockDetectorC do
      defstruct []

      def new, do: {:ok, %__MODULE__{}}

      def detect(_det, _ts, _opts) do
        {:ok,
         %{
           bifurcation_type: :pitchfork,
           confidence: 0.6,
           evidence: %{}
         }}
      end
    end

    test "computes consensus from multiple detectors" do
      detectors = [
        {:detector_a, MockDetectorA},
        {:detector_b, MockDetectorB}
      ]

      signal = generate_sinusoidal_signal(100)
      {:ok, envelope} = DataPipeline.consensus_analysis(detectors, signal)

      assert %DecisionEnvelope{} = envelope
      assert envelope.payload.bifurcation_type == :hopf
      assert envelope.payload.consensus.agreement_ratio > 0.5
    end

    test "handles disagreement between detectors" do
      detectors = [
        {:detector_a, MockDetectorA},
        {:detector_c, MockDetectorC}
      ]

      signal = generate_sinusoidal_signal(100)
      {:ok, envelope} = DataPipeline.consensus_analysis(detectors, signal)

      consensus = envelope.payload.consensus
      assert length(consensus.dissenting_votes) > 0
    end

    test "fails with invalid data" do
      detectors = [{:detector_a, MockDetectorA}]
      {:error, :empty_data} = DataPipeline.consensus_analysis(detectors, [])
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles single element data" do
      {:error, {:validation_failed, issues}} = DataPipeline.prepare_data([1.0])
      assert :insufficient_data in issues
    end

    test "handles very long data" do
      long_signal = generate_sinusoidal_signal(10_000)
      {:ok, result} = DataPipeline.prepare_data(long_signal)

      assert length(result.data) == 10_000
    end

    test "handles data with zeros" do
      zeros = List.duplicate(0.0, 30) ++ generate_sinusoidal_signal(70)
      {:ok, result} = DataPipeline.validate_input(zeros)

      assert result.valid == true
    end

    test "handles negative values" do
      negative = for i <- 1..100, do: -i * 0.1
      {:ok, result} = DataPipeline.prepare_data(negative)

      assert length(result.data) == 100
    end

    test "handles mixed positive and negative" do
      mixed = for i <- 1..100, do: :math.sin(i * 0.1) * 100
      {:ok, result} = DataPipeline.prepare_data(mixed)

      assert length(result.data) == 100
    end

    test "handles small variance data" do
      small_variance = for _ <- 1..100, do: 1.0 + :rand.uniform() * 0.0001
      {:ok, validation} = DataPipeline.validate_input(small_variance)

      # Should be valid (not constant, just small variance)
      assert validation.valid == true
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration" do
    test "full pipeline with all stages" do
      signal = generate_trending_signal(200)

      {:ok, result} =
        DataPipeline.prepare_data(signal,
          normalize: true,
          detrend: :linear,
          embed: true,
          embed_dimension: 3,
          embed_delay: 5
        )

      # Check all stages executed
      assert length(result.pipeline_stages) == 4

      normalize_stage = Enum.find(result.pipeline_stages, &(&1.stage == :normalize))
      detrend_stage = Enum.find(result.pipeline_stages, &(&1.stage == :detrend))
      embed_stage = Enum.find(result.pipeline_stages, &(&1.stage == :embed))

      refute normalize_stage.skipped
      refute detrend_stage.skipped
      refute embed_stage.skipped

      # Verify embedding was performed
      assert result.embedded != nil
      assert length(result.embedded) > 0
    end

    test "pipeline config is preserved" do
      signal = generate_sinusoidal_signal(100)

      {:ok, result} =
        DataPipeline.prepare_data(signal,
          sensitivity: :high,
          detrend: :polynomial,
          detrend_order: 3
        )

      assert result.config.sensitivity == :high
      assert result.config.detrend == :polynomial
      assert result.config.detrend_order == 3
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "processes large signal within reasonable time" do
      large_signal = generate_sinusoidal_signal(5000)

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          DataPipeline.prepare_data(large_signal)
        end)

      # Should complete within 1 second for 5000 points
      assert time_us < 1_000_000
    end

    @tag :performance
    test "embedding performance is acceptable" do
      signal = generate_sinusoidal_signal(1000)

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          DataPipeline.prepare_data(signal,
            embed: true,
            embed_dimension: 5,
            embed_delay: 10
          )
        end)

      # Embedding should complete within 2 seconds
      assert time_us < 2_000_000
    end
  end
end

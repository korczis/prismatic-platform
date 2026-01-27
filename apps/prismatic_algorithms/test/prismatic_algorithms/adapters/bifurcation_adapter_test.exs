defmodule PrismaticAlgorithms.Adapters.BifurcationAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticAlgorithms.Adapters.BifurcationAdapter

  describe "preprocess_for_detection/2" do
    test "processes data with no options" do
      data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)

      assert {:ok, result} = BifurcationAdapter.preprocess_for_detection(data, [])
      assert Map.has_key?(result, :processed_data)
      assert Map.has_key?(result, :preprocessing_steps)
      assert result.preprocessing_steps == []
    end

    test "applies normalization" do
      data = Enum.map(1..100, fn x -> x * 1.0 end)

      assert {:ok, result} = BifurcationAdapter.preprocess_for_detection(data, normalization: :zscore)
      assert :normalization in result.preprocessing_steps
      assert result.normalization_stats != nil
      assert result.normalization_stats.method == :zscore
    end

    test "applies detrending" do
      # Linear trend data
      data = Enum.map(1..100, fn x -> x * 0.5 + :rand.uniform() * 0.1 end)

      assert {:ok, result} = BifurcationAdapter.preprocess_for_detection(data, detrend: true)
      assert :detrend in result.preprocessing_steps
    end

    test "applies embedding" do
      data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)

      assert {:ok, result} = BifurcationAdapter.preprocess_for_detection(
        data,
        embedding: [dimension: 3, delay: 2]
      )

      assert :embedding in result.preprocessing_steps
      assert result.embedding_params != nil
      assert result.embedding_params.dimension == 3
      assert result.embedding_params.delay == 2
    end

    test "returns error for empty data" do
      assert {:error, :empty_data} = BifurcationAdapter.preprocess_for_detection([], [])
    end

    test "returns error for non-numeric data" do
      assert {:error, :non_numeric_data} = BifurcationAdapter.preprocess_for_detection(
        ["a", "b", "c"],
        []
      )
    end

    test "applies full pipeline" do
      data = Enum.map(1..200, fn x -> x * 0.1 + :math.sin(x * 0.3) end)

      assert {:ok, result} = BifurcationAdapter.preprocess_for_detection(
        data,
        detrend: true,
        normalization: :zscore,
        embedding: [dimension: 3, delay: 5]
      )

      assert :detrend in result.preprocessing_steps
      assert :normalization in result.preprocessing_steps
      assert :embedding in result.preprocessing_steps
    end
  end

  describe "normalize_for_bifurcation/3" do
    test "normalizes with zscore method" do
      data = Nx.tensor([1.0, 2.0, 3.0, 4.0, 5.0])

      assert {:ok, result} = BifurcationAdapter.normalize_for_bifurcation(data, :zscore)
      assert Map.has_key?(result, :normalized)
      assert Map.has_key?(result, :stats)
      assert result.stats.method == :zscore
    end

    test "normalizes with minmax method" do
      data = Nx.tensor([0.0, 5.0, 10.0])

      assert {:ok, result} = BifurcationAdapter.normalize_for_bifurcation(data, :minmax)
      assert result.stats.method == :minmax

      # Check normalized values are in [0, 1]
      normalized_list = Nx.to_flat_list(result.normalized)
      assert Enum.all?(normalized_list, fn x -> x >= 0.0 and x <= 1.0 end)
    end

    test "normalizes with robust method" do
      data = Nx.tensor([1.0, 2.0, 3.0, 100.0])  # With outlier

      assert {:ok, result} = BifurcationAdapter.normalize_for_bifurcation(data, :robust)
      assert result.stats.method == :robust
    end

    test "handles list input" do
      data = [1.0, 2.0, 3.0, 4.0, 5.0]

      assert {:ok, result} = BifurcationAdapter.normalize_for_bifurcation(data, :zscore)
      assert %Nx.Tensor{} = result.normalized
    end
  end

  describe "create_embedding/4" do
    test "creates embedding with specified parameters" do
      series = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]

      assert {:ok, result} = BifurcationAdapter.create_embedding(series, 3, 1)
      assert Map.has_key?(result, :embedded)
      assert Map.has_key?(result, :params)
      assert result.params.dimension == 3
      assert result.params.delay == 1

      # Check embedded tensor shape
      {rows, cols} = Nx.shape(result.embedded)
      assert cols == 3
      assert rows == 8  # 10 - (3-1)*1
    end

    test "creates embedding with larger delay" do
      series = Enum.map(1..20, fn x -> x * 1.0 end)

      assert {:ok, result} = BifurcationAdapter.create_embedding(series, 3, 2)
      assert result.params.delay == 2

      # Check shape: 20 - (3-1)*2 = 16
      {rows, _cols} = Nx.shape(result.embedded)
      assert rows == 16
    end

    test "returns error for insufficient data" do
      series = [1.0, 2.0, 3.0]

      assert {:error, {:insufficient_data, _msg}} = BifurcationAdapter.create_embedding(series, 5, 2)
    end

    test "normalizes before embedding when requested" do
      series = Enum.map(1..20, fn x -> x * 10.0 end)

      assert {:ok, result} = BifurcationAdapter.create_embedding(series, 3, 1, normalize: true)
      assert result.params.dimension == 3
    end

    test "handles tensor input" do
      series = Nx.tensor([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0])

      assert {:ok, result} = BifurcationAdapter.create_embedding(series, 2, 1)
      assert result.params.dimension == 2
    end
  end

  describe "apply_reduction/2" do
    test "applies PCA reduction" do
      # Create 2D data
      data = Nx.tensor([
        [1.0, 2.0, 3.0],
        [4.0, 5.0, 6.0],
        [7.0, 8.0, 9.0],
        [10.0, 11.0, 12.0],
        [13.0, 14.0, 15.0]
      ])

      assert {:ok, result} = BifurcationAdapter.apply_reduction(data, method: :pca, components: 2)
      assert Map.has_key?(result, :reduced)
      assert Map.has_key?(result, :explained_variance)

      {_rows, cols} = Nx.shape(result.reduced)
      assert cols == 2
    end

    test "applies SVD reduction" do
      data = Nx.tensor([
        [1.0, 2.0, 3.0],
        [4.0, 5.0, 6.0],
        [7.0, 8.0, 9.0]
      ])

      assert {:ok, result} = BifurcationAdapter.apply_reduction(data, method: :svd, components: 2)
      assert Map.has_key?(result, :reduced)
    end

    test "returns error for unknown method" do
      data = Nx.tensor([[1.0, 2.0], [3.0, 4.0]])

      assert {:error, {:unknown_reduction_method, :unknown}} =
        BifurcationAdapter.apply_reduction(data, method: :unknown)
    end
  end

  describe "to_bifurcation_format/2" do
    test "converts to time series format" do
      prep_result = %{
        processed_data: Nx.tensor([1.0, 2.0, 3.0]),
        normalization_stats: nil,
        embedding_params: nil,
        reduction_stats: nil,
        original_shape: {3},
        preprocessing_steps: []
      }

      assert {:ok, result} = BifurcationAdapter.to_bifurcation_format(prep_result, :time_series)
      assert is_list(result)
    end

    test "converts to state space format" do
      prep_result = %{
        processed_data: Nx.tensor([[1.0, 2.0], [3.0, 4.0]]),
        normalization_stats: nil,
        embedding_params: nil,
        reduction_stats: nil,
        original_shape: {4},
        preprocessing_steps: [:embedding]
      }

      assert {:ok, result} = BifurcationAdapter.to_bifurcation_format(prep_result, :state_space)
      assert %Nx.Tensor{} = result
    end

    test "returns error for embedded format without embedding" do
      prep_result = %{
        processed_data: Nx.tensor([1.0, 2.0, 3.0]),
        normalization_stats: nil,
        embedding_params: nil,
        reduction_stats: nil,
        original_shape: {3},
        preprocessing_steps: []
      }

      assert {:error, :no_embedding_applied} =
        BifurcationAdapter.to_bifurcation_format(prep_result, :embedded)
    end
  end

  describe "create_pipeline/1 and apply_pipeline/2" do
    test "creates and applies pipeline" do
      pipeline = BifurcationAdapter.create_pipeline(
        normalization: :zscore,
        detrend: true
      )

      assert Map.has_key?(pipeline, :normalization)
      assert Map.has_key?(pipeline, :created_at)
      assert pipeline.normalization == :zscore

      data = Enum.map(1..100, fn x -> x * 0.1 end)
      assert {:ok, result} = BifurcationAdapter.apply_pipeline(data, pipeline)
      assert :normalization in result.preprocessing_steps
    end

    test "reuses pipeline across multiple datasets" do
      pipeline = BifurcationAdapter.create_pipeline(normalization: :minmax)

      data1 = Enum.map(1..50, fn x -> x * 1.0 end)
      data2 = Enum.map(1..50, fn x -> x * 2.0 end)

      assert {:ok, result1} = BifurcationAdapter.apply_pipeline(data1, pipeline)
      assert {:ok, result2} = BifurcationAdapter.apply_pipeline(data2, pipeline)

      assert result1.normalization_stats.method == :minmax
      assert result2.normalization_stats.method == :minmax
    end
  end

  describe "detect_with_preprocessing/3" do
    # Note: These tests require a mock detector since PrismaticBifurcation
    # may not be available in the test environment

    defmodule MockDetector do
      defstruct [:type]

      def detect(_detector, time_series, _opts) do
        {:ok, %{
          bifurcation_type: :none,
          confidence: 0.5,
          critical_parameter: nil,
          evidence: %{data_length: length(time_series)},
          detector_info: %{type: :mock},
          analysis_timestamp: DateTime.utc_now(),
          weak_signals: []
        }}
      end
    end

    test "runs detection with minimal preprocessing" do
      detector = %MockDetector{type: :test}
      data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)

      assert {:ok, result} = BifurcationAdapter.detect_with_preprocessing(
        detector,
        data,
        preprocessing: :minimal
      )

      assert Map.has_key?(result, :preprocessing)
      assert Map.has_key?(result, :detection)
      assert Map.has_key?(result, :pipeline_metadata)
    end

    test "runs detection with standard preprocessing" do
      detector = %MockDetector{type: :test}
      data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)

      assert {:ok, result} = BifurcationAdapter.detect_with_preprocessing(
        detector,
        data,
        preprocessing: :standard
      )

      assert result.pipeline_metadata.preprocessing_level == :standard
    end

    test "runs detection with no preprocessing" do
      detector = %MockDetector{type: :test}
      data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)

      assert {:ok, result} = BifurcationAdapter.detect_with_preprocessing(
        detector,
        data,
        preprocessing: :none
      )

      assert result.preprocessing.preprocessing_steps == []
    end
  end
end

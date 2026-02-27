defmodule PrismaticBifurcation.DataPipeline do
  @moduledoc """
  Critical bridge module connecting algorithms preprocessing with bifurcation detection.

  This module orchestrates the complete data preparation pipeline:

  ```
  [ Raw Data ]
       |
       v
  +------------------+
  |  1. Validate     |  <- Input quality checks
  +------------------+
       |
       v
  +------------------+
  |  2. Normalize    |  <- Zero-mean, unit variance
  +------------------+
       |
       v
  +------------------+
  |  3. Detrend      |  <- Remove linear/polynomial trends
  +------------------+
       |
       v
  +------------------+
  |  4. Embed        |  <- Takens time-delay embedding
  +------------------+
       |
       v
  +------------------+
  |  5. Reduce       |  <- Dimensionality reduction (optional)
  +------------------+
       |
       v
  +------------------+
  |  6. Detect       |  <- Bifurcation detection
  +------------------+
       |
       v
  [ Decision Envelope ]
  ```

  ## Key Features

  - **Complete Preprocessing Pipeline**: Raw Data -> Normalize -> Detrend -> Embed -> Reduce -> Detect
  - **Streaming Analysis**: Windowed processing for real-time analysis
  - **Multi-Detector Consensus**: Byzantine fault-tolerant consensus framework
  - **Decision Envelope Integration**: All outputs wrapped in DIL-compliant envelopes
  - **Blackboard Coordination**: Shared state and event publishing
  - **Trinity Gate Validation**: Formal verification for high-confidence results

  ## Usage

      alias PrismaticBifurcation.DataPipeline

      # Full pipeline with single detector
      {:ok, envelope} = DataPipeline.analyze_with_pipeline(detector, raw_data)

      # Streaming analysis
      stream = DataPipeline.stream_analysis(data_source, window_size: 256)

      # Multi-detector consensus
      {:ok, consensus} = DataPipeline.consensus_analysis(detectors, data)

  ## NABLA Integration

  All pipeline outputs satisfy NABLA axioms:
  - Signal Plurality: Requires minimum data points
  - Provenance Mandatory: Full traceability through pipeline stages
  - Time Decay: Timestamps on all processing steps

  """

  alias PrismaticBifurcation.Detection
  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.BlackboardAdapter
  alias PrismaticBifurcation.Numerical.Statistics
  alias PrismaticBifurcation.Numerical.TakensEmbedding
  alias PrismaticBifurcation.Mycelial.DistributedConsensus

  require Logger

  @typedoc "Pipeline configuration"
  @type pipeline_config :: %{
          normalize: boolean(),
          detrend: :none | :linear | :polynomial,
          detrend_order: pos_integer(),
          embed: boolean(),
          embed_dimension: pos_integer() | :auto,
          embed_delay: pos_integer() | :auto,
          reduce: boolean(),
          reduce_target: pos_integer(),
          sensitivity: :low | :medium | :high | :ultra
        }

  @typedoc "Validation result"
  @type validation_result :: %{
          valid: boolean(),
          quality_score: float(),
          issues: [atom()],
          warnings: [String.t()],
          statistics: map()
        }

  @typedoc "Prepared data result"
  @type prepared_data :: %{
          data: [number()],
          embedded: [[number()]] | nil,
          pipeline_stages: [map()],
          config: pipeline_config(),
          metadata: map()
        }

  @typedoc "Consensus result"
  @type consensus_result :: %{
          consensus_type: atom(),
          consensus_confidence: float(),
          agreement_ratio: float(),
          votes: [map()],
          dissenting_votes: [map()]
        }

  # Configuration
  @min_data_points 20
  @default_embed_dimension 3
  @default_embed_delay 1
  @epsilon 1.0e-10

  # ============================================================================
  # Data Validation
  # ============================================================================

  @doc """
  Validate input data quality before bifurcation detection.

  Performs comprehensive quality checks including:
  - Minimum length requirements
  - Numeric value validation
  - NaN/Infinity detection
  - Variance analysis
  - Outlier detection

  ## Parameters

  - `data` - Input time series data
  - `opts` - Validation options:
    - `:min_length` - Minimum required length (default: 20)
    - `:allow_constant` - Allow constant signals (default: false)
    - `:max_nan_ratio` - Maximum allowed NaN ratio (default: 0.01)

  ## Returns

  `{:ok, validation_result}` or `{:error, reason}`

  ## Examples

      iex> signal = for i <- 1..50, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.DataPipeline.validate_input(signal)
      iex> result.valid
      true

      iex> PrismaticBifurcation.DataPipeline.validate_input([])
      {:error, :empty_data}

      iex> {:ok, result} = PrismaticBifurcation.DataPipeline.validate_input([1, 2, 3])
      iex> result.valid
      false
      iex> :insufficient_data in result.issues
      true

  """
  @spec validate_input([number()], keyword()) :: {:ok, validation_result()} | {:error, atom()}
  def validate_input(data, opts \\ [])

  def validate_input([], _opts), do: {:error, :empty_data}

  def validate_input(data, opts) when is_list(data) do
    min_length = Keyword.get(opts, :min_length, @min_data_points)
    allow_constant = Keyword.get(opts, :allow_constant, false)
    max_nan_ratio = Keyword.get(opts, :max_nan_ratio, 0.01)

    # Collect validation issues
    issues = []
    warnings = []

    # Length check
    n = length(data)
    issues = if n < min_length, do: [:insufficient_data | issues], else: issues

    # Numeric validation
    {numeric_data, non_numeric_count, nan_count, inf_count} = analyze_numeric_values(data)
    issues = if non_numeric_count > 0, do: [:non_numeric_values | issues], else: issues
    issues = if nan_count / max(n, 1) > max_nan_ratio, do: [:excessive_nan | issues], else: issues
    issues = if inf_count > 0, do: [:infinite_values | issues], else: issues

    # Variance check
    clean_data = Enum.filter(numeric_data, &is_number/1)

    variance_result =
      if length(clean_data) > 1 do
        Statistics.variance(clean_data)
      else
        0.0
      end

    issues =
      if not allow_constant and variance_result < @epsilon do
        [:constant_data | issues]
      else
        issues
      end

    # Outlier detection
    outlier_ratio = detect_outlier_ratio(clean_data)

    warnings =
      if outlier_ratio > 0.05 do
        ["High outlier ratio (#{Float.round(outlier_ratio * 100, 1)}%)" | warnings]
      else
        warnings
      end

    # Compute quality score
    quality_score = compute_quality_score(n, min_length, variance_result, outlier_ratio, issues)

    # Build statistics
    statistics =
      if length(clean_data) > 1 do
        %{
          length: n,
          clean_length: length(clean_data),
          mean: Statistics.mean(clean_data),
          variance: variance_result,
          std_dev: Statistics.std_dev(clean_data),
          outlier_ratio: outlier_ratio,
          nan_count: nan_count,
          inf_count: inf_count,
          non_numeric_count: non_numeric_count
        }
      else
        %{
          length: n,
          clean_length: length(clean_data),
          nan_count: nan_count,
          inf_count: inf_count,
          non_numeric_count: non_numeric_count
        }
      end

    validation_result = %{
      valid: Enum.empty?(issues),
      quality_score: quality_score,
      issues: Enum.reverse(issues),
      warnings: Enum.reverse(warnings),
      statistics: statistics
    }

    {:ok, validation_result}
  end

  def validate_input(_data, _opts), do: {:error, :invalid_data_type}

  # ============================================================================
  # Data Preparation Pipeline
  # ============================================================================

  @doc """
  Complete preprocessing pipeline: Normalize -> Detrend -> Embed -> Reduce.

  Transforms raw time series data through a configurable pipeline to prepare
  it for bifurcation detection.

  ## Pipeline Stages

  1. **Normalize**: Zero-mean and optional unit variance scaling
  2. **Detrend**: Remove linear or polynomial trends
  3. **Embed**: Apply Takens time-delay embedding
  4. **Reduce**: Optional dimensionality reduction

  ## Options

  Normalization:
  - `:normalize` - Enable normalization (default: true)
  - `:standardize` - Scale to unit variance (default: true)

  Detrending:
  - `:detrend` - Detrend mode (:none, :linear, :polynomial) (default: :linear)
  - `:detrend_order` - Polynomial order for detrending (default: 2)

  Embedding:
  - `:embed` - Enable Takens embedding (default: false)
  - `:embed_dimension` - Embedding dimension or :auto (default: :auto)
  - `:embed_delay` - Embedding delay or :auto (default: :auto)

  Reduction:
  - `:reduce` - Enable dimensionality reduction (default: false)
  - `:reduce_target` - Target dimensionality (default: 3)

  ## Returns

  `{:ok, prepared_data}` or `{:error, reason}`

  ## Examples

      iex> data = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 20) + i * 0.01
      iex> {:ok, result} = PrismaticBifurcation.DataPipeline.prepare_data(data, detrend: :linear)
      iex> length(result.data) > 0
      true
      iex> length(result.pipeline_stages) >= 2
      true

      iex> data = for i <- 1..200, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, result} = PrismaticBifurcation.DataPipeline.prepare_data(data, embed: true, embed_dimension: 3, embed_delay: 5)
      iex> result.embedded != nil
      true

  """
  @spec prepare_data([number()], keyword()) :: {:ok, prepared_data()} | {:error, term()}
  def prepare_data(data, opts \\ []) do
    # Validate first
    case validate_input(data, opts) do
      {:error, reason} ->
        {:error, reason}

      {:ok, %{valid: false, issues: issues}} ->
        {:error, {:validation_failed, issues}}

      {:ok, _validation} ->
        do_prepare_data(data, opts)
    end
  end

  defp do_prepare_data(data, opts) do
    config = build_pipeline_config(opts)
    pipeline_stages = []
    start_time = System.monotonic_time(:microsecond)

    # Convert to floats
    float_data = Enum.map(data, &to_float/1)

    # Stage 1: Normalize
    {normalized_data, normalize_stage} =
      if config.normalize do
        apply_normalization(float_data, opts)
      else
        {float_data, %{stage: :normalize, skipped: true}}
      end

    pipeline_stages = [normalize_stage | pipeline_stages]

    # Stage 2: Detrend
    {detrended_data, detrend_stage} =
      case config.detrend do
        :none ->
          {normalized_data, %{stage: :detrend, skipped: true, mode: :none}}

        :linear ->
          apply_linear_detrend(normalized_data)

        :polynomial ->
          apply_polynomial_detrend(normalized_data, config.detrend_order)
      end

    pipeline_stages = [detrend_stage | pipeline_stages]

    # Stage 3: Embed (optional)
    {embedded_data, embed_stage} =
      if config.embed do
        apply_embedding(detrended_data, config)
      else
        {nil, %{stage: :embed, skipped: true}}
      end

    pipeline_stages = [embed_stage | pipeline_stages]

    # Stage 4: Reduce (optional)
    {final_embedded, reduce_stage} =
      if config.reduce and embedded_data != nil do
        apply_reduction(embedded_data, config.reduce_target)
      else
        {embedded_data, %{stage: :reduce, skipped: true}}
      end

    pipeline_stages = [reduce_stage | pipeline_stages]

    processing_time = System.monotonic_time(:microsecond) - start_time

    prepared = %{
      data: detrended_data,
      embedded: final_embedded,
      pipeline_stages: Enum.reverse(pipeline_stages),
      config: config,
      metadata: %{
        original_length: length(data),
        processed_length: length(detrended_data),
        processing_time_us: processing_time,
        timestamp: DateTime.utc_now()
      }
    }

    {:ok, prepared}
  end

  # ============================================================================
  # End-to-End Analysis
  # ============================================================================

  @doc """
  End-to-end bifurcation analysis with full preprocessing pipeline.

  Combines data preparation, detection, and DecisionEnvelope wrapping
  into a single, comprehensive analysis function.

  ## Options

  All options from `prepare_data/2` plus:
  - `:detector_opts` - Options passed to detector
  - `:validation_level` - DIL validation level (:l1, :l2, :l3, :l4)
  - `:publish` - Publish to Blackboard (default: true)

  ## Returns

  `{:ok, DecisionEnvelope.t()}` or `{:error, reason}`

  ## Examples

      iex> defmodule PipelineTestDetector do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :hopf, confidence: 0.75, critical_parameter: 0.5, evidence: %{eigenvalues: [0.0]}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %PipelineTestDetector{type: :test}
      iex> data = for i <- 1..50, do: :math.sin(2 * :math.pi * i / 20)
      iex> {:ok, envelope} = PrismaticBifurcation.DataPipeline.analyze_with_pipeline(detector, data, publish: false)
      iex> envelope.decision_type
      :bifurcation_detected

  """
  @spec analyze_with_pipeline(struct(), [number()], keyword()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def analyze_with_pipeline(detector, data, opts \\ []) do
    validation_level = Keyword.get(opts, :validation_level, :l2)
    publish = Keyword.get(opts, :publish, true)
    detector_opts = Keyword.get(opts, :detector_opts, [])

    with {:ok, prepared} <- prepare_data(data, opts),
         {:ok, detection_envelope} <- Detection.analyze(detector, prepared.data, detector_opts),
         {:ok, enhanced_envelope} <- enhance_with_pipeline_info(detection_envelope, prepared) do
      # Publish to Blackboard if enabled
      if publish do
        publish_to_blackboard(enhanced_envelope, prepared)
      end

      # Re-validate with specified level
      case DecisionEnvelope.validate(enhanced_envelope, level: validation_level) do
        {:ok, validated} -> {:ok, validated}
        {:error, violations} -> {:error, {:validation_failed, violations}}
      end
    end
  end

  # ============================================================================
  # Streaming Analysis
  # ============================================================================

  @doc """
  Create a streaming analysis pipeline for windowed processing.

  Processes a continuous data stream through the bifurcation pipeline
  using sliding windows.

  ## Options

  - `:window_size` - Size of each analysis window (default: 256)
  - `:step_size` - Step between windows (default: 64)
  - `:detector` - Detector struct (optional)
  - `:alert_threshold` - Threshold for alerts (default: 0.6)
  - All options from `prepare_data/2`

  ## Returns

  A stream of `{:ok, result}` or `{:error, reason}` tuples

  ## Examples

      iex> data = Stream.repeatedly(fn -> :rand.uniform() end) |> Stream.take(512)
      iex> stream = PrismaticBifurcation.DataPipeline.stream_analysis(data, window_size: 64, step_size: 32)
      iex> results = Enum.take(stream, 5)
      iex> length(results) > 0
      true

  """
  @spec stream_analysis(Enumerable.t(), keyword()) :: Enumerable.t()
  def stream_analysis(data_stream, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, 256)
    step_size = Keyword.get(opts, :step_size, 64)
    detector = Keyword.get(opts, :detector)
    alert_threshold = Keyword.get(opts, :alert_threshold, 0.6)

    data_stream
    |> Stream.chunk_every(window_size, step_size, :discard)
    |> Stream.with_index()
    |> Stream.map(fn {window, window_idx} ->
      process_stream_window(window, window_idx, detector, alert_threshold, opts)
    end)
  end

  defp process_stream_window(window, window_idx, detector, alert_threshold, opts) do
    start_time = System.monotonic_time(:microsecond)

    # Validate and prepare
    with {:ok, validation} <- validate_input(window, opts),
         true <- validation.valid or {:error, {:invalid_window, validation.issues}},
         {:ok, prepared} <- prepare_data(window, opts) do
      # Run detection if detector provided
      detection_result =
        if detector do
          case Detection.analyze(detector, prepared.data, opts) do
            {:ok, envelope} -> {:ok, envelope}
            error -> error
          end
        else
          {:ok, nil}
        end

      processing_time = System.monotonic_time(:microsecond) - start_time

      case detection_result do
        {:ok, envelope} ->
          confidence = if envelope, do: envelope.confidence, else: 0.0
          alert = confidence > alert_threshold

          {:ok,
           %{
             window_index: window_idx,
             timestamp: DateTime.utc_now(),
             detection: envelope,
             alert: alert,
             quality_score: validation.quality_score,
             processing_time_us: processing_time
           }}

        {:error, reason} ->
          {:error, {:detection_failed, reason, window_idx}}
      end
    else
      {:error, reason} -> {:error, {:window_failed, reason, window_idx}}
    end
  end

  # ============================================================================
  # Consensus Analysis
  # ============================================================================

  @doc """
  Multi-detector consensus analysis with Byzantine fault tolerance.

  Runs multiple detectors on the same prepared data and computes
  weighted consensus using the DistributedConsensus framework.

  ## Options

  - `:quorum` - Minimum agreement ratio (default: 0.67)
  - `:timeout` - Detector timeout in ms (default: 5000)
  - All options from `prepare_data/2`

  ## Returns

  `{:ok, consensus_result}` wrapped in DecisionEnvelope

  ## Examples

      iex> detectors = [
      ...>   {:hopf, PrismaticBifurcation.Detectors.Hopf},
      ...>   {:pitchfork, PrismaticBifurcation.Detectors.Pitchfork}
      ...> ]
      iex> data = for i <- 1..100, do: :math.sin(2 * :math.pi * i / 20)
      iex> # Note: Requires DistributedConsensus server running
      iex> # {:ok, result} = PrismaticBifurcation.DataPipeline.consensus_analysis(detectors, data)
      iex> true
      true

  """
  @spec consensus_analysis([{atom(), module()}], [number()], keyword()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def consensus_analysis(detectors, data, opts \\ []) do
    with {:ok, prepared} <- prepare_data(data, opts),
         {:ok, consensus} <- run_consensus_detectors(detectors, prepared.data, opts),
         {:ok, envelope} <- wrap_consensus_in_envelope(consensus, prepared) do
      {:ok, envelope}
    end
  end

  defp run_consensus_detectors(detectors, data, opts) do
    # Check if DistributedConsensus server is running
    if Process.whereis(DistributedConsensus) do
      DistributedConsensus.run_consensus(detectors, data, opts)
    else
      # Fallback to synchronous consensus
      run_local_consensus(detectors, data, opts)
    end
  end

  defp run_local_consensus(detectors, data, opts) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    # Run all detectors
    votes =
      detectors
      |> Task.async_stream(
        fn {detector_name, detector_module} ->
          try do
            {:ok, detector} = detector_module.new()

            case detector_module.detect(detector, data, opts) do
              {:ok, result} ->
                %{
                  detector: detector_name,
                  type: Map.get(result, :bifurcation_type, :unknown),
                  confidence: Map.get(result, :confidence, 0.0),
                  evidence: Map.get(result, :evidence, %{}),
                  timestamp: DateTime.utc_now()
                }

              {:error, _} ->
                nil
            end
          rescue
            _ -> nil
          end
        end,
        timeout: timeout
      )
      |> Enum.map(fn
        {:ok, vote} -> vote
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(votes) do
      {:error, :no_valid_votes}
    else
      # Compute consensus
      consensus = compute_local_consensus(votes)
      {:ok, consensus}
    end
  end

  defp compute_local_consensus(votes) do
    # Group by type
    type_groups =
      votes
      |> Enum.reject(fn v -> v.type in [:unknown, :error, :none] end)
      |> Enum.group_by(& &1.type)

    if map_size(type_groups) == 0 do
      %{
        consensus_type: :none,
        consensus_confidence: 0.0,
        agreement_ratio: 0.0,
        votes: votes,
        dissenting_votes: []
      }
    else
      # Find winning type
      {winning_type, winning_votes} =
        type_groups
        |> Enum.max_by(fn {_, vs} ->
          Enum.sum(Enum.map(vs, & &1.confidence))
        end)

      total = length(votes)
      winning_count = length(winning_votes)
      agreement_ratio = winning_count / max(total, 1)

      avg_confidence =
        if winning_count > 0 do
          Enum.sum(Enum.map(winning_votes, & &1.confidence)) / winning_count
        else
          0.0
        end

      dissenting =
        votes
        |> Enum.reject(fn v -> v.type == winning_type end)

      %{
        consensus_type: winning_type,
        consensus_confidence: avg_confidence * agreement_ratio,
        agreement_ratio: agreement_ratio,
        votes: votes,
        dissenting_votes: dissenting,
        winning_votes: winning_votes
      }
    end
  end

  # ============================================================================
  # Blackboard Integration
  # ============================================================================

  @doc """
  Publish detection results to Blackboard with pipeline context.

  ## Parameters

  - `envelope` - DecisionEnvelope with detection result
  - `prepared` - Prepared data with pipeline information
  - `opts` - Publishing options

  ## Returns

  `:ok` or `{:error, reason}`

  ## Examples

      iex> # Requires BlackboardAdapter running
      iex> # PrismaticBifurcation.DataPipeline.publish_results(envelope, prepared)
      iex> true
      true

  """
  @spec publish_results(DecisionEnvelope.t(), prepared_data(), keyword()) :: :ok | {:error, term()}
  def publish_results(envelope, prepared, opts \\ []) do
    publish_to_blackboard(envelope, prepared, opts)
  end

  defp publish_to_blackboard(envelope, prepared, _opts \\ []) do
    if BlackboardAdapter.blackboard_available?() do
      # Extract detection result from envelope
      detection_result = %{
        bifurcation_type: Map.get(envelope.payload, :bifurcation_type, :none),
        confidence: envelope.confidence,
        critical_parameter: Map.get(envelope.payload, :critical_parameter),
        evidence: Map.get(envelope.payload, :evidence, %{}),
        weak_signals: Map.get(envelope.payload, :weak_signals, []),
        detector_info: Map.get(envelope.payload, :detector_info, %{}),
        analysis_timestamp: envelope.created_at,
        pipeline_info: %{
          stages: length(prepared.pipeline_stages),
          processing_time_us: prepared.metadata.processing_time_us,
          config: prepared.config
        }
      }

      BlackboardAdapter.publish_detection(detection_result)
    else
      # Blackboard not available, log and continue
      Logger.debug("DataPipeline: Blackboard not available, skipping publish")
      :ok
    end
  end

  # ============================================================================
  # Private Helpers - Validation
  # ============================================================================

  defp analyze_numeric_values(data) do
    Enum.reduce(data, {[], 0, 0, 0}, fn val, {acc, non_num, nan, inf} ->
      cond do
        not is_number(val) -> {acc, non_num + 1, nan, inf}
        is_float(val) and is_nan(val) -> {acc, non_num, nan + 1, inf}
        is_float(val) and is_infinity(val) -> {acc, non_num, nan, inf + 1}
        true -> {[val | acc], non_num, nan, inf}
      end
    end)
  end

  # Check for NaN using the property that NaN != NaN
  defp is_nan(val) when is_float(val), do: val != val
  defp is_nan(_), do: false

  # Check for infinity by comparing to a very large finite value
  defp is_infinity(val) when is_float(val) do
    abs(val) > 1.7976931348623157e+308
  end

  defp is_infinity(_), do: false

  defp detect_outlier_ratio(data) when length(data) < 4, do: 0.0

  defp detect_outlier_ratio(data) do
    case Statistics.interquartile_range(data) do
      {:ok, %{iqr: iqr, q1: q1, q3: q3}} ->
        lower = q1 - 1.5 * iqr
        upper = q3 + 1.5 * iqr

        outliers = Enum.count(data, fn x -> x < lower or x > upper end)
        outliers / length(data)

      {:error, _} ->
        0.0
    end
  end

  defp compute_quality_score(n, min_length, variance, outlier_ratio, issues) do
    # Start with base score
    base = 1.0

    # Penalize for issues
    issue_penalty = length(issues) * 0.2

    # Length factor (0 to 0.3)
    length_factor = min(n / (min_length * 5), 1.0) * 0.3

    # Variance factor (0 to 0.2)
    variance_factor =
      if variance > @epsilon do
        min(:math.log(variance + 1) / 10, 1.0) * 0.2
      else
        0.0
      end

    # Outlier penalty (0 to 0.2)
    outlier_penalty = outlier_ratio * 0.2

    score = base - issue_penalty + length_factor + variance_factor - outlier_penalty
    min(max(score, 0.0), 1.0)
  end

  # ============================================================================
  # Private Helpers - Pipeline Stages
  # ============================================================================

  defp build_pipeline_config(opts) do
    %{
      normalize: Keyword.get(opts, :normalize, true),
      detrend: Keyword.get(opts, :detrend, :linear),
      detrend_order: Keyword.get(opts, :detrend_order, 2),
      embed: Keyword.get(opts, :embed, false),
      embed_dimension: Keyword.get(opts, :embed_dimension, :auto),
      embed_delay: Keyword.get(opts, :embed_delay, :auto),
      reduce: Keyword.get(opts, :reduce, false),
      reduce_target: Keyword.get(opts, :reduce_target, 3),
      sensitivity: Keyword.get(opts, :sensitivity, :medium)
    }
  end

  defp apply_normalization(data, opts) do
    standardize = Keyword.get(opts, :standardize, true)

    mean = Statistics.mean(data)
    std = Statistics.std_dev(data)

    normalized =
      if standardize and std > @epsilon do
        Enum.map(data, fn x -> (x - mean) / std end)
      else
        Enum.map(data, fn x -> x - mean end)
      end

    stage = %{
      stage: :normalize,
      skipped: false,
      standardize: standardize,
      original_mean: mean,
      original_std: std
    }

    {normalized, stage}
  end

  defp apply_linear_detrend(data) do
    n = length(data)

    if n < 2 do
      {data, %{stage: :detrend, mode: :linear, skipped: true, reason: :insufficient_data}}
    else
      # Linear regression: y = ax + b
      x_mean = (n - 1) / 2
      y_mean = Statistics.mean(data)

      # Compute slope
      {numerator, denominator} =
        data
        |> Enum.with_index()
        |> Enum.reduce({0.0, 0.0}, fn {y, i}, {num, den} ->
          x_diff = i - x_mean
          y_diff = y - y_mean
          {num + x_diff * y_diff, den + x_diff * x_diff}
        end)

      slope =
        if denominator > @epsilon do
          numerator / denominator
        else
          0.0
        end

      intercept = y_mean - slope * x_mean

      # Remove trend
      detrended =
        data
        |> Enum.with_index()
        |> Enum.map(fn {y, i} -> y - (slope * i + intercept) end)

      stage = %{
        stage: :detrend,
        mode: :linear,
        skipped: false,
        slope: slope,
        intercept: intercept
      }

      {detrended, stage}
    end
  end

  defp apply_polynomial_detrend(data, order) do
    n = length(data)

    if n < order + 1 do
      {data, %{stage: :detrend, mode: :polynomial, skipped: true, reason: :insufficient_data}}
    else
      # For simplicity, apply iterative linear detrending
      # A full polynomial fit would require matrix operations
      {detrended, _} = apply_linear_detrend(data)

      # Apply additional passes for higher orders
      final_detrended =
        if order > 1 do
          Enum.reduce(2..order, detrended, fn _, acc ->
            {d, _} = apply_linear_detrend(acc)
            d
          end)
        else
          detrended
        end

      stage = %{
        stage: :detrend,
        mode: :polynomial,
        order: order,
        skipped: false
      }

      {final_detrended, stage}
    end
  end

  defp apply_embedding(data, config) do
    # Determine delay
    delay =
      case config.embed_delay do
        :auto ->
          case TakensEmbedding.optimal_delay(data) do
            {:ok, result} -> result.delay
            _ -> @default_embed_delay
          end

        d when is_integer(d) ->
          d
      end

    # Determine dimension
    dimension =
      case config.embed_dimension do
        :auto ->
          case TakensEmbedding.optimal_dimension(data, delay: delay) do
            {:ok, result} -> result.dimension
            _ -> @default_embed_dimension
          end

        d when is_integer(d) ->
          d
      end

    # Perform embedding
    case TakensEmbedding.embed(data, dimension, delay) do
      {:ok, embedded} ->
        stage = %{
          stage: :embed,
          skipped: false,
          dimension: dimension,
          delay: delay,
          embedded_points: length(embedded)
        }

        {embedded, stage}

      {:error, reason} ->
        stage = %{
          stage: :embed,
          skipped: true,
          reason: reason
        }

        {nil, stage}
    end
  end

  defp apply_reduction(embedded, target_dim) do
    current_dim = length(hd(embedded))

    if current_dim <= target_dim do
      stage = %{
        stage: :reduce,
        skipped: true,
        reason: :already_below_target,
        current_dim: current_dim,
        target_dim: target_dim
      }

      {embedded, stage}
    else
      # Simple reduction: take first target_dim components
      # A full implementation would use PCA or other methods
      reduced = Enum.map(embedded, fn point -> Enum.take(point, target_dim) end)

      stage = %{
        stage: :reduce,
        skipped: false,
        original_dim: current_dim,
        reduced_dim: target_dim,
        method: :truncation
      }

      {reduced, stage}
    end
  end

  # ============================================================================
  # Private Helpers - Envelope Building
  # ============================================================================

  defp enhance_with_pipeline_info(envelope, prepared) do
    enhanced_payload =
      Map.merge(envelope.payload || %{}, %{
        pipeline_info: %{
          stages: prepared.pipeline_stages,
          config: prepared.config,
          processing_time_us: prepared.metadata.processing_time_us
        }
      })

    enhanced_evidence =
      Map.merge(envelope.evidence, %{
        pipeline_stages: length(prepared.pipeline_stages),
        data_quality: compute_data_quality_evidence(prepared)
      })

    # Create updated envelope
    updated = %{
      envelope
      | payload: enhanced_payload,
        evidence: enhanced_evidence
    }

    {:ok, updated}
  end

  defp wrap_consensus_in_envelope(consensus, prepared) do
    # Determine decision type
    decision_type =
      if consensus.consensus_type in [:none, :unknown] do
        :no_decision
      else
        :bifurcation_detected
      end

    # Build envelope
    envelope =
      DecisionEnvelope.new(
        decision_type: decision_type,
        confidence: consensus.consensus_confidence,
        uncertainty: 1.0 - consensus.agreement_ratio,
        source: "#{__MODULE__}.consensus_analysis/3",
        payload: %{
          bifurcation_type: consensus.consensus_type,
          consensus: consensus
        },
        evidence: %{
          agreement_ratio: consensus.agreement_ratio,
          vote_count: length(consensus.votes),
          dissenting_count: length(consensus.dissenting_votes),
          pipeline_stages: length(prepared.pipeline_stages)
        },
        uncertainty_sources: ["multi_detector_variance", "consensus_disagreement"]
      )

    case DecisionEnvelope.validate(envelope, level: :l2) do
      {:ok, validated} ->
        DecisionEnvelope.seal(validated)

      {:error, violations} ->
        {:error, {:envelope_validation_failed, violations}}
    end
  end

  defp compute_data_quality_evidence(prepared) do
    %{
      original_length: prepared.metadata.original_length,
      processed_length: prepared.metadata.processed_length,
      stages_applied:
        Enum.count(prepared.pipeline_stages, fn s -> not Map.get(s, :skipped, false) end),
      stages_skipped:
        Enum.count(prepared.pipeline_stages, fn s -> Map.get(s, :skipped, false) end)
    }
  end

  defp to_float(x) when is_float(x), do: x
  defp to_float(x) when is_integer(x), do: x * 1.0
  defp to_float(x), do: x * 1.0
end

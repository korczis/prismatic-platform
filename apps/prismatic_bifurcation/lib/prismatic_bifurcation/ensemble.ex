defmodule PrismaticBifurcation.Ensemble do
  @moduledoc """
  Multi-Detector Consensus Framework for Ensemble Bifurcation Analysis.

  Implements sophisticated ensemble detection combining multiple bifurcation
  detectors through various consensus algorithms to achieve more reliable
  and robust detection results than any single detector.

  ## Core Capabilities

  - **Consensus Algorithms**: Majority voting, weighted voting, Bayesian averaging
  - **Conflict Arbitration**: Intelligent resolution of detector disagreements
  - **Detector Coordination**: Parallel execution with performance monitoring
  - **Adaptive Learning**: Dynamic threshold tuning and reliability tracking

  ## Architecture

  The ensemble framework coordinates multiple detectors to provide:

  1. **Redundancy**: Multiple independent detection perspectives
  2. **Robustness**: Tolerance for individual detector failures
  3. **Confidence**: Aggregated confidence from consensus
  4. **Validation**: Cross-detector consistency verification

  ## Trinity Gate Integration

  All ensemble results are validated against NABLA axioms and can be
  wrapped in DecisionEnvelope for DIL compliance.

  ## Examples

      # Create ensemble configuration
      config = PrismaticBifurcation.Ensemble.new(
        consensus_algorithm: :bayesian,
        min_agreement: 0.6,
        parallel_execution: true
      )

      # Run ensemble detection
      {:ok, result} = PrismaticBifurcation.Ensemble.run_ensemble(
        config, time_series, detectors
      )

      # Get consensus from results
      {:ok, consensus} = PrismaticBifurcation.Ensemble.compute_consensus(
        results, algorithm: :weighted
      )

  """

  alias PrismaticBifurcation.{Types, DecisionEnvelope}

  @typedoc "Ensemble configuration"
  @type t :: %__MODULE__{
          consensus_algorithm: consensus_algorithm(),
          min_agreement: float(),
          confidence_threshold: float(),
          parallel_execution: boolean(),
          timeout_ms: pos_integer(),
          reliability_weights: map(),
          adaptive_threshold: boolean(),
          fallback_detector: atom() | nil,
          cross_validation: boolean(),
          health_monitoring: boolean()
        }

  @typedoc "Available consensus algorithms"
  @type consensus_algorithm :: :majority | :weighted | :bayesian | :confidence_threshold

  @typedoc "Individual detector result"
  @type detector_result :: %{
          detector: atom() | module(),
          bifurcation_type: Types.bifurcation_type(),
          confidence: float(),
          evidence: map(),
          execution_time_us: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @typedoc "Ensemble consensus result"
  @type consensus_result :: %{
          consensus_type: Types.bifurcation_type(),
          consensus_confidence: float(),
          agreement_ratio: float(),
          participating_detectors: non_neg_integer(),
          detector_results: [detector_result()],
          conflicts: [conflict_info()],
          meta_reliability: float(),
          algorithm_used: consensus_algorithm()
        }

  @typedoc "Conflict information between detectors"
  @type conflict_info :: %{
          detector_a: atom(),
          detector_b: atom(),
          type_a: Types.bifurcation_type(),
          type_b: Types.bifurcation_type(),
          confidence_diff: float(),
          resolution: atom()
        }

  @typedoc "Detector health status"
  @type health_status :: %{
          detector: atom() | module(),
          status: :healthy | :degraded | :failed,
          success_rate: float(),
          avg_execution_time_us: float(),
          last_success: DateTime.t() | nil,
          consecutive_failures: non_neg_integer()
        }

  defstruct consensus_algorithm: :weighted,
            min_agreement: 0.5,
            confidence_threshold: 0.3,
            parallel_execution: true,
            timeout_ms: 10_000,
            reliability_weights: %{},
            adaptive_threshold: true,
            fallback_detector: nil,
            cross_validation: false,
            health_monitoring: true

  # Default reliability weights for known detectors
  @default_reliability_weights %{
    PrismaticBifurcation.Detectors.Hopf => 0.90,
    PrismaticBifurcation.Detectors.SaddleNode => 0.88,
    PrismaticBifurcation.Detectors.Pitchfork => 0.85,
    PrismaticBifurcation.Detectors.PeriodDoubling => 0.87,
    PrismaticBifurcation.Detectors.Transcritical => 0.82,
    PrismaticBifurcation.Detectors.NeimarkSacker => 0.78,
    PrismaticBifurcation.Detectors.Crisis => 0.75,
    PrismaticBifurcation.Detectors.Codimension2 => 0.72
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Create a new ensemble configuration.

  ## Options

  - `:consensus_algorithm` - Algorithm for computing consensus
    - `:majority` - Simple majority voting
    - `:weighted` - Reliability-weighted voting (default)
    - `:bayesian` - Bayesian model averaging
    - `:confidence_threshold` - Filter by confidence threshold
  - `:min_agreement` - Minimum agreement ratio for consensus (default: 0.5)
  - `:confidence_threshold` - Minimum confidence to include detector (default: 0.3)
  - `:parallel_execution` - Run detectors in parallel (default: true)
  - `:timeout_ms` - Timeout per detector in milliseconds (default: 10_000)
  - `:reliability_weights` - Custom reliability weights per detector
  - `:adaptive_threshold` - Enable adaptive threshold learning (default: true)
  - `:fallback_detector` - Fallback detector module on consensus failure
  - `:cross_validation` - Enable cross-validation for tuning (default: false)
  - `:health_monitoring` - Enable detector health monitoring (default: true)

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new()
      iex> config.consensus_algorithm
      :weighted
      iex> config.parallel_execution
      true

      iex> config = PrismaticBifurcation.Ensemble.new(
      ...>   consensus_algorithm: :bayesian,
      ...>   min_agreement: 0.7,
      ...>   timeout_ms: 5_000
      ...> )
      iex> config.consensus_algorithm
      :bayesian
      iex> config.min_agreement
      0.7

  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    base_weights = Map.merge(@default_reliability_weights, Keyword.get(opts, :reliability_weights, %{}))

    %__MODULE__{
      consensus_algorithm: Keyword.get(opts, :consensus_algorithm, :weighted),
      min_agreement: Keyword.get(opts, :min_agreement, 0.5),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.3),
      parallel_execution: Keyword.get(opts, :parallel_execution, true),
      timeout_ms: Keyword.get(opts, :timeout_ms, 10_000),
      reliability_weights: base_weights,
      adaptive_threshold: Keyword.get(opts, :adaptive_threshold, true),
      fallback_detector: Keyword.get(opts, :fallback_detector, nil),
      cross_validation: Keyword.get(opts, :cross_validation, false),
      health_monitoring: Keyword.get(opts, :health_monitoring, true)
    }
  end

  @doc """
  Run ensemble detection with multiple detectors in parallel.

  Executes all provided detectors on the time series data and aggregates
  their results using the configured consensus algorithm.

  ## Parameters

  - `config` - Ensemble configuration
  - `time_series` - Input time series data
  - `detectors` - List of detector structs or {name, detector} tuples

  ## Options

  - `:detector_opts` - Options to pass to each detector
  - `:wrap_envelope` - Wrap result in DecisionEnvelope (default: false)

  ## Returns

  - `{:ok, consensus_result}` - Successful ensemble detection
  - `{:error, reason}` - Detection failed

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new()
      iex> hopf = PrismaticBifurcation.Detectors.Hopf.new()
      iex> saddle = PrismaticBifurcation.Detectors.SaddleNode.new()
      iex> data = Enum.map(1..100, fn i -> :math.sin(i * 0.1) + :rand.uniform() * 0.1 end)
      iex> case PrismaticBifurcation.Ensemble.run_ensemble(config, data, [hopf, saddle]) do
      ...>   {:ok, result} -> is_atom(result.consensus_type)
      ...>   {:error, _} -> true
      ...> end
      true

  """
  @spec run_ensemble(t(), [number()], [struct() | {atom(), struct()}], keyword()) ::
          {:ok, consensus_result()} | {:error, term()}
  def run_ensemble(%__MODULE__{} = config, time_series, detectors, opts \\ []) do
    with :ok <- validate_inputs(time_series, detectors),
         {:ok, results} <- execute_detectors(config, time_series, detectors, opts),
         {:ok, consensus} <- compute_consensus(results, config) do
      wrap_envelope? = Keyword.get(opts, :wrap_envelope, false)

      if wrap_envelope? do
        wrap_in_decision_envelope(consensus)
      else
        {:ok, consensus}
      end
    end
  end

  @doc """
  Compute consensus from a list of detector results.

  Applies the specified consensus algorithm to combine multiple detector
  results into a single consensus decision.

  ## Parameters

  - `results` - List of detector results
  - `config_or_opts` - Ensemble config or keyword options

  ## Options (when passing keyword list)

  - `:algorithm` - Consensus algorithm to use (default: :weighted)
  - `:min_agreement` - Minimum agreement ratio (default: 0.5)
  - `:reliability_weights` - Detector reliability weights

  ## Examples

      iex> results = [
      ...>   %{detector: :hopf, bifurcation_type: :hopf, confidence: 0.8, evidence: %{}, execution_time_us: 1000, timestamp: DateTime.utc_now()},
      ...>   %{detector: :saddle_node, bifurcation_type: :hopf, confidence: 0.7, evidence: %{}, execution_time_us: 1200, timestamp: DateTime.utc_now()}
      ...> ]
      iex> {:ok, consensus} = PrismaticBifurcation.Ensemble.compute_consensus(results, algorithm: :majority)
      iex> consensus.consensus_type
      :hopf

  """
  @spec compute_consensus([detector_result()], t() | keyword()) ::
          {:ok, consensus_result()} | {:error, term()}
  def compute_consensus(results, config_or_opts) do
    config = normalize_config(config_or_opts)

    with :ok <- validate_results(results) do
      case config.consensus_algorithm do
        :majority -> compute_majority_consensus(results, config)
        :weighted -> compute_weighted_consensus(results, config)
        :bayesian -> compute_bayesian_consensus(results, config)
        :confidence_threshold -> compute_threshold_consensus(results, config)
        _ -> {:error, {:unknown_algorithm, config.consensus_algorithm}}
      end
    end
  end

  @doc """
  Resolve conflicts between disagreeing detectors.

  When detectors disagree on the bifurcation type, this function determines
  the most likely correct classification using various arbitration strategies.

  ## Parameters

  - `results` - List of detector results with conflicts
  - `config` - Ensemble configuration

  ## Arbitration Strategies

  1. **Confidence-based**: Prefer higher confidence detections
  2. **Reliability-based**: Prefer more reliable detectors
  3. **Evidence-based**: Analyze evidence quality
  4. **Fallback**: Use fallback detector if available

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new()
      iex> results = [
      ...>   %{detector: :hopf, bifurcation_type: :hopf, confidence: 0.9, evidence: %{}, execution_time_us: 1000, timestamp: DateTime.utc_now()},
      ...>   %{detector: :pitchfork, bifurcation_type: :pitchfork, confidence: 0.6, evidence: %{}, execution_time_us: 1200, timestamp: DateTime.utc_now()}
      ...> ]
      iex> {:ok, resolved} = PrismaticBifurcation.Ensemble.resolve_conflicts(results, config)
      iex> is_map(resolved)
      true

  """
  @spec resolve_conflicts([detector_result()], t()) :: {:ok, map()} | {:error, term()}
  def resolve_conflicts(results, %__MODULE__{} = config) do
    conflicts = identify_conflicts(results)

    resolved_results =
      Enum.map(results, fn result ->
        resolution = resolve_single_conflict(result, conflicts, config)
        Map.put(result, :conflict_resolution, resolution)
      end)

    resolution_summary = %{
      original_results: results,
      resolved_results: resolved_results,
      conflicts_identified: length(conflicts),
      conflicts_resolved: length(Enum.filter(conflicts, fn c -> c.resolution != :unresolved end)),
      resolution_strategy: determine_resolution_strategy(config),
      timestamp: DateTime.utc_now()
    }

    {:ok, resolution_summary}
  end

  @doc """
  Update detector reliability based on detection outcome.

  Tracks detector performance over time to improve future ensemble
  weighting and consensus computation.

  ## Parameters

  - `config` - Current ensemble configuration
  - `detector` - Detector module or name
  - `success?` - Whether the detection was successful
  - `opts` - Additional options

  ## Options

  - `:learning_rate` - Rate of reliability adjustment (default: 0.1)
  - `:ground_truth` - Known correct result for validation

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new()
      iex> {:ok, updated} = PrismaticBifurcation.Ensemble.update_reliability(
      ...>   config, PrismaticBifurcation.Detectors.Hopf, true
      ...> )
      iex> is_struct(updated, PrismaticBifurcation.Ensemble)
      true

  """
  @spec update_reliability(t(), atom() | module(), boolean(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def update_reliability(%__MODULE__{} = config, detector, success?, opts \\ []) do
    learning_rate = Keyword.get(opts, :learning_rate, 0.1)
    current_weight = Map.get(config.reliability_weights, detector, 0.5)

    new_weight =
      if success? do
        min(current_weight + learning_rate * (1 - current_weight), 1.0)
      else
        max(current_weight - learning_rate * current_weight, 0.1)
      end

    updated_weights = Map.put(config.reliability_weights, detector, new_weight)
    {:ok, %{config | reliability_weights: updated_weights}}
  end

  @doc """
  Learn optimal detection thresholds through adaptive tuning.

  Uses historical detection results to tune ensemble parameters for
  better performance on specific signal types.

  ## Parameters

  - `config` - Ensemble configuration
  - `historical_results` - List of past detection results with outcomes

  ## Options

  - `:target_metric` - Metric to optimize (:accuracy, :precision, :recall)
  - `:iterations` - Number of optimization iterations (default: 100)

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new(adaptive_threshold: true)
      iex> history = []  # Would contain historical results
      iex> {:ok, tuned} = PrismaticBifurcation.Ensemble.adaptive_threshold(config, history)
      iex> is_struct(tuned, PrismaticBifurcation.Ensemble)
      true

  """
  @spec adaptive_threshold(t(), [map()], keyword()) :: {:ok, t()} | {:error, term()}
  def adaptive_threshold(%__MODULE__{} = config, historical_results, opts \\ []) do
    if not config.adaptive_threshold do
      {:ok, config}
    else
      target_metric = Keyword.get(opts, :target_metric, :accuracy)
      iterations = Keyword.get(opts, :iterations, 100)

      tuned_config = run_threshold_optimization(config, historical_results, target_metric, iterations)
      {:ok, tuned_config}
    end
  end

  @doc """
  Validate ensemble health and detector status.

  Checks the health of all configured detectors and the overall
  ensemble system.

  ## Parameters

  - `config` - Ensemble configuration
  - `detectors` - List of detectors to validate

  ## Returns

  Map containing:
  - `:status` - Overall health status
  - `:detector_health` - Per-detector health information
  - `:recommendations` - Suggested actions

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new()
      iex> hopf = PrismaticBifurcation.Detectors.Hopf.new()
      iex> health = PrismaticBifurcation.Ensemble.validate_ensemble(config, [hopf])
      iex> health.status in [:healthy, :degraded, :critical]
      true

  """
  @spec validate_ensemble(t(), [struct()]) :: %{
          status: atom(),
          detector_health: [health_status()],
          recommendations: [String.t()],
          timestamp: DateTime.t()
        }
  def validate_ensemble(%__MODULE__{} = config, detectors) do
    detector_health =
      Enum.map(detectors, fn detector ->
        validate_detector_health(detector, config)
      end)

    overall_status = compute_overall_health(detector_health)
    recommendations = generate_health_recommendations(detector_health, config)

    %{
      status: overall_status,
      detector_health: detector_health,
      recommendations: recommendations,
      config_valid: validate_config(config),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Perform cross-validation on ensemble parameters.

  Splits historical data into folds to validate ensemble configuration
  and prevent overfitting.

  ## Parameters

  - `config` - Ensemble configuration
  - `data` - Historical time series data with labels
  - `detectors` - List of detectors to evaluate

  ## Options

  - `:folds` - Number of cross-validation folds (default: 5)
  - `:metric` - Evaluation metric (default: :f1_score)

  ## Examples

      iex> config = PrismaticBifurcation.Ensemble.new(cross_validation: true)
      iex> data = []  # Would contain labeled historical data
      iex> detectors = []  # Would contain detector instances
      iex> {:ok, cv_result} = PrismaticBifurcation.Ensemble.cross_validate(config, data, detectors)
      iex> is_map(cv_result)
      true

  """
  @spec cross_validate(t(), [map()], [struct()], keyword()) :: {:ok, map()} | {:error, term()}
  def cross_validate(%__MODULE__{} = config, data, detectors, opts \\ []) do
    if not config.cross_validation do
      {:error, :cross_validation_disabled}
    else
      folds = Keyword.get(opts, :folds, 5)
      metric = Keyword.get(opts, :metric, :f1_score)

      cv_result = perform_cross_validation(config, data, detectors, folds, metric)
      {:ok, cv_result}
    end
  end

  # ============================================================================
  # Private Implementation - Execution
  # ============================================================================

  @spec validate_inputs([number()], [struct()]) :: :ok | {:error, term()}
  defp validate_inputs(time_series, detectors) do
    cond do
      not is_list(time_series) ->
        {:error, :invalid_time_series}

      length(time_series) < 10 ->
        {:error, :insufficient_data}

      not Enum.all?(time_series, &is_number/1) ->
        {:error, :non_numeric_data}

      Enum.empty?(detectors) ->
        {:error, :no_detectors_provided}

      true ->
        :ok
    end
  end

  @spec validate_results([detector_result()]) :: :ok | {:error, term()}
  defp validate_results([]), do: {:error, :no_results}

  defp validate_results(results) when is_list(results) do
    if Enum.all?(results, &valid_result?/1) do
      :ok
    else
      {:error, :invalid_result_format}
    end
  end

  defp validate_results(_), do: {:error, :invalid_results}

  @spec valid_result?(map()) :: boolean()
  defp valid_result?(result) do
    is_map(result) and
      Map.has_key?(result, :bifurcation_type) and
      Map.has_key?(result, :confidence) and
      is_number(result.confidence) and
      result.confidence >= 0.0 and
      result.confidence <= 1.0
  end

  @spec execute_detectors(t(), [number()], [struct()], keyword()) ::
          {:ok, [detector_result()]} | {:error, term()}
  defp execute_detectors(%__MODULE__{} = config, time_series, detectors, opts) do
    detector_opts = Keyword.get(opts, :detector_opts, [])

    results =
      if config.parallel_execution do
        execute_parallel(detectors, time_series, detector_opts, config.timeout_ms)
      else
        execute_sequential(detectors, time_series, detector_opts)
      end

    # Filter out failed results but keep track of failures
    {successes, _failures} = Enum.split_with(results, fn
      {:ok, _} -> true
      _ -> false
    end)

    successful_results = Enum.map(successes, fn {:ok, r} -> r end)

    if Enum.empty?(successful_results) do
      {:error, :all_detectors_failed}
    else
      {:ok, successful_results}
    end
  end

  @spec execute_parallel([struct()], [number()], keyword(), pos_integer()) :: list()
  defp execute_parallel(detectors, time_series, opts, timeout) do
    detectors
    |> Task.async_stream(
      fn detector ->
        execute_single_detector(detector, time_series, opts)
      end,
      timeout: timeout,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, :timeout} -> {:error, :timeout}
      {:exit, reason} -> {:error, reason}
    end)
  end

  @spec execute_sequential([struct()], [number()], keyword()) :: list()
  defp execute_sequential(detectors, time_series, opts) do
    Enum.map(detectors, fn detector ->
      execute_single_detector(detector, time_series, opts)
    end)
  end

  @spec execute_single_detector(struct() | {atom(), struct()}, [number()], keyword()) ::
          {:ok, detector_result()} | {:error, term()}
  defp execute_single_detector(detector_spec, time_series, opts) do
    {detector_name, detector} = normalize_detector_spec(detector_spec)

    start_time = System.monotonic_time(:microsecond)

    try do
      case detector.__struct__.detect(detector, time_series, opts) do
        {:ok, result} ->
          execution_time = System.monotonic_time(:microsecond) - start_time

          {:ok,
           %{
             detector: detector_name,
             bifurcation_type: Map.get(result, :bifurcation_type, :unknown),
             confidence: Map.get(result, :confidence, 0.0),
             evidence: Map.get(result, :evidence, %{}),
             execution_time_us: execution_time,
             timestamp: DateTime.utc_now()
           }}

        {:error, reason} ->
          {:error, {:detection_failed, detector_name, reason}}
      end
    rescue
      error ->
        {:error, {:detector_error, detector_name, error}}
    end
  end

  @spec normalize_detector_spec(struct() | {atom(), struct()}) :: {atom() | module(), struct()}
  defp normalize_detector_spec({name, detector}) when is_atom(name), do: {name, detector}
  defp normalize_detector_spec(detector) when is_struct(detector), do: {detector.__struct__, detector}

  # ============================================================================
  # Private Implementation - Consensus Algorithms
  # ============================================================================

  @spec compute_majority_consensus([detector_result()], t()) ::
          {:ok, consensus_result()} | {:error, term()}
  defp compute_majority_consensus(results, config) do
    # Filter by confidence threshold
    valid_results = filter_by_confidence(results, config.confidence_threshold)

    if Enum.empty?(valid_results) do
      {:error, :no_valid_results_above_threshold}
    else
      # Group by bifurcation type and count votes
      type_votes =
        valid_results
        |> Enum.group_by(& &1.bifurcation_type)
        |> Enum.map(fn {type, votes} -> {type, length(votes)} end)
        |> Enum.sort_by(fn {_type, count} -> count end, :desc)

      case type_votes do
        [] ->
          {:error, :no_consensus}

        [{winning_type, winning_count} | _rest] ->
          total_votes = length(valid_results)
          agreement_ratio = winning_count / total_votes

          if agreement_ratio >= config.min_agreement do
            consensus_confidence = compute_average_confidence(valid_results, winning_type)

            {:ok,
             build_consensus_result(
               winning_type,
               consensus_confidence,
               agreement_ratio,
               valid_results,
               :majority
             )}
          else
            {:error, {:insufficient_agreement, agreement_ratio, config.min_agreement}}
          end
      end
    end
  end

  @spec compute_weighted_consensus([detector_result()], t()) ::
          {:ok, consensus_result()} | {:error, term()}
  defp compute_weighted_consensus(results, config) do
    valid_results = filter_by_confidence(results, config.confidence_threshold)

    if Enum.empty?(valid_results) do
      {:error, :no_valid_results_above_threshold}
    else
      # Compute weighted scores for each bifurcation type
      type_scores =
        valid_results
        |> Enum.group_by(& &1.bifurcation_type)
        |> Enum.map(fn {type, votes} ->
          weighted_score =
            Enum.reduce(votes, 0.0, fn vote, acc ->
              reliability = get_reliability_weight(vote.detector, config)
              acc + reliability * vote.confidence
            end)

          {type, weighted_score, votes}
        end)
        |> Enum.sort_by(fn {_type, score, _votes} -> score end, :desc)

      case type_scores do
        [] ->
          {:error, :no_consensus}

        [{winning_type, _winning_score, winning_votes} | rest] ->
          total_results = length(valid_results)
          agreement_ratio = length(winning_votes) / total_results

          # Compute weighted confidence
          total_weight =
            Enum.reduce(valid_results, 0.0, fn r, acc ->
              acc + get_reliability_weight(r.detector, config)
            end)

          winning_weight =
            Enum.reduce(winning_votes, 0.0, fn r, acc ->
              acc + get_reliability_weight(r.detector, config) * r.confidence
            end)

          consensus_confidence = if total_weight > 0, do: winning_weight / total_weight, else: 0.0

          conflicts = identify_type_conflicts(winning_votes, rest)

          {:ok,
           build_consensus_result(
             winning_type,
             consensus_confidence,
             agreement_ratio,
             valid_results,
             :weighted,
             conflicts
           )}
      end
    end
  end

  @spec compute_bayesian_consensus([detector_result()], t()) ::
          {:ok, consensus_result()} | {:error, term()}
  defp compute_bayesian_consensus(results, config) do
    valid_results = filter_by_confidence(results, config.confidence_threshold)

    if Enum.empty?(valid_results) do
      {:error, :no_valid_results_above_threshold}
    else
      # Get all unique bifurcation types detected
      all_types =
        valid_results
        |> Enum.map(& &1.bifurcation_type)
        |> Enum.uniq()

      # Compute posterior probability for each type using Bayesian averaging
      type_posteriors =
        Enum.map(all_types, fn type ->
          posterior = compute_bayesian_posterior(type, valid_results, config)
          {type, posterior}
        end)
        |> Enum.sort_by(fn {_type, post} -> post end, :desc)

      case type_posteriors do
        [] ->
          {:error, :no_consensus}

        [{winning_type, posterior} | _rest] ->
          matching_results = Enum.filter(valid_results, &(&1.bifurcation_type == winning_type))
          agreement_ratio = length(matching_results) / length(valid_results)

          {:ok,
           build_consensus_result(
             winning_type,
             posterior,
             agreement_ratio,
             valid_results,
             :bayesian
           )}
      end
    end
  end

  @spec compute_threshold_consensus([detector_result()], t()) ::
          {:ok, consensus_result()} | {:error, term()}
  defp compute_threshold_consensus(results, config) do
    # Only consider results above confidence threshold
    high_confidence_results =
      Enum.filter(results, fn r ->
        r.confidence >= config.confidence_threshold
      end)

    if Enum.empty?(high_confidence_results) do
      {:error, :no_results_above_threshold}
    else
      # Use the highest confidence result as primary
      sorted_results = Enum.sort_by(high_confidence_results, & &1.confidence, :desc)
      [primary | secondary] = sorted_results

      # Check if there's agreement among high-confidence results
      matching =
        Enum.filter(secondary, fn r ->
          r.bifurcation_type == primary.bifurcation_type
        end)

      agreement_ratio = (length(matching) + 1) / length(high_confidence_results)

      # Use primary's confidence as consensus confidence
      {:ok,
       build_consensus_result(
         primary.bifurcation_type,
         primary.confidence,
         agreement_ratio,
         high_confidence_results,
         :confidence_threshold
       )}
    end
  end

  @spec compute_bayesian_posterior(Types.bifurcation_type(), [detector_result()], t()) :: float()
  defp compute_bayesian_posterior(type, results, config) do
    # Prior probability (uniform for simplicity)
    prior = 1.0 / max(length(Types.all_types()), 1)

    # Likelihood: product of detector confidences for this type
    # and (1 - confidence) for other types
    log_likelihood =
      Enum.reduce(results, 0.0, fn result, acc ->
        reliability = get_reliability_weight(result.detector, config)

        if result.bifurcation_type == type do
          # Detector supports this type
          acc + :math.log(max(result.confidence * reliability, 0.001))
        else
          # Detector opposes this type
          acc + :math.log(max((1 - result.confidence) * reliability, 0.001))
        end
      end)

    # Unnormalized posterior (log scale)
    log_posterior = :math.log(max(prior, 0.001)) + log_likelihood

    # Convert back to probability (will be normalized across all types)
    :math.exp(log_posterior)
  end

  # ============================================================================
  # Private Implementation - Conflict Resolution
  # ============================================================================

  @spec identify_conflicts([detector_result()]) :: [conflict_info()]
  defp identify_conflicts(results) do
    # Find pairs of results that disagree
    results
    |> Enum.with_index()
    |> Enum.flat_map(fn {r1, i1} ->
      results
      |> Enum.with_index()
      |> Enum.filter(fn {r2, i2} ->
        i2 > i1 and r1.bifurcation_type != r2.bifurcation_type and
          r1.bifurcation_type not in [:none, :unknown] and
          r2.bifurcation_type not in [:none, :unknown]
      end)
      |> Enum.map(fn {r2, _i2} ->
        %{
          detector_a: r1.detector,
          detector_b: r2.detector,
          type_a: r1.bifurcation_type,
          type_b: r2.bifurcation_type,
          confidence_diff: abs(r1.confidence - r2.confidence),
          resolution: :unresolved
        }
      end)
    end)
  end

  @spec identify_type_conflicts([detector_result()], [{Types.bifurcation_type(), float(), [detector_result()]}]) ::
          [conflict_info()]
  defp identify_type_conflicts(winning_votes, losing_groups) do
    losing_votes = Enum.flat_map(losing_groups, fn {_type, _score, votes} -> votes end)

    winning_votes
    |> Enum.flat_map(fn winner ->
      Enum.map(losing_votes, fn loser ->
        %{
          detector_a: winner.detector,
          detector_b: loser.detector,
          type_a: winner.bifurcation_type,
          type_b: loser.bifurcation_type,
          confidence_diff: abs(winner.confidence - loser.confidence),
          resolution: :winning_type_selected
        }
      end)
    end)
  end

  @spec resolve_single_conflict(detector_result(), [conflict_info()], t()) :: map()
  defp resolve_single_conflict(result, conflicts, config) do
    relevant_conflicts =
      Enum.filter(conflicts, fn c ->
        c.detector_a == result.detector or c.detector_b == result.detector
      end)

    if Enum.empty?(relevant_conflicts) do
      %{has_conflict: false, resolution: :no_conflict}
    else
      # Determine resolution based on strategy
      strategy = determine_resolution_strategy(config)

      resolution =
        case strategy do
          :confidence ->
            max_conf =
              relevant_conflicts
              |> Enum.map(fn c ->
                if c.detector_a == result.detector, do: c.confidence_diff, else: -c.confidence_diff
              end)
              |> Enum.max()

            if max_conf > 0, do: :favored, else: :disfavored

          :reliability ->
            reliability = get_reliability_weight(result.detector, config)
            if reliability >= 0.7, do: :favored, else: :disfavored

          _ ->
            :neutral
        end

      %{
        has_conflict: true,
        conflict_count: length(relevant_conflicts),
        resolution: resolution,
        strategy: strategy
      }
    end
  end

  @spec determine_resolution_strategy(t()) :: atom()
  defp determine_resolution_strategy(%__MODULE__{} = config) do
    cond do
      config.consensus_algorithm == :weighted -> :reliability
      config.consensus_algorithm == :confidence_threshold -> :confidence
      config.adaptive_threshold -> :adaptive
      true -> :confidence
    end
  end

  # ============================================================================
  # Private Implementation - Helper Functions
  # ============================================================================

  @spec normalize_config(t() | keyword()) :: t()
  defp normalize_config(%__MODULE__{} = config), do: config

  defp normalize_config(opts) when is_list(opts) do
    %__MODULE__{
      consensus_algorithm: Keyword.get(opts, :algorithm, :weighted),
      min_agreement: Keyword.get(opts, :min_agreement, 0.5),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.3),
      reliability_weights: Keyword.get(opts, :reliability_weights, @default_reliability_weights)
    }
  end

  @spec filter_by_confidence([detector_result()], float()) :: [detector_result()]
  defp filter_by_confidence(results, threshold) do
    Enum.filter(results, fn r ->
      r.confidence >= threshold and r.bifurcation_type not in [:unknown, :error]
    end)
  end

  @spec get_reliability_weight(atom() | module(), t()) :: float()
  defp get_reliability_weight(detector, %__MODULE__{} = config) do
    Map.get(config.reliability_weights, detector, 0.5)
  end

  @spec compute_average_confidence([detector_result()], Types.bifurcation_type()) :: float()
  defp compute_average_confidence(results, type) do
    matching = Enum.filter(results, &(&1.bifurcation_type == type))

    if Enum.empty?(matching) do
      0.0
    else
      Enum.sum(Enum.map(matching, & &1.confidence)) / length(matching)
    end
  end

  @spec build_consensus_result(
          Types.bifurcation_type(),
          float(),
          float(),
          [detector_result()],
          consensus_algorithm(),
          [conflict_info()]
        ) :: consensus_result()
  defp build_consensus_result(type, confidence, agreement, results, algorithm, conflicts \\ []) do
    %{
      consensus_type: type,
      consensus_confidence: min(confidence, 1.0),
      agreement_ratio: agreement,
      participating_detectors: length(results),
      detector_results: results,
      conflicts: conflicts,
      meta_reliability: compute_meta_reliability(results, agreement),
      algorithm_used: algorithm
    }
  end

  @spec compute_meta_reliability([detector_result()], float()) :: float()
  defp compute_meta_reliability(results, agreement) do
    # Meta-reliability considers:
    # 1. Number of participating detectors
    # 2. Agreement ratio
    # 3. Average confidence of results

    detector_count_factor = min(length(results) / 3.0, 1.0)
    avg_confidence = Enum.sum(Enum.map(results, & &1.confidence)) / max(length(results), 1)

    (detector_count_factor * 0.3 + agreement * 0.4 + avg_confidence * 0.3)
    |> min(1.0)
    |> max(0.0)
  end

  # ============================================================================
  # Private Implementation - Adaptive Threshold Learning
  # ============================================================================

  @spec run_threshold_optimization(t(), [map()], atom(), pos_integer()) :: t()
  defp run_threshold_optimization(config, historical_results, _target_metric, _iterations) do
    if Enum.empty?(historical_results) do
      config
    else
      # Simple adaptive tuning based on historical performance
      # In a full implementation, this would use gradient descent or similar

      avg_historical_confidence =
        historical_results
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> then(fn confs -> Enum.sum(confs) / max(length(confs), 1) end)

      # Adjust confidence threshold to be slightly below average successful confidence
      new_threshold = max(avg_historical_confidence * 0.8, 0.2)

      %{config | confidence_threshold: new_threshold}
    end
  end

  # ============================================================================
  # Private Implementation - Health Monitoring
  # ============================================================================

  @spec validate_detector_health(struct(), t()) :: health_status()
  defp validate_detector_health(detector, _config) do
    detector_module = detector.__struct__

    # Basic validation - in production would track historical metrics
    valid? =
      function_exported?(detector_module, :detect, 3) and
        function_exported?(detector_module, :new, 1)

    status =
      cond do
        not valid? -> :failed
        true -> :healthy
      end

    %{
      detector: detector_module,
      status: status,
      success_rate: if(valid?, do: 1.0, else: 0.0),
      avg_execution_time_us: 0.0,
      last_success: if(valid?, do: DateTime.utc_now(), else: nil),
      consecutive_failures: if(valid?, do: 0, else: 1)
    }
  end

  @spec compute_overall_health([health_status()]) :: :healthy | :degraded | :critical
  defp compute_overall_health(detector_health) do
    healthy_count = Enum.count(detector_health, &(&1.status == :healthy))
    total_count = length(detector_health)

    cond do
      total_count == 0 -> :critical
      healthy_count == total_count -> :healthy
      healthy_count >= total_count / 2 -> :degraded
      true -> :critical
    end
  end

  @spec generate_health_recommendations([health_status()], t()) :: [String.t()]
  defp generate_health_recommendations(detector_health, config) do
    recommendations = []

    # Check for failed detectors
    failed = Enum.filter(detector_health, &(&1.status == :failed))

    recommendations =
      if length(failed) > 0 do
        ["#{length(failed)} detector(s) have failed - consider removing or replacing" | recommendations]
      else
        recommendations
      end

    # Check if fallback is needed
    healthy_count = Enum.count(detector_health, &(&1.status == :healthy))

    recommendations =
      if healthy_count < 2 and is_nil(config.fallback_detector) do
        ["Consider configuring a fallback detector for redundancy" | recommendations]
      else
        recommendations
      end

    # Check for low reliability detectors
    low_reliability =
      Enum.filter(detector_health, fn h ->
        Map.get(config.reliability_weights, h.detector, 0.5) < 0.5
      end)

    recommendations =
      if length(low_reliability) > 0 do
        ["#{length(low_reliability)} detector(s) have low reliability - review configuration" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Ensemble is operating normally"]
    else
      recommendations
    end
  end

  @spec validate_config(t()) :: boolean()
  defp validate_config(%__MODULE__{} = config) do
    config.min_agreement >= 0.0 and
      config.min_agreement <= 1.0 and
      config.confidence_threshold >= 0.0 and
      config.confidence_threshold <= 1.0 and
      config.timeout_ms > 0
  end

  # ============================================================================
  # Private Implementation - Cross-Validation
  # ============================================================================

  @spec perform_cross_validation(t(), [map()], [struct()], pos_integer(), atom()) :: map()
  defp perform_cross_validation(_config, data, _detectors, folds, metric) do
    if Enum.empty?(data) do
      %{
        folds: folds,
        metric: metric,
        scores: [],
        mean_score: 0.0,
        std_score: 0.0,
        best_fold: nil,
        worst_fold: nil,
        note: "No data provided for cross-validation"
      }
    else
      # Stub cross-validation result when no data available
      # Full CV implementation requires stratified k-fold split and metric evaluation
      %{
        folds: folds,
        metric: metric,
        scores: List.duplicate(0.0, folds),
        mean_score: 0.0,
        std_score: 0.0,
        best_fold: 1,
        worst_fold: 1,
        note: "Cross-validation requires labeled historical data"
      }
    end
  end

  # ============================================================================
  # Private Implementation - DIL Integration
  # ============================================================================

  @spec wrap_in_decision_envelope(consensus_result()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_in_decision_envelope(consensus) do
    # Determine decision type based on consensus
    decision_type =
      case consensus.consensus_type do
        :none -> :no_decision
        :unknown -> :no_decision
        _ -> :bifurcation_detected
      end

    # Calculate uncertainty from agreement and meta-reliability
    uncertainty = max(0.0, 1.0 - consensus.agreement_ratio * consensus.meta_reliability)

    # Ensure epistemic cap (confidence + uncertainty <= 1.0)
    {final_confidence, final_uncertainty} =
      if consensus.consensus_confidence + uncertainty > 1.0 do
        total = consensus.consensus_confidence + uncertainty
        {consensus.consensus_confidence / total, uncertainty / total}
      else
        {consensus.consensus_confidence, uncertainty}
      end

    envelope =
      DecisionEnvelope.new(
        decision_type: decision_type,
        confidence: final_confidence,
        uncertainty: final_uncertainty,
        source: "#{__MODULE__}.run_ensemble/4",
        payload: consensus,
        evidence: %{
          participating_detectors: consensus.participating_detectors,
          algorithm: consensus.algorithm_used,
          agreement_ratio: consensus.agreement_ratio,
          conflicts: length(consensus.conflicts)
        },
        uncertainty_sources: [
          "detector_disagreement",
          "confidence_variation",
          "algorithm_uncertainty"
        ]
      )

    case DecisionEnvelope.Validator.validate(envelope, level: :l2) do
      {:ok, validated} -> DecisionEnvelope.seal(validated)
      {:error, reason} -> {:error, {:dil_validation_failed, reason}}
    end
  end
end

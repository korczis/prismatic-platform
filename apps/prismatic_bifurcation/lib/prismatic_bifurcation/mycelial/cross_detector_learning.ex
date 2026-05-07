defmodule PrismaticBifurcation.Mycelial.CrossDetectorLearning do
  @moduledoc """
  Cross-detector pattern learning through mycelial network propagation.

  Implements distributed consensus and adaptive threshold tuning based on
  historical accuracy across multiple bifurcation detectors.

  ## Mycelial Intelligence Features

  - **Cross-Detector Pattern Learning**: Shares successful detection patterns across detectors
  - **Distributed Consensus**: Multi-detector voting with weighted confidence
  - **Adaptive Threshold Tuning**: Dynamically adjusts thresholds based on accuracy
  - **Pattern Propagation**: Spreads successful patterns through mycelial connections

  ## Architecture

  The mycelial network connects all detector types:

  ```
        [Hopf] ---- [Pitchfork]
           |    X      |
      [Period   \    [Saddle
      Doubling]  \    Node]
           |      \    |
    [Neimark     [Transcritical]
     Sacker]          |
           \----[Cusp]---/
  ```

  Patterns that succeed in one detector can inform neighboring detectors
  through confidence-weighted propagation.

  ARCHER SUPREME: Legendary mycelial intelligence for bifurcation detection.
  """

  use GenServer
  require Logger

  # Future use for selector integration
  # alias PrismaticBifurcation.Mycelial.AdaptiveDetectorSelector

  @type detector_type :: :hopf | :pitchfork | :period_doubling | :neimark_sacker |
                         :transcritical | :cusp | :saddle_node | :bogdanov_takens

  @type detection_record :: %{
          detector: detector_type(),
          signal_hash: binary(),
          pattern_features: map(),
          result: map(),
          success: boolean(),
          confidence: float(),
          timestamp: DateTime.t()
        }

  @type consensus_result :: %{
          consensus_type: atom(),
          agreement_ratio: float(),
          weighted_confidence: float(),
          participating_detectors: [detector_type()],
          dissenting_detectors: [detector_type()]
        }

  defstruct [
    :pattern_database,
    :detector_accuracy,
    :threshold_history,
    :mycelial_connections,
    :consensus_weights,
    :learning_rate,
    :decay_rate
  ]

  # Mycelial network topology
  @mycelial_connections %{
    hopf: [:pitchfork, :period_doubling, :neimark_sacker],
    pitchfork: [:hopf, :saddle_node, :transcritical],
    period_doubling: [:hopf, :neimark_sacker],
    neimark_sacker: [:hopf, :period_doubling],
    transcritical: [:pitchfork, :saddle_node],
    cusp: [:saddle_node, :bogdanov_takens],
    saddle_node: [:pitchfork, :transcritical, :cusp],
    bogdanov_takens: [:cusp, :hopf]
  }

  # Initial threshold configurations
  @default_thresholds %{
    hopf: %{confidence: 0.6, eigenvalue_tolerance: 1.0e-8},
    pitchfork: %{confidence: 0.6, symmetry_tolerance: 0.1},
    period_doubling: %{confidence: 0.6, multiplier_tolerance: 1.0e-6},
    neimark_sacker: %{confidence: 0.6, unit_circle_tolerance: 1.0e-6},
    transcritical: %{confidence: 0.6, stability_threshold: 0.05},
    cusp: %{confidence: 0.7, codim2_threshold: 0.8},
    saddle_node: %{confidence: 0.6, zero_eigenvalue_tolerance: 1.0e-8},
    bogdanov_takens: %{confidence: 0.7, double_zero_tolerance: 1.0e-7}
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the cross-detector learning system.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a detection result for learning.
  """
  @spec record_detection(detector_type(), map(), map(), boolean()) :: :ok
  def record_detection(detector, signal_features, result, success?) do
    GenServer.cast(__MODULE__, {:record_detection, detector, signal_features, result, success?})
  end

  @doc """
  Get multi-detector consensus for a signal.
  """
  @spec get_consensus([{detector_type(), map()}]) :: {:ok, consensus_result()}
  def get_consensus(detector_results) do
    GenServer.call(__MODULE__, {:get_consensus, detector_results}, 5_000)
  end

  @doc """
  Get adaptive thresholds for a detector based on historical performance.
  """
  @spec get_adaptive_thresholds(detector_type()) :: {:ok, map()}
  def get_adaptive_thresholds(detector) do
    GenServer.call(__MODULE__, {:get_thresholds, detector}, 5_000)
  end

  @doc """
  Propagate a successful pattern through the mycelial network.
  """
  @spec propagate_pattern(detector_type(), map()) :: :ok
  def propagate_pattern(detector, pattern) do
    GenServer.cast(__MODULE__, {:propagate_pattern, detector, pattern})
  end

  @doc """
  Get similar patterns from the database for a given signal.
  """
  @spec find_similar_patterns(map(), keyword()) :: {:ok, [map()]}
  def find_similar_patterns(signal_features, opts \\ []) do
    GenServer.call(__MODULE__, {:find_similar, signal_features, opts}, 5_000)
  end

  @doc """
  Get current network statistics.
  """
  @spec get_network_stats() :: {:ok, map()}
  def get_network_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Reset learning state (for testing).
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %__MODULE__{
      pattern_database: %{},
      detector_accuracy: initialize_accuracy_tracking(),
      threshold_history: initialize_threshold_history(),
      mycelial_connections: @mycelial_connections,
      consensus_weights: initialize_consensus_weights(),
      learning_rate: Keyword.get(opts, :learning_rate, 0.1),
      decay_rate: Keyword.get(opts, :decay_rate, 0.01)
    }

    Logger.info("CrossDetectorLearning: Mycelial network initialized")
    {:ok, state}
  end

  @impl true
  def handle_cast({:record_detection, detector, signal_features, result, success?}, state) do
    record = %{
      detector: detector,
      signal_hash: compute_signal_hash(signal_features),
      pattern_features: signal_features,
      result: result,
      success: success?,
      confidence: Map.get(result, :confidence, 0.5),
      timestamp: DateTime.utc_now()
    }

    # Update pattern database
    updated_db = store_pattern(state.pattern_database, record)

    # Update detector accuracy
    updated_accuracy = update_accuracy(state.detector_accuracy, detector, success?)

    # Adapt thresholds based on result
    updated_thresholds =
      adapt_thresholds(state.threshold_history, detector, result, success?, state.learning_rate)

    # Update consensus weights based on accuracy
    updated_weights = update_consensus_weights(state.consensus_weights, updated_accuracy)

    new_state = %{
      state
      | pattern_database: updated_db,
        detector_accuracy: updated_accuracy,
        threshold_history: updated_thresholds,
        consensus_weights: updated_weights
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:propagate_pattern, source_detector, pattern}, state) do
    # Find connected detectors
    connected = Map.get(state.mycelial_connections, source_detector, [])

    # Propagate pattern to connected detectors with decay
    updated_db =
      Enum.reduce(connected, state.pattern_database, fn target_detector, db ->
        propagated_pattern = %{
          pattern
          | confidence: pattern.confidence * (1 - state.decay_rate),
            propagated_from: source_detector,
            propagation_depth: Map.get(pattern, :propagation_depth, 0) + 1
        }

        # Only propagate if depth < 3 to prevent infinite loops
        if propagated_pattern.propagation_depth < 3 do
          store_pattern(db, Map.put(propagated_pattern, :detector, target_detector))
        else
          db
        end
      end)

    {:noreply, %{state | pattern_database: updated_db}}
  end

  @impl true
  def handle_call({:get_consensus, detector_results}, _from, state) do
    consensus = compute_consensus(detector_results, state.consensus_weights)
    {:reply, {:ok, consensus}, state}
  end

  @impl true
  def handle_call({:get_thresholds, detector}, _from, state) do
    thresholds = get_current_thresholds(state.threshold_history, detector)
    {:reply, {:ok, thresholds}, state}
  end

  @impl true
  def handle_call({:find_similar, signal_features, opts}, _from, state) do
    similarity_threshold = Keyword.get(opts, :threshold, 0.7)
    max_results = Keyword.get(opts, :limit, 10)

    similar =
      state.pattern_database
      |> Enum.flat_map(fn {_key, patterns} -> patterns end)
      |> Enum.map(fn pattern ->
        similarity = compute_pattern_similarity(signal_features, pattern.pattern_features)
        {pattern, similarity}
      end)
      |> Enum.filter(fn {_, sim} -> sim >= similarity_threshold end)
      |> Enum.sort_by(fn {_, sim} -> sim end, :desc)
      |> Enum.take(max_results)
      |> Enum.map(fn {pattern, sim} -> Map.put(pattern, :similarity, sim) end)

    {:reply, {:ok, similar}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    total_patterns =
      state.pattern_database
      |> Enum.map(fn {_, patterns} -> length(patterns) end)
      |> Enum.sum()

    stats = %{
      total_patterns: total_patterns,
      patterns_by_detector: pattern_counts_by_detector(state.pattern_database),
      detector_accuracy: state.detector_accuracy,
      consensus_weights: state.consensus_weights,
      mycelial_connections: map_size(state.mycelial_connections),
      current_thresholds: get_all_current_thresholds(state.threshold_history)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:reset, _from, _state) do
    new_state = %__MODULE__{
      pattern_database: %{},
      detector_accuracy: initialize_accuracy_tracking(),
      threshold_history: initialize_threshold_history(),
      mycelial_connections: @mycelial_connections,
      consensus_weights: initialize_consensus_weights(),
      learning_rate: 0.1,
      decay_rate: 0.01
    }

    {:reply, :ok, new_state}
  end

  # ============================================================================
  # Private Functions - Initialization
  # ============================================================================

  defp initialize_accuracy_tracking do
    detectors = [
      :hopf,
      :pitchfork,
      :period_doubling,
      :neimark_sacker,
      :transcritical,
      :cusp,
      :saddle_node,
      :bogdanov_takens
    ]

    Enum.map(detectors, fn d ->
      {d, %{successes: 0, total: 0, accuracy: 0.5}}
    end)
    |> Enum.into(%{})
  end

  defp initialize_threshold_history do
    @default_thresholds
    |> Enum.map(fn {detector, thresholds} ->
      {detector,
       %{
         current: thresholds,
         history: [%{thresholds: thresholds, timestamp: DateTime.utc_now()}]
       }}
    end)
    |> Enum.into(%{})
  end

  defp initialize_consensus_weights do
    # Initial equal weights
    detectors = [
      :hopf,
      :pitchfork,
      :period_doubling,
      :neimark_sacker,
      :transcritical,
      :cusp,
      :saddle_node,
      :bogdanov_takens
    ]

    Enum.map(detectors, fn d -> {d, 1.0} end) |> Enum.into(%{})
  end

  # ============================================================================
  # Private Functions - Pattern Storage
  # ============================================================================

  defp store_pattern(database, record) do
    key = record.signal_hash

    existing = Map.get(database, key, [])
    # Keep last 100 patterns per hash to limit memory
    updated = [record | existing] |> Enum.take(100)

    Map.put(database, key, updated)
  end

  defp compute_signal_hash(features) do
    features
    |> :erlang.term_to_binary()
    |> :crypto.hash(:sha256)
    |> Base.encode16()
    |> String.slice(0, 16)
  end

  defp pattern_counts_by_detector(database) do
    database
    |> Enum.flat_map(fn {_, patterns} -> patterns end)
    |> Enum.group_by(& &1.detector)
    |> Enum.map(fn {detector, patterns} -> {detector, length(patterns)} end)
    |> Enum.into(%{})
  end

  # ============================================================================
  # Private Functions - Accuracy Tracking
  # ============================================================================

  defp update_accuracy(accuracy_map, detector, success?) do
    current = Map.get(accuracy_map, detector, %{successes: 0, total: 0, accuracy: 0.5})

    new_successes = if success?, do: current.successes + 1, else: current.successes
    new_total = current.total + 1
    new_accuracy = new_successes / new_total

    Map.put(accuracy_map, detector, %{
      successes: new_successes,
      total: new_total,
      accuracy: new_accuracy
    })
  end

  # ============================================================================
  # Private Functions - Threshold Adaptation
  # ============================================================================

  defp adapt_thresholds(threshold_history, detector, result, success?, learning_rate) do
    detector_history = Map.get(threshold_history, detector)

    if is_nil(detector_history) do
      threshold_history
    else
      current = detector_history.current

      # Adapt confidence threshold based on success
      new_confidence =
        if success? do
          # Lower threshold slightly if successful (allows more detections)
          max(0.3, current.confidence - learning_rate * 0.1)
        else
          # Raise threshold if unsuccessful (reduces false positives)
          min(0.9, current.confidence + learning_rate * 0.1)
        end

      # Adapt tolerance based on detection confidence
      detection_confidence = Map.get(result, :confidence, 0.5)

      tolerance_multiplier =
        if detection_confidence > 0.8 and success? do
          # High confidence success - can tighten tolerance
          0.95
        else
          # Otherwise keep or loosen
          1.0 + learning_rate * 0.05
        end

      new_thresholds =
        current
        |> Map.put(:confidence, new_confidence)
        |> maybe_adapt_tolerance(tolerance_multiplier)

      updated_history = %{
        current: new_thresholds,
        history:
          [%{thresholds: new_thresholds, timestamp: DateTime.utc_now()} | detector_history.history]
          |> Enum.take(100)
      }

      Map.put(threshold_history, detector, updated_history)
    end
  end

  defp maybe_adapt_tolerance(thresholds, multiplier) do
    tolerance_keys = [:eigenvalue_tolerance, :symmetry_tolerance, :multiplier_tolerance,
                      :unit_circle_tolerance, :stability_threshold, :codim2_threshold,
                      :zero_eigenvalue_tolerance, :double_zero_tolerance]

    Enum.reduce(tolerance_keys, thresholds, fn key, acc ->
      if Map.has_key?(acc, key) do
        new_val = Map.get(acc, key) * multiplier
        # Clamp to reasonable bounds
        clamped = max(1.0e-12, min(1.0, new_val))
        Map.put(acc, key, clamped)
      else
        acc
      end
    end)
  end

  defp get_current_thresholds(threshold_history, detector) do
    case Map.get(threshold_history, detector) do
      nil -> Map.get(@default_thresholds, detector, %{confidence: 0.6})
      %{current: current} -> current
    end
  end

  defp get_all_current_thresholds(threshold_history) do
    threshold_history
    |> Enum.map(fn {detector, %{current: current}} -> {detector, current} end)
    |> Enum.into(%{})
  end

  # ============================================================================
  # Private Functions - Consensus Computation
  # ============================================================================

  defp update_consensus_weights(weights, accuracy_map) do
    # Update weights based on accuracy (successful detectors get higher weight)
    accuracy_map
    |> Enum.map(fn {detector, %{accuracy: acc}} ->
      # Weight between 0.5 and 2.0 based on accuracy
      weight = 0.5 + acc * 1.5
      {detector, weight}
    end)
    |> Enum.into(weights)
  end

  defp compute_consensus(detector_results, consensus_weights) do
    # Group by detected type
    type_groups =
      detector_results
      |> Enum.group_by(fn {_detector, result} ->
        Map.get(result, :bifurcation_type, :unknown)
      end)

    # Compute weighted votes for each type
    type_scores =
      type_groups
      |> Enum.map(fn {type, results} ->
        weighted_score =
          Enum.reduce(results, 0.0, fn {detector, result}, acc ->
            weight = Map.get(consensus_weights, detector, 1.0)
            confidence = Map.get(result, :confidence, 0.5)
            acc + weight * confidence
          end)

        {type, weighted_score, results}
      end)
      |> Enum.sort_by(fn {_, score, _} -> score end, :desc)

    # Select consensus type
    case type_scores do
      [] ->
        %{
          consensus_type: :unknown,
          agreement_ratio: 0.0,
          weighted_confidence: 0.0,
          participating_detectors: [],
          dissenting_detectors: []
        }

      [{consensus_type, weighted_score, agreeing_results} | dissenting] ->
        total_weight =
          Enum.reduce(detector_results, 0.0, fn {detector, _}, acc ->
            acc + Map.get(consensus_weights, detector, 1.0)
          end)

        agreement_ratio = if total_weight > 0, do: weighted_score / total_weight, else: 0.0

        participating =
          agreeing_results
          |> Enum.map(fn {detector, _} -> detector end)

        dissenting_detectors =
          dissenting
          |> Enum.flat_map(fn {_, _, results} ->
            Enum.map(results, fn {detector, _} -> detector end)
          end)

        %{
          consensus_type: consensus_type,
          agreement_ratio: agreement_ratio,
          weighted_confidence: weighted_score / max(length(detector_results), 1),
          participating_detectors: participating,
          dissenting_detectors: dissenting_detectors
        }
    end
  end

  # ============================================================================
  # Private Functions - Pattern Similarity
  # ============================================================================

  defp compute_pattern_similarity(features1, features2) do
    # Compute similarity based on numerical features
    variance_sim = compute_numerical_similarity(
      Map.get(features1, :variance, 0.0),
      Map.get(features2, :variance, 0.0)
    )

    complexity_sim = compute_numerical_similarity(
      Map.get(features1, :complexity, 0.0),
      Map.get(features2, :complexity, 0.0)
    )

    trend_sim = if Map.get(features1, :trend) == Map.get(features2, :trend), do: 1.0, else: 0.0

    noise_sim = compute_numerical_similarity(
      Map.get(features1, :noise_level, 0.0),
      Map.get(features2, :noise_level, 0.0)
    )

    # Weighted average
    variance_sim * 0.3 + complexity_sim * 0.3 + trend_sim * 0.2 + noise_sim * 0.2
  end

  defp compute_numerical_similarity(v1, v2) do
    diff = abs(v1 - v2)
    max_val = max(abs(v1), abs(v2))

    if max_val < 1.0e-10 do
      1.0
    else
      1.0 - min(diff / max_val, 1.0)
    end
  end
end

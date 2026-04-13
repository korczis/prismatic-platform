defmodule PrismaticDd.Decision.CalibrationLoop do
  @moduledoc """
  Calibration feedback loop for the Decision Engine runtime.

  Closes the prediction-outcome loop by:
  1. Recording predictions from RuntimePipeline outputs
  2. Recording real-world outcomes when they arrive
  3. Computing calibration metrics (Brier score, ECE, health)
  4. Generating weight adaptation signals
  5. Detecting calibration drift

  ## Architecture

  This is a pure functional module operating on an explicit `calibration_state` map.
  State persistence is the caller's responsibility (ETS, database, or file).

  ## Calibration Metrics

  - **Brier Score**: Mean squared error of probability predictions.
    BS = (1/N) * sum((confidence_i - outcome_i)^2). Perfect=0.0, random=0.25.

  - **Expected Calibration Error**: Weighted average of per-bucket |confidence - accuracy|.
    ECE = sum(|bucket_count/total| * |avg_confidence - observed_accuracy|).

  - **Overconfidence Detection**: When mean predicted confidence > mean observed accuracy
    by more than 0.15, the system is overconfident.

  - **Drift Detection**: When the Brier score of the last N predictions differs from
    the historical Brier score by more than 0.05.
  """

  alias PrismaticDd.Core.Calibrator
  alias PrismaticDd.Decision.{OutcomeProcessor, WeightUpdater}

  @type calibration_state :: %{
          predictions: %{String.t() => prediction_record()},
          outcomes: [outcome_record()],
          calibration_events: [map()],
          weights: WeightUpdater.weight_map(),
          weight_history: [%{weights: map(), changed_at: DateTime.t(), reason: String.t()}],
          created_at: DateTime.t()
        }

  @type prediction_record :: %{
          case_id: String.t(),
          confidence: float(),
          verdict: String.t(),
          risk_level: String.t(),
          overall_score: integer(),
          epistemic_uncertainty: float(),
          recorded_at: DateTime.t()
        }

  @type outcome_record :: %{
          case_id: String.t(),
          correctness: String.t(),
          actual_outcome: String.t(),
          recommended_confidence: float(),
          recommended_verdict: String.t(),
          recorded_at: DateTime.t()
        }

  @type calibration_report :: %{
          brier_score: float(),
          calibration_stats: map(),
          calibrator_health: :healthy | {:needs_attention, [String.t()]},
          overconfidence: boolean(),
          drift_detected: boolean(),
          drift_magnitude: float(),
          sample_size: non_neg_integer(),
          weight_recommendation: :no_change | {:recommend, map()},
          computed_at: DateTime.t()
        }

  @default_min_samples 5
  @default_drift_window 10
  @default_learning_rate 0.10
  @overconfidence_threshold 0.15
  @drift_threshold 0.05
  @engine_version "calibration_loop_v1"

  @doc """
  Creates a fresh calibration state.

  ## Options

    * `:weights` - Initial scoring weights. Defaults to `WeightUpdater.default_weights/0`.

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> state.predictions
      %{}

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> state.weights
      %{legal: 0.30, financial: 0.25, integrity: 0.25, evidence: 0.20}

      iex> custom = %{legal: 0.4, financial: 0.2, integrity: 0.2, evidence: 0.2}
      iex> state = PrismaticDd.Decision.CalibrationLoop.new(weights: custom)
      iex> state.weights.legal
      0.4

  """
  @spec new(keyword()) :: calibration_state()
  def new(opts \\ []) do
    weights = Keyword.get(opts, :weights, WeightUpdater.default_weights())

    %{
      predictions: %{},
      outcomes: [],
      calibration_events: [],
      weights: weights,
      weight_history: [],
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Records a prediction from a RuntimePipeline output.

  Extracts the recommendation confidence, verdict, risk level, overall score,
  and epistemic uncertainty from the pipeline output map and stores them
  keyed by `case_id`.

  ## Parameters

    * `state` - The current calibration state
    * `case_id` - Unique identifier for the DD case
    * `pipeline_output` - Map from RuntimePipeline with `:recommendation`, `:scorecard`,
      and `:uncertainty` keys

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> output = %{
      ...>   recommendation: %{confidence: 0.85, verdict: "proceed", risk_level: "low"},
      ...>   scorecard: %{overall_score: 78},
      ...>   uncertainty: %{epistemic: 0.12}
      ...> }
      iex> updated = PrismaticDd.Decision.CalibrationLoop.record_prediction(state, "case-1", output)
      iex> Map.has_key?(updated.predictions, "case-1")
      true

  """
  @spec record_prediction(calibration_state(), String.t(), map()) :: calibration_state()
  def record_prediction(state, case_id, pipeline_output) when is_binary(case_id) do
    recommendation = Map.get(pipeline_output, :recommendation, %{})
    scorecard = Map.get(pipeline_output, :scorecard, %{})
    uncertainty = Map.get(pipeline_output, :uncertainty, %{})

    record = %{
      case_id: case_id,
      confidence: Map.get(recommendation, :confidence, 0.5),
      verdict: Map.get(recommendation, :verdict, "unknown"),
      risk_level: Map.get(recommendation, :risk_level, "unknown"),
      overall_score: Map.get(scorecard, :overall_score, 0),
      epistemic_uncertainty: Map.get(uncertainty, :epistemic, 0.0),
      recorded_at: DateTime.utc_now()
    }

    put_in(state, [:predictions, case_id], record)
  end

  @doc """
  Records a real-world outcome for a previously predicted case.

  Looks up the prediction for the given `case_id`, builds an outcome record
  combining the prediction's confidence with the outcome data, appends it
  to the outcomes list, and creates a calibration event via
  `Calibrator.compute_event/3`.

  ## Parameters

    * `state` - The current calibration state
    * `case_id` - The case identifier (must have a prior prediction)
    * `outcome_data` - Map with `:correctness` (`"correct"`, `"incorrect"`,
      `"partially_correct"`) and `:actual_outcome` (`"positive"`, `"negative"`, `"mixed"`)

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> output = %{recommendation: %{confidence: 0.8, verdict: "proceed", risk_level: "low"}, scorecard: %{overall_score: 70}, uncertainty: %{epistemic: 0.1}}
      iex> state = PrismaticDd.Decision.CalibrationLoop.record_prediction(state, "c1", output)
      iex> {:ok, updated} = PrismaticDd.Decision.CalibrationLoop.record_outcome(state, "c1", %{correctness: "correct", actual_outcome: "positive"})
      iex> length(updated.outcomes)
      1

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> PrismaticDd.Decision.CalibrationLoop.record_outcome(state, "missing", %{correctness: "correct", actual_outcome: "positive"})
      {:error, :prediction_not_found}

  """
  @spec record_outcome(calibration_state(), String.t(), map()) ::
          {:ok, calibration_state()} | {:error, :prediction_not_found}
  def record_outcome(state, case_id, outcome_data) when is_binary(case_id) do
    case Map.fetch(state.predictions, case_id) do
      {:ok, prediction} ->
        correctness = Map.get(outcome_data, :correctness, "unknown")
        actual_outcome = Map.get(outcome_data, :actual_outcome, "unknown")

        outcome = %{
          case_id: case_id,
          correctness: correctness,
          actual_outcome: actual_outcome,
          recommended_confidence: prediction.confidence,
          recommended_verdict: prediction.verdict,
          recorded_at: DateTime.utc_now()
        }

        observed_success = correctness_to_score(correctness)

        calibration_event =
          Calibrator.compute_event(prediction.confidence, observed_success, @engine_version)

        updated =
          state
          |> Map.update!(:outcomes, fn outcomes -> outcomes ++ [outcome] end)
          |> Map.update!(:calibration_events, fn events -> events ++ [calibration_event] end)

        {:ok, updated}

      :error ->
        {:error, :prediction_not_found}
    end
  end

  @doc """
  Runs a calibration cycle, computing metrics and generating a report.

  Requires a minimum number of recorded outcomes before producing results.

  ## Options

    * `:min_samples` - Minimum outcomes required (default: #{@default_min_samples})
    * `:drift_window` - Number of recent outcomes for drift detection (default: #{@default_drift_window})

  ## Returns

    * `{:ok, calibration_report, calibration_state}` on success
    * `{:error, :insufficient_data}` if fewer than `:min_samples` outcomes exist

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> PrismaticDd.Decision.CalibrationLoop.calibrate(state)
      {:error, :insufficient_data}

  """
  @spec calibrate(calibration_state(), keyword()) ::
          {:ok, calibration_report(), calibration_state()} | {:error, :insufficient_data}
  def calibrate(state, opts \\ []) do
    min_samples = Keyword.get(opts, :min_samples, @default_min_samples)
    drift_window = Keyword.get(opts, :drift_window, @default_drift_window)

    sample_size = length(state.outcomes)

    if sample_size < min_samples do
      {:error, :insufficient_data}
    else
      brier = OutcomeProcessor.brier_score(state.outcomes)
      cal_stats = OutcomeProcessor.calibration_stats(state.outcomes)
      health = Calibrator.health_check(state.calibration_events)
      overconfidence = detect_overconfidence(state.outcomes)
      {drift_detected, drift_magnitude} = detect_drift(state.outcomes, drift_window)
      weight_rec = Calibrator.recommend_weight_adjustment(state.calibration_events)

      report = %{
        brier_score: brier,
        calibration_stats: cal_stats,
        calibrator_health: health,
        overconfidence: overconfidence,
        drift_detected: drift_detected,
        drift_magnitude: drift_magnitude,
        sample_size: sample_size,
        weight_recommendation: weight_rec,
        computed_at: DateTime.utc_now()
      }

      {:ok, report, state}
    end
  end

  @doc """
  Applies weight adaptation from improvement signals.

  Delegates to `WeightUpdater.apply_signals/3` and records the change
  in the weight history.

  ## Parameters

    * `state` - The current calibration state
    * `improvement_signals` - List of signal maps with `:category`, `:direction`,
      `:target`, and `:magnitude` keys

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> signals = [%{category: :evidence, direction: :add_coverage, target: "financial", magnitude: 0.5, reason: "gap detected"}]
      iex> updated = PrismaticDd.Decision.CalibrationLoop.apply_adaptation(state, signals)
      iex> updated.weights.financial > state.weights.financial
      true

  """
  @spec apply_adaptation(calibration_state(), [map()]) :: calibration_state()
  def apply_adaptation(state, improvement_signals) when is_list(improvement_signals) do
    result = WeightUpdater.apply_signals(state.weights, improvement_signals, @default_learning_rate)

    history_entry = %{
      weights: result.weights,
      changed_at: DateTime.utc_now(),
      reason: summarize_signals(improvement_signals)
    }

    state
    |> Map.put(:weights, result.weights)
    |> Map.update!(:weight_history, fn history -> history ++ [history_entry] end)
  end

  @doc """
  Returns the current weights as scoring options for `ScoringEngine.compute/2`.

  Delegates to `WeightUpdater.to_scoring_opts/1`.

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> opts = PrismaticDd.Decision.CalibrationLoop.current_scoring_opts(state)
      iex> Keyword.get(opts, :legal_weight)
      0.3

  """
  @spec current_scoring_opts(calibration_state()) :: keyword()
  def current_scoring_opts(state) do
    WeightUpdater.to_scoring_opts(state.weights)
  end

  @doc """
  Returns the calibration adjustment for a raw confidence score.

  Uses historical calibration events to determine how much the confidence
  should be shifted. Delegates to `Calibrator.adjustment/2`.

  ## Parameters

    * `state` - The current calibration state
    * `raw_confidence` - The unadjusted confidence score (0.0 to 1.0)

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> PrismaticDd.Decision.CalibrationLoop.confidence_adjustment(state, 0.75)
      0.0

  """
  @spec confidence_adjustment(calibration_state(), float()) :: float()
  def confidence_adjustment(state, raw_confidence) when is_float(raw_confidence) do
    Calibrator.adjustment(raw_confidence, state.calibration_events)
  end

  @doc """
  Returns summary statistics about the calibration state.

  ## Examples

      iex> state = PrismaticDd.Decision.CalibrationLoop.new()
      iex> stats = PrismaticDd.Decision.CalibrationLoop.statistics(state)
      iex> stats.total_predictions
      0

      iex> stats = PrismaticDd.Decision.CalibrationLoop.statistics(PrismaticDd.Decision.CalibrationLoop.new())
      iex> stats.total_outcomes
      0

  """
  @spec statistics(calibration_state()) :: map()
  def statistics(state) do
    predictions = state.predictions
    outcomes = state.outcomes

    oldest_prediction =
      predictions
      |> Map.values()
      |> Enum.map(& &1.recorded_at)
      |> Enum.min(DateTime, fn -> nil end)

    newest_outcome =
      outcomes
      |> Enum.map(& &1.recorded_at)
      |> Enum.max(DateTime, fn -> nil end)

    %{
      total_predictions: map_size(predictions),
      total_outcomes: length(outcomes),
      current_weights: state.weights,
      weight_changes_count: length(state.weight_history),
      oldest_prediction: oldest_prediction,
      newest_outcome: newest_outcome
    }
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec correctness_to_score(String.t()) :: float()
  defp correctness_to_score("correct"), do: 1.0
  defp correctness_to_score("partially_correct"), do: 0.5
  defp correctness_to_score("incorrect"), do: 0.0
  defp correctness_to_score(_other), do: 0.0

  @spec detect_overconfidence([outcome_record()]) :: boolean()
  defp detect_overconfidence([]), do: false

  defp detect_overconfidence(outcomes) do
    mean_confidence =
      outcomes
      |> Enum.map(& &1.recommended_confidence)
      |> mean()

    correct_count = Enum.count(outcomes, &(&1.correctness == "correct"))
    total = length(outcomes)
    mean_accuracy = if total > 0, do: correct_count / total, else: 0.0

    mean_confidence - mean_accuracy > @overconfidence_threshold
  end

  @spec detect_drift([outcome_record()], non_neg_integer()) :: {boolean(), float()}
  defp detect_drift([], _drift_window), do: {false, 0.0}
  defp detect_drift([_], _drift_window), do: {false, 0.0}

  defp detect_drift(outcomes, drift_window) do
    overall_brier = OutcomeProcessor.brier_score(outcomes)

    recent =
      outcomes
      |> Enum.reverse()
      |> Enum.take(drift_window)

    recent_brier = OutcomeProcessor.brier_score(recent)
    magnitude = Float.round(abs(recent_brier - overall_brier), 4)
    {magnitude > @drift_threshold, magnitude}
  end

  @spec summarize_signals([map()]) :: String.t()
  defp summarize_signals([]), do: "no signals applied"

  defp summarize_signals(signals) do
    count = length(signals)
    categories = signals |> Enum.map(&Map.get(&1, :category, :unknown)) |> Enum.uniq()
    "#{count} signal(s) applied: #{Enum.join(Enum.map(categories, &to_string/1), ", ")}"
  end

  @spec mean([number()]) :: float()
  defp mean([]), do: 0.0
  defp mean(values), do: Enum.sum(values) / length(values)
end

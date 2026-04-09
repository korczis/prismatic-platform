defmodule PrismaticDd.Decision.OutcomeProcessor do
  @moduledoc """
  Processes recorded outcomes and closes the feedback loop.

  When an outcome is recorded for a DecisionCase, this module:
  1. Runs reconciliation (compares prediction vs reality)
  2. Persists the reconciliation report
  3. Updates calibration statistics
  4. Emits telemetry for monitoring

  ## Design

  This is a pure functional module called by the DecisionEngine when
  `record_outcome/2` is invoked. It does not run as a GenServer or
  background worker — the feedback loop is synchronous and auditable.

  Future: An Oban worker can call `process_pending_outcomes/0` to batch
  process outcomes that were recorded but not yet reconciled.

  @doc since: "1.0.0"
  """

  alias PrismaticDd.Decision.Reconciliation

  require Logger

  @type reconciliation_report :: %{
          case_id: Ecto.UUID.t(),
          verdict_alignment: atom(),
          score_delta: float(),
          confidence_calibration: atom(),
          confidence_error: float(),
          evidence_analysis: map(),
          diagnostics: [map()],
          improvement_signals: [map()],
          processed_at: DateTime.t()
        }

  @doc """
  Processes a single outcome, producing a reconciliation report.

  Called after `DecisionEngine.record_outcome/2` to close the feedback loop.

  ## Parameters

  - `outcome` - The OutcomeRecord with actual_outcome and correctness
  - `scorecard` - The ScoreCard that was generated for this case
  - `recommendation` - The Recommendation that was generated
  - `evidence` - The evidence items used in the decision

  ## Returns

  `{:ok, report}` with the full reconciliation analysis, or
  `{:error, reason}` if processing fails.

  ## Examples

      {:ok, report} = OutcomeProcessor.process(outcome, scorecard, recommendation, evidence)
      report.verdict_alignment   # :aligned or :misaligned
      report.improvement_signals # [%{category: :scoring, ...}]

  """
  @spec process(map(), map(), map(), [map()]) :: {:ok, reconciliation_report()} | {:error, term()}
  def process(outcome, scorecard, recommendation, evidence) do
    start_time = System.monotonic_time(:microsecond)

    reconciliation = Reconciliation.reconcile(outcome, scorecard, recommendation, evidence)

    report = %{
      case_id: outcome.decision_case_id,
      verdict_alignment: reconciliation.verdict_alignment,
      score_delta: reconciliation.score_delta,
      confidence_calibration: reconciliation.confidence_calibration,
      confidence_error: reconciliation.confidence_error,
      evidence_analysis: reconciliation.evidence_analysis,
      diagnostics: reconciliation.diagnostics,
      improvement_signals: reconciliation.improvement_signals,
      processed_at: DateTime.utc_now()
    }

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic, :dd, :decision, :outcome_processed],
      %{duration_us: duration},
      %{
        case_id: outcome.decision_case_id,
        verdict_alignment: reconciliation.verdict_alignment,
        confidence_calibration: reconciliation.confidence_calibration
      }
    )

    Logger.info(
      "[OutcomeProcessor] Processed case=#{outcome.decision_case_id} " <>
        "alignment=#{reconciliation.verdict_alignment} " <>
        "calibration=#{reconciliation.confidence_calibration} " <>
        "duration=#{duration}us"
    )

    {:ok, report}
  rescue
    e in [RuntimeError, ArgumentError, ArithmeticError, KeyError, FunctionClauseError] ->
      # NB: duration intentionally omitted — start_time is bound in the
      # function body and not visible inside rescue. The exception event
      # exists for alerting/debugging, not perf measurement.
      :telemetry.execute(
        [:prismatic, :dd, :decision, :outcome_processed, :exception],
        %{count: 1},
        %{
          case_id: outcome.decision_case_id,
          outcome_id: Map.get(outcome, :id),
          kind: e.__struct__,
          reason: Exception.message(e)
        }
      )

      Logger.error(
        "[OutcomeProcessor] Failed for case=#{inspect(outcome.decision_case_id)} " <>
          "kind=#{inspect(e.__struct__)}: #{Exception.message(e)}"
      )

      {:error, {:outcome_processing_failed, e.__struct__, Exception.message(e)}}
  end

  @doc """
  Computes aggregate calibration metrics across all processed outcomes.

  Returns per-bucket calibration statistics showing where the system is
  over/under-confident.

  ## Examples

      stats = OutcomeProcessor.calibration_stats(outcomes)
      stats.buckets["0.7-0.8"]  # %{predicted: 0.75, observed: 0.62, count: 12}

  """
  @spec calibration_stats([map()]) :: map()
  def calibration_stats(outcomes) when is_list(outcomes) do
    buckets =
      outcomes
      |> Enum.filter(&(&1.correctness != nil))
      |> Enum.group_by(fn outcome ->
        confidence = outcome.recommended_confidence || 0.5
        bucket_index = min(floor(confidence * 10), 9)
        "#{bucket_index / 10}-#{(bucket_index + 1) / 10}"
      end)
      |> Map.new(fn {bucket, items} ->
        correct_count = Enum.count(items, &(&1.correctness == "correct"))
        total = length(items)
        observed_rate = if total > 0, do: correct_count / total, else: 0.0

        avg_predicted =
          items
          |> Enum.map(&(&1.recommended_confidence || 0.5))
          |> then(fn vals -> Enum.sum(vals) / max(length(vals), 1) end)

        {bucket,
         %{
           predicted: Float.round(avg_predicted, 3),
           observed: Float.round(observed_rate, 3),
           count: total,
           delta: Float.round(observed_rate - avg_predicted, 3)
         }}
      end)

    total = length(outcomes)
    correct = Enum.count(outcomes, &(&1.correctness == "correct"))

    %{
      buckets: buckets,
      total_outcomes: total,
      overall_accuracy: if(total > 0, do: Float.round(correct / total, 3), else: 0.0),
      sample_size_sufficient: total >= 30
    }
  end

  @doc """
  Computes per-verdict precision, recall, and F1 score.

  Each verdict class ("proceed", "caution", "halt", etc.) gets its own metrics
  based on whether the system's prediction matched the actual outcome.

  ## Parameters

  - `outcomes` - List of outcome maps with `:recommended_verdict` and `:correctness` fields

  ## Returns

  Map of verdict -> `%{precision: float, recall: float, f1: float, support: int}`

  ## Examples

      iex> outcomes = [
      ...>   %{recommended_verdict: "proceed", correctness: "correct", recommended_confidence: 0.8},
      ...>   %{recommended_verdict: "halt", correctness: "correct", recommended_confidence: 0.9}
      ...> ]
      iex> metrics = OutcomeProcessor.verdict_metrics(outcomes)
      iex> metrics["proceed"].precision
      1.0

  """
  @spec verdict_metrics([map()]) :: map()
  def verdict_metrics(outcomes) when is_list(outcomes) do
    valid =
      Enum.filter(outcomes, &(&1[:recommended_verdict] != nil and &1[:correctness] != nil))

    verdicts = valid |> Enum.map(& &1.recommended_verdict) |> Enum.uniq()

    verdicts
    |> Map.new(fn verdict ->
      # True positives: system predicted this verdict AND was correct
      tp = Enum.count(valid, &(&1.recommended_verdict == verdict and &1.correctness == "correct"))
      # False positives: system predicted this verdict BUT was incorrect
      fp = Enum.count(valid, &(&1.recommended_verdict == verdict and &1.correctness != "correct"))
      # False negatives: cases where system was wrong and didn't predict this verdict
      fn_count =
        Enum.count(valid, &(&1.recommended_verdict != verdict and &1.correctness != "correct"))

      precision = if tp + fp > 0, do: Float.round(tp / (tp + fp), 3), else: 0.0
      recall = if tp + fn_count > 0, do: Float.round(tp / (tp + fn_count), 3), else: 0.0

      f1 =
        if precision + recall > 0,
          do: Float.round(2 * precision * recall / (precision + recall), 3),
          else: 0.0

      {verdict, %{precision: precision, recall: recall, f1: f1, support: tp + fp}}
    end)
  end

  @doc """
  Computes a confusion matrix showing predicted vs actual outcome alignment.

  Returns a map of `%{predicted_verdict => %{correct: count, incorrect: count, total: count, accuracy: float}}`.

  ## Examples

      iex> outcomes = [
      ...>   %{recommended_verdict: "proceed", correctness: "correct", recommended_confidence: 0.8},
      ...>   %{recommended_verdict: "proceed", correctness: "incorrect", recommended_confidence: 0.6}
      ...> ]
      iex> matrix = OutcomeProcessor.confusion_matrix(outcomes)
      iex> matrix["proceed"].accuracy
      0.5

  """
  @spec confusion_matrix([map()]) :: map()
  def confusion_matrix(outcomes) when is_list(outcomes) do
    outcomes
    |> Enum.filter(&(&1[:recommended_verdict] != nil and &1[:correctness] != nil))
    |> Enum.group_by(& &1.recommended_verdict)
    |> Map.new(fn {verdict, items} ->
      correct = Enum.count(items, &(&1.correctness == "correct"))
      total = length(items)
      incorrect = total - correct

      accuracy =
        if total > 0,
          do: Float.round(correct / total, 3),
          else: 0.0

      {verdict, %{correct: correct, incorrect: incorrect, total: total, accuracy: accuracy}}
    end)
  end

  @doc """
  Computes Brier score for probabilistic calibration assessment.

  Brier score = mean((confidence - outcome)^2) where outcome is 1 for correct, 0 for incorrect.
  Lower is better. Perfect calibration = 0.0, worst = 1.0.

  ## Examples

      iex> outcomes = [
      ...>   %{recommended_confidence: 1.0, correctness: "correct", recommended_verdict: "proceed"},
      ...>   %{recommended_confidence: 0.0, correctness: "incorrect", recommended_verdict: "halt"}
      ...> ]
      iex> OutcomeProcessor.brier_score(outcomes)
      0.0

  """
  @spec brier_score([map()]) :: float()
  def brier_score(outcomes) when is_list(outcomes) do
    valid =
      Enum.filter(outcomes, &(&1[:recommended_confidence] != nil and &1[:correctness] != nil))

    if valid == [] do
      0.0
    else
      sum =
        Enum.reduce(valid, 0.0, fn outcome, acc ->
          confidence = outcome.recommended_confidence || 0.5
          actual = if outcome.correctness == "correct", do: 1.0, else: 0.0
          acc + :math.pow(confidence - actual, 2)
        end)

      Float.round(sum / length(valid), 4)
    end
  end
end

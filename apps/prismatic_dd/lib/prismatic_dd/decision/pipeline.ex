defmodule PrismaticDd.Decision.Pipeline do
  @moduledoc """
  Unified decision pipeline with telemetry at every stage.

  Chains: evidence normalization -> scoring -> uncertainty estimation ->
  hypothesis evaluation -> recommendation -> explanation into a single
  atomic pipeline call that produces a complete decision artifact.

  ## Pipeline Stages

  1. **Validate** - Check evidence is well-formed
  2. **Score** - Compute multi-dimension risk scorecard
  3. **Estimate Uncertainty** - Decompose epistemic/aleatoric uncertainty
  4. **Evaluate Hypotheses** - Update competing hypotheses from evidence
  5. **Recommend** - Derive verdict + risk level
  6. **Explain** - Generate structured explanation

  Each stage emits telemetry:
  `[:prismatic, :dd, :decision, :pipeline, stage_name]`

  ## Design Principles

  - Single entry point for the full pipeline
  - Every stage independently testable
  - Telemetry for observability
  - Fail-fast with structured errors
  - No side effects (pure computation until persist)
  """

  alias PrismaticDd.Decision.{
    Explanation,
    RecommendationEngine,
    ScoringEngine,
    UncertaintyEstimator
  }

  alias PrismaticDd.Schemas.{DecisionCase, EvidenceItem, HypothesisRecord, Recommendation, ScoreCard}

  require Logger

  @type pipeline_result :: %{
          scorecard: map(),
          uncertainty: UncertaintyEstimator.uncertainty_estimate(),
          hypotheses: [map()],
          recommendation: map(),
          explanation: Explanation.explanation(),
          telemetry: %{
            total_duration_us: non_neg_integer(),
            stage_durations: %{atom() => non_neg_integer()}
          }
        }

  @type pipeline_error ::
          {:error, {:validation_failed, [String.t()]}}
          | {:error, {:stage_failed, atom(), term()}}

  @doc """
  Runs the complete decision pipeline on a decision case.

  Takes a decision case struct with preloaded evidence and hypotheses,
  runs all pipeline stages, and returns a complete decision artifact.

  ## Options

  - `:scoring_opts` - Keyword options passed to ScoringEngine.compute/2
  - `:bootstrap_iterations` - Number of bootstrap iterations for uncertainty (default: 200)
  - `:skip_uncertainty` - Skip uncertainty estimation (default: false)
  - `:skip_explanation` - Skip explanation generation (default: false)

  ## Examples

      {:ok, result} = Pipeline.run(decision_case, evidence, hypotheses)
      result.recommendation.verdict  # "proceed"
      result.uncertainty.epistemic   # 0.15
      result.explanation.summary     # "Based on 12 evidence items..."

  """
  @spec run(DecisionCase.t(), [EvidenceItem.t() | map()], [HypothesisRecord.t() | map()], keyword()) ::
          {:ok, pipeline_result()} | pipeline_error()
  def run(%DecisionCase{} = dc, evidence, hypotheses, opts \\ []) do
    pipeline_start = System.monotonic_time(:microsecond)
    stage_durations = %{}

    with {:ok, validated, stage_durations} <-
           timed_stage(:validate, stage_durations, fn ->
             validate_evidence(evidence)
           end),
         {:ok, scorecard, stage_durations} <-
           timed_stage(:score, stage_durations, fn ->
             scoring_opts = Keyword.get(opts, :scoring_opts, [])
             {:ok, ScoringEngine.compute(validated, scoring_opts)}
           end),
         {:ok, uncertainty, stage_durations} <-
           timed_stage(:estimate_uncertainty, stage_durations, fn ->
             if Keyword.get(opts, :skip_uncertainty, false) do
               {:ok, default_uncertainty()}
             else
               {:ok, UncertaintyEstimator.estimate(validated, scorecard)}
             end
           end),
         {:ok, evaluated_hypotheses, stage_durations} <-
           timed_stage(:evaluate_hypotheses, stage_durations, fn ->
             {:ok, evaluate_hypotheses(hypotheses, validated)}
           end),
         {:ok, recommendation, stage_durations} <-
           timed_stage(:recommend, stage_durations, fn ->
             sc_struct = to_scorecard_struct(scorecard, dc.id)
             hyp_structs = to_hypothesis_structs(evaluated_hypotheses)
             {:ok, RecommendationEngine.generate(sc_struct, hyp_structs, validated)}
           end),
         {:ok, explanation, stage_durations} <-
           timed_stage(:explain, stage_durations, fn ->
             if Keyword.get(opts, :skip_explanation, false) do
               {:ok, nil}
             else
               sc_struct = to_scorecard_struct(scorecard, dc.id)
               rec_struct = to_recommendation_struct(recommendation, dc.id)
               hyp_structs = to_hypothesis_structs(evaluated_hypotheses)
               {:ok, Explanation.explain(dc, sc_struct, rec_struct, validated, hyp_structs)}
             end
           end) do
      total_duration = System.monotonic_time(:microsecond) - pipeline_start

      telemetry_data = %{
        total_duration_us: total_duration,
        stage_durations: stage_durations
      }

      emit_pipeline_telemetry(dc, scorecard, recommendation, uncertainty, telemetry_data, length(validated))

      {:ok,
       %{
         scorecard: scorecard,
         uncertainty: uncertainty,
         hypotheses: evaluated_hypotheses,
         recommendation: recommendation,
         explanation: explanation,
         telemetry: telemetry_data
       }}
    end
  end

  @doc """
  Runs the pipeline with bootstrap uncertainty analysis.

  Like `run/4` but additionally runs bootstrap resampling to produce
  score distribution statistics.

  ## Examples

      {:ok, result} = Pipeline.run_with_bootstrap(dc, evidence, hypotheses)
      result.bootstrap.std_dev  # 8.5
      result.bootstrap.percentile_5  # 15.0
      result.bootstrap.percentile_95 # 42.0

  """
  @spec run_with_bootstrap(DecisionCase.t(), [map()], [map()], keyword()) ::
          {:ok, map()} | pipeline_error()
  def run_with_bootstrap(%DecisionCase{} = dc, evidence, hypotheses, opts \\ []) do
    with {:ok, result} <- run(dc, evidence, hypotheses, opts) do
      iterations = Keyword.get(opts, :bootstrap_iterations, 200)
      bootstrap = UncertaintyEstimator.bootstrap_score(evidence, iterations: iterations)
      {:ok, Map.put(result, :bootstrap, bootstrap)}
    end
  end

  @doc """
  Runs only the scoring + uncertainty stages (no recommendation/explanation).

  Useful for quick risk assessment without full decision generation.
  """
  @spec score_only([map()], keyword()) :: {:ok, %{scorecard: map(), uncertainty: map()}} | pipeline_error()
  def score_only(evidence, opts \\ []) do
    with {:ok, validated, _} <- timed_stage(:validate, %{}, fn -> validate_evidence(evidence) end) do
      scoring_opts = Keyword.get(opts, :scoring_opts, [])
      scorecard = ScoringEngine.compute(validated, scoring_opts)
      uncertainty = UncertaintyEstimator.estimate(validated, scorecard)
      {:ok, %{scorecard: scorecard, uncertainty: uncertainty}}
    end
  end

  # ---------------------------------------------------------------------------
  # Validation
  # ---------------------------------------------------------------------------

  defp validate_evidence(evidence) do
    errors =
      evidence
      |> Enum.with_index()
      |> Enum.flat_map(fn {item, idx} ->
        item_errors = []

        item_errors =
          if Map.get(item, :category) in [nil, ""] do
            ["Item #{idx}: missing category" | item_errors]
          else
            item_errors
          end

        item_errors =
          if Map.get(item, :direction) in [nil, ""] do
            ["Item #{idx}: missing direction" | item_errors]
          else
            item_errors
          end

        item_errors
      end)

    if errors == [] do
      {:ok, evidence}
    else
      {:error, {:validation_failed, errors}}
    end
  end

  # ---------------------------------------------------------------------------
  # Hypothesis Evaluation (pure, no DB)
  # ---------------------------------------------------------------------------

  defp evaluate_hypotheses([], _evidence), do: []

  defp evaluate_hypotheses(hypotheses, evidence) do
    Enum.map(hypotheses, fn h ->
      _label = Map.get(h, :label, "")
      category = Map.get(h, :category, "neutral")
      prior = Map.get(h, :prior_confidence, 0.5)

      # NOT a true Bayesian update — this is an evidence-weighted linear
      # blend between the prior and the empirical support ratio. We call it
      # what it is. A real Bayesian update would require a likelihood model
      # for each evidence-hypothesis pair, which the current data layer
      # does not yet provide. Tracked as deferred work in the convergence
      # report.
      {supporting, contradicting} = classify_evidence_for_hypothesis(category, evidence)
      support_count = length(supporting)
      contradict_count = length(contradicting)
      total_relevant = support_count + contradict_count

      posterior =
        if total_relevant == 0 do
          prior
        else
          evidence_ratio = support_count / max(total_relevant, 1)
          # weight grows linearly with relevant-evidence count, capped at 0.8
          # so the prior never collapses entirely.
          weight = min(total_relevant / 10.0, 0.8)
          prior * (1.0 - weight) + evidence_ratio * weight
        end

      Map.merge(h, %{
        posterior_confidence: Float.round(clamp(posterior, 0.01, 0.99), 4),
        supporting_evidence_ids: Enum.map(supporting, &Map.get(&1, :id)),
        contradicting_evidence_ids: Enum.map(contradicting, &Map.get(&1, :id)),
        status: "evaluated"
      })
    end)
  end

  defp classify_evidence_for_hypothesis(category, evidence) do
    # Risk hypotheses are supported by negative evidence, contradicted by positive
    # Opportunity hypotheses are the reverse
    is_risk = category in ["risk", "integrity", "operational"]

    supporting =
      Enum.filter(evidence, fn e ->
        direction = Map.get(e, :direction, "neutral")

        if is_risk do
          direction in ["negative", "contradictory"]
        else
          direction in ["positive"]
        end
      end)

    contradicting =
      Enum.filter(evidence, fn e ->
        direction = Map.get(e, :direction, "neutral")

        if is_risk do
          direction in ["positive"]
        else
          direction in ["negative", "contradictory"]
        end
      end)

    {supporting, contradicting}
  end

  # ---------------------------------------------------------------------------
  # Struct Conversion (maps -> structs for downstream modules)
  # ---------------------------------------------------------------------------

  defp to_scorecard_struct(scorecard_map, dc_id) do
    struct(ScoreCard, Map.put(scorecard_map, :decision_case_id, dc_id))
  end

  defp to_recommendation_struct(rec_map, dc_id) do
    struct(Recommendation, Map.put(rec_map, :decision_case_id, dc_id))
  end

  defp to_hypothesis_structs(hypotheses) do
    Enum.map(hypotheses, fn h ->
      struct(HypothesisRecord, h)
    end)
  end

  # ---------------------------------------------------------------------------
  # Telemetry
  # ---------------------------------------------------------------------------

  defp timed_stage(stage_name, durations, fun) do
    start = System.monotonic_time(:microsecond)

    case fun.() do
      {:ok, result} ->
        duration = System.monotonic_time(:microsecond) - start
        updated = Map.put(durations, stage_name, duration)

        :telemetry.execute(
          [:prismatic, :dd, :decision, :pipeline, stage_name],
          %{duration_us: duration},
          %{stage: stage_name}
        )

        {:ok, result, updated}

      {:error, reason} ->
        duration = System.monotonic_time(:microsecond) - start

        :telemetry.execute(
          [:prismatic, :dd, :decision, :pipeline, stage_name],
          %{duration_us: duration},
          %{stage: stage_name, error: reason}
        )

        {:error, {:stage_failed, stage_name, reason}}
    end
  end

  defp emit_pipeline_telemetry(dc, scorecard, recommendation, uncertainty, telemetry_data, evidence_count) do
    :telemetry.execute(
      [:prismatic, :dd, :decision, :pipeline, :completed],
      %{
        total_duration_us: telemetry_data.total_duration_us,
        overall_score: Map.get(scorecard, :overall_score, 0),
        confidence: Map.get(scorecard, :confidence, 0.0),
        epistemic_uncertainty: uncertainty.epistemic,
        aleatoric_uncertainty: uncertainty.aleatoric
      },
      %{
        decision_case_id: dc.id,
        subject_type: dc.subject_type,
        verdict: Map.get(recommendation, :verdict, "pending"),
        risk_level: Map.get(recommendation, :risk_level, "unknown"),
        evidence_count: evidence_count,
        stage_count: map_size(telemetry_data.stage_durations)
      }
    )
  end

  defp default_uncertainty do
    %{
      epistemic: 0.0,
      aleatoric: 0.0,
      total: 0.0,
      confidence_interval: {0.0, 1.0},
      evidence_stability: 0.0,
      reducibility: 0.0,
      limiting_factors: [],
      sensitivity: %{}
    }
  end

  defp clamp(value, min_val, max_val), do: value |> max(min_val) |> min(max_val)
end

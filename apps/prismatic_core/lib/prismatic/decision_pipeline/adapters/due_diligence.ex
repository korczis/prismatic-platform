defmodule Prismatic.DecisionPipeline.Adapters.DueDiligence do
  @moduledoc """
  Adapter mapping the existing Due Diligence shape onto the canonical
  decision pipeline. Demonstrates how a real domain integrates without
  touching the pipeline core.

  ## Input shape (from `prismatic_dd`)

      %{
        decision_case_id: "uuid",
        evidence: [
          %{category: :legal | :financial | :integrity, direction: :supports | :refutes,
            reliability: 0.0..1.0, weight: 0.0..1.0, summary: String.t()}
        ],
        hypotheses: [
          %{id: atom(), label: String.t(), prior: 0.0..1.0}
        ],
        weights: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}
      }

  ## Output shape

      %{
        decision: Prismatic.Decision.t(),
        scorecard: %{
          decision_case_id: String.t(),
          overall_score: 0..100,
          legal_score: 0..100,
          financial_score: 0..100,
          integrity_score: 0..100,
          evidence_score: 0..100,
          confidence: 0.0..1.0,
          contradiction_index: 0.0..1.0,
          coverage: 0.0..1.0,
          top_drivers: [String.t()],
          missing_evidence: [String.t()]
        },
        recommendation: %{
          verdict: String.t(),
          confidence: 0.0..1.0,
          risk_level: String.t(),
          summary: String.t()
        }
      }

  This shape is intentionally compatible with the legacy
  `PrismaticDd.Decision.ScoreCard` struct so consumers (LiveViews,
  controllers) can switch to the pipeline incrementally.

  ## Strangler-fig migration path

  Step 1 — Call `score_via_pipeline/1` from a feature-flagged branch in
  `PrismaticDd.DecisionEngine.score/1`.

  Step 2 — Diff the legacy ScoreCard against the adapter output in
  staging; reconcile any drift.

  Step 3 — Once parity is reached, make `score_via_pipeline/1` the
  default and retire `PrismaticDd.Decision.ScoringEngine` as a private
  algorithm consumed by this adapter.

  Step 4 — Repeat for OSINT and Threat domains via their own adapters.
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.{Utilities, Verdicts}

  @typedoc "DD-shaped input as accepted by `score_via_pipeline/1`."
  @type dd_input :: %{
          required(:evidence) => [map()],
          required(:hypotheses) => [map()],
          optional(:weights) => map(),
          optional(:decision_case_id) => String.t(),
          optional(:context) => map()
        }

  @typedoc "DD-shaped result with both a Decision and a legacy-compatible scorecard."
  @type dd_result :: %{
          decision: Decision.t(),
          scorecard: map(),
          recommendation: map()
        }

  @doc """
  Run a DD-shaped input through the canonical pipeline and return both
  the raw `Decision` struct and the legacy-compatible scorecard +
  recommendation maps.
  """
  @spec score_via_pipeline(dd_input(), keyword()) ::
          {:ok, dd_result()} | {:error, Decision.t()}
  def score_via_pipeline(dd_input, opts \\ []) when is_map(dd_input) do
    pipeline_input = to_pipeline_input(dd_input)

    pipeline_opts =
      opts
      |> Keyword.put_new(:source, :dd_adapter)
      |> Keyword.put_new(:expected_evidence, expected_evidence(dd_input))
      |> Keyword.put_new(:verdict_fn, &dd_verdict/1)

    case Prismatic.DecisionPipeline.run(pipeline_input, pipeline_opts) do
      {:ok, decision} ->
        {:ok,
         %{
           decision: decision,
           scorecard: to_scorecard(decision, dd_input),
           recommendation: to_recommendation(decision)
         }}

      {:error, decision} ->
        {:error, decision}
    end
  end

  @doc """
  Translate DD input into the canonical pipeline input shape.
  """
  @spec to_pipeline_input(dd_input()) :: map()
  def to_pipeline_input(dd_input) do
    evidence = Map.get(dd_input, :evidence, [])

    %{
      domain: :due_diligence,
      evidence: evidence,
      signals: Enum.map(evidence, &evidence_to_signal/1),
      hypotheses: normalize_hypotheses(Map.get(dd_input, :hypotheses, [])),
      weights: Map.get(dd_input, :weights, default_weights()),
      context:
        Map.merge(
          Map.get(dd_input, :context, %{}),
          %{decision_case_id: Map.get(dd_input, :decision_case_id)}
        ),
      priors: priors_from_hypotheses(Map.get(dd_input, :hypotheses, []))
    }
  end

  @doc """
  Convert a finalized `%Decision{}` into the legacy ScoreCard shape.
  """
  @spec to_scorecard(Decision.t(), dd_input()) :: map()
  def to_scorecard(%Decision{} = decision, dd_input) do
    overall = score_to_risk_int(decision.confidence)
    breakdown = dimension_breakdown(dd_input)

    %{
      decision_case_id: Map.get(dd_input, :decision_case_id),
      overall_score: overall,
      legal_score: Map.get(breakdown, :legal, overall),
      financial_score: Map.get(breakdown, :financial, overall),
      integrity_score: Map.get(breakdown, :integrity, overall),
      evidence_score: round(coverage(decision) * 100),
      confidence: decision.confidence,
      contradiction_index: get_in(decision.reasoning, [:contradiction_index]) || 0.0,
      coverage: coverage(decision),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      missing_evidence: missing_evidence(decision)
    }
  end

  @doc """
  Convert a finalized `%Decision{}` into the legacy Recommendation shape.
  """
  @spec to_recommendation(Decision.t()) :: map()
  def to_recommendation(%Decision{} = decision) do
    verdict = decision.decision

    %{
      verdict: Verdicts.to_string(verdict),
      confidence: decision.confidence,
      risk_level: Utilities.risk_level_for(decision.confidence),
      summary: summary_for(verdict, decision.confidence),
      top_drivers: Map.get(decision.explanation, :top_drivers, []),
      counter_evidence: Map.get(decision.explanation, :counter_evidence, []),
      what_would_change: Map.get(decision.explanation, :what_would_change, [])
    }
  end

  # Stage helpers
  defp evidence_to_signal(%{} = item) do
    %{
      category: Map.get(item, :category, :default),
      direction: Map.get(item, :direction, :supports),
      strength: Utilities.clamp01(Map.get(item, :reliability, Map.get(item, :weight, 0.5))),
      hypothesis_id: Map.get(item, :hypothesis_id),
      summary: Map.get(item, :summary, "")
    }
  end

  defp normalize_hypotheses(hypotheses) do
    Enum.map(hypotheses, fn h ->
      %{
        id: Map.get(h, :id) || Map.get(h, "id"),
        label: Map.get(h, :label) || Map.get(h, "label") || "(unnamed)",
        prior: Map.get(h, :prior) || Map.get(h, :prior_confidence) || 0.5
      }
    end)
  end

  defp priors_from_hypotheses(hypotheses) do
    hypotheses
    |> Enum.map(fn h ->
      id = Map.get(h, :id) || Map.get(h, "id")
      prior = Map.get(h, :prior) || Map.get(h, :prior_confidence) || 0.5
      {id, prior}
    end)
    |> Enum.reject(fn {id, _} -> is_nil(id) end)
    |> Map.new()
  end

  defp default_weights, do: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}

  defp expected_evidence(dd_input) do
    case Map.get(dd_input, :expected_evidence) do
      n when is_integer(n) and n >= 0 ->
        n

      _ ->
        # Heuristic: expect at least 4 evidence items, scaled by hypotheses.
        max(4, length(Map.get(dd_input, :hypotheses, [])) * 2)
    end
  end

  defp coverage(%Decision{features: features}) do
    cap = max(Map.get(features, :evidence_count, 0), 0)

    case cap do
      0 -> 0.0
      _ -> 1.0 - (Map.get(features, :coverage_gap, 0.0) || 0.0)
    end
  end

  defp missing_evidence(%Decision{features: features}) do
    case Map.get(features, :evidence_count, 0) do
      0 -> ["No evidence supplied"]
      count when count < 4 -> ["Insufficient evidence (need >= 4 items, got #{count})"]
      _ -> []
    end
  end

  defp dimension_breakdown(dd_input) do
    Enum.reduce(Map.get(dd_input, :evidence, []), %{}, fn item, acc ->
      category = Map.get(item, :category)
      score_contribution = round(Utilities.clamp01(Map.get(item, :reliability, 0.5)) * 100)
      Map.update(acc, category, score_contribution, &average(&1, score_contribution))
    end)
  end

  defp average(a, b), do: round((a + b) / 2)

  defp dd_verdict(%Decision{confidence: c}) when c >= 0.75, do: :proceed
  defp dd_verdict(%Decision{confidence: c}) when c >= 0.5, do: :proceed_with_conditions
  defp dd_verdict(%Decision{confidence: c}) when c >= 0.25, do: :caution
  defp dd_verdict(%Decision{}), do: :halt

  defp summary_for(:proceed, c), do: "Proceed — confidence #{Utilities.percent(c)}%."

  defp summary_for(:proceed_with_conditions, c),
    do: "Proceed with conditions — confidence #{Utilities.percent(c)}%."

  defp summary_for(:caution, c), do: "Caution advised — confidence #{Utilities.percent(c)}%."
  defp summary_for(:halt, c), do: "Halt — confidence too low (#{Utilities.percent(c)}%)."

  defp summary_for(:insufficient_input, _),
    do: "Insufficient input — supply hypotheses to make a decision."

  defp summary_for(:halt_due_to_error, _),
    do: "Halt — pipeline encountered an error."

  defp summary_for(other, _), do: "Verdict: #{inspect(other)}"

  defp score_to_risk_int(c), do: round((1.0 - c) * 100)
end

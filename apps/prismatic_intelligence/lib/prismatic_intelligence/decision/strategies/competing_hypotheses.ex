defmodule PrismaticIntelligence.Decision.Strategies.CompetingHypotheses do
  @moduledoc """
  Analysis of Competing Hypotheses (ACH) strategy.

  Implements the structured analytic technique originally developed by
  Richards Heuer for intelligence analysis. Instead of looking for evidence
  that confirms a hypothesis, ACH focuses on finding evidence that
  *eliminates* hypotheses.

  ## Algorithm

  1. List all hypotheses
  2. For each evidence item, score its consistency with each hypothesis
     (consistent +1, inconsistent -1, neutral 0)
  3. Build an evidence-hypothesis matrix
  4. The hypothesis with the fewest inconsistencies wins
     (least disconfirmed, not most confirmed)

  ## Options

  - `:inconsistency_weight` - Weight for inconsistent evidence (default: 2.0)
  - `:consistency_weight` - Weight for consistent evidence (default: 1.0)

  ## Examples

      iex> alias PrismaticIntelligence.Decision.Strategies.CompetingHypotheses
      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h1 = Hypothesis.new("Legitimate", confidence: 0.5)
      iex> h2 = Hypothesis.new("Fraudulent", confidence: 0.5)
      iex> {:ok, _selected, confidence, _trace} = CompetingHypotheses.evaluate([h1, h2], [], [])
      iex> confidence >= 0.0 and confidence <= 1.0
      true

  """

  @behaviour PrismaticIntelligence.Decision.Strategy

  alias PrismaticIntelligence.Types.Hypothesis

  @impl true
  @spec name() :: :competing_hypotheses
  def name, do: :competing_hypotheses

  @impl true
  @spec supports_context?(map()) :: boolean()
  def supports_context?(_context), do: true

  @impl true
  @spec evaluate([Hypothesis.t()], list(), keyword()) ::
          {:ok, Hypothesis.t(), float(), list()} | {:error, term()}
  def evaluate([], _evidence, _opts), do: {:error, :no_hypotheses}
  def evaluate([single], _evidence, _opts), do: {:ok, single, single.confidence, []}

  def evaluate(hypotheses, evidence, opts) do
    inconsistency_weight = Keyword.get(opts, :inconsistency_weight, 2.0)
    consistency_weight = Keyword.get(opts, :consistency_weight, 1.0)

    trace = [%{step: 0, operation: :init_ach,
               hypotheses: length(hypotheses),
               evidence_items: length(evidence),
               timestamp: DateTime.utc_now()}]

    # Step 1: Build evidence-hypothesis matrix
    # For each hypothesis, compute consistency scores against all evidence
    all_evidence = collect_all_evidence(hypotheses, evidence)

    matrix =
      Enum.map(hypotheses, fn hypothesis ->
        scores =
          Enum.map(all_evidence, fn ev_item ->
            score_consistency(hypothesis, ev_item)
          end)

        {hypothesis, scores}
      end)

    trace = trace ++ [%{step: 1, operation: :build_matrix,
                        matrix: Enum.map(matrix, fn {h, scores} ->
                          %{hypothesis: h.label, scores: scores}
                        end),
                        timestamp: DateTime.utc_now()}]

    # Step 2: Score each hypothesis (penalize inconsistencies heavily)
    scored =
      Enum.map(matrix, fn {hypothesis, scores} ->
        weighted_score =
          Enum.reduce(scores, 0.0, fn score, acc ->
            case score do
              s when s > 0 -> acc + s * consistency_weight
              s when s < 0 -> acc + s * inconsistency_weight
              _ -> acc
            end
          end)

        inconsistency_count = Enum.count(scores, &(&1 < 0))
        {hypothesis, weighted_score, inconsistency_count}
      end)

    trace = trace ++ [%{step: 2, operation: :score_hypotheses,
                        scores: Enum.map(scored, fn {h, score, incon} ->
                          %{label: h.label, score: score, inconsistencies: incon}
                        end),
                        timestamp: DateTime.utc_now()}]

    # Step 3: Select hypothesis with best score (fewest weighted inconsistencies)
    {selected, best_score, _} =
      Enum.max_by(scored, fn {_h, score, _incon} -> score end)

    # Step 4: Compute confidence from score separation
    all_scores = Enum.map(scored, fn {_h, score, _} -> score end)
    sorted_scores = Enum.sort(all_scores, :desc)
    second_best = Enum.at(sorted_scores, 1, 0.0)

    # Normalize score to confidence
    score_range = Enum.max(all_scores) - Enum.min(all_scores)

    confidence =
      if score_range == 0.0 do
        0.5
      else
        separation = (best_score - second_best) / max(1.0, score_range)
        base = 0.5 + separation * 0.4
        max(0.1, min(0.95, base))
      end

    trace = trace ++ [%{step: 3, operation: :select_hypothesis,
                        selected: selected.label,
                        best_score: best_score,
                        second_best: second_best,
                        confidence: confidence,
                        timestamp: DateTime.utc_now()}]

    updated = Hypothesis.update_confidence(selected, confidence, :ach_evaluation)

    {:ok, updated, confidence, trace}
  end

  @spec collect_all_evidence([Hypothesis.t()], list()) :: [map()]
  defp collect_all_evidence(hypotheses, external_evidence) do
    hypothesis_evidence =
      Enum.flat_map(hypotheses, fn h ->
        h.supporting_evidence ++ h.contradicting_evidence
      end)

    (hypothesis_evidence ++ external_evidence)
    |> Enum.uniq_by(&Map.get(&1, :id, :rand.uniform()))
  end

  @spec score_consistency(Hypothesis.t(), map()) :: float()
  defp score_consistency(hypothesis, evidence_item) do
    ev_id = Map.get(evidence_item, :id)

    is_supporting =
      Enum.any?(hypothesis.supporting_evidence, &(Map.get(&1, :id) == ev_id))

    is_contradicting =
      Enum.any?(hypothesis.contradicting_evidence, &(Map.get(&1, :id) == ev_id))

    weight = Map.get(evidence_item, :weight, 0.5)

    cond do
      is_supporting -> weight
      is_contradicting -> -weight
      true -> 0.0
    end
  end
end

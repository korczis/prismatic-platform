defmodule PrismaticIntelligence.Decision.Strategies.Bayesian do
  @moduledoc """
  Bayesian evidence weighting strategy for decision-making.

  Updates hypothesis confidence using Bayes' theorem:

      P(H|E) = P(E|H) * P(H) / P(E)

  Where:
  - P(H) is the prior confidence (hypothesis.confidence)
  - P(E|H) is the likelihood of evidence given the hypothesis
  - P(E) is the marginal likelihood (normalizing constant)

  Evidence weights are interpreted as likelihood ratios. Supporting evidence
  increases confidence, contradicting evidence decreases it.

  ## Options

  - `:prior_weight` - How much to weight the prior (default: 0.3)
  - `:evidence_weight` - How much to weight new evidence (default: 0.7)
  - `:min_confidence` - Floor for confidence (default: 0.01)
  - `:max_confidence` - Ceiling for confidence (default: 0.99)

  ## Examples

      iex> alias PrismaticIntelligence.Decision.Strategies.Bayesian
      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h1 = Hypothesis.new("High risk", confidence: 0.6)
      iex> h2 = Hypothesis.new("Low risk", confidence: 0.4)
      iex> {:ok, selected, confidence, trace} = Bayesian.evaluate([h1, h2], [], [])
      iex> is_float(confidence)
      true
      iex> is_list(trace)
      true

  """

  @behaviour PrismaticIntelligence.Decision.Strategy

  alias PrismaticIntelligence.Types.Hypothesis

  @impl true
  @spec name() :: :bayesian
  def name, do: :bayesian

  @impl true
  @spec supports_context?(map()) :: boolean()
  def supports_context?(_context), do: true

  @impl true
  @spec evaluate([Hypothesis.t()], list(), keyword()) ::
          {:ok, Hypothesis.t(), float(), list()} | {:error, term()}
  def evaluate([], _evidence, _opts), do: {:error, :no_hypotheses}

  def evaluate(hypotheses, evidence, opts) do
    prior_weight = Keyword.get(opts, :prior_weight, 0.3)
    evidence_weight = Keyword.get(opts, :evidence_weight, 0.7)
    min_conf = Keyword.get(opts, :min_confidence, 0.01)
    max_conf = Keyword.get(opts, :max_confidence, 0.99)

    trace = [%{step: 0, operation: :init, hypotheses_count: length(hypotheses),
               evidence_count: length(evidence), timestamp: DateTime.utc_now()}]

    # Step 1: Compute prior probabilities (normalize to sum to 1.0)
    priors = normalize_confidences(hypotheses)

    trace = trace ++ [%{step: 1, operation: :compute_priors,
                        priors: Enum.zip(Enum.map(hypotheses, & &1.id), priors),
                        timestamp: DateTime.utc_now()}]

    # Step 2: Compute evidence likelihoods for each hypothesis
    likelihoods = compute_likelihoods(hypotheses, evidence)

    trace = trace ++ [%{step: 2, operation: :compute_likelihoods,
                        likelihoods: Enum.zip(Enum.map(hypotheses, & &1.id), likelihoods),
                        timestamp: DateTime.utc_now()}]

    # Step 3: Compute posteriors via Bayes' theorem
    posteriors =
      Enum.zip(priors, likelihoods)
      |> Enum.map(fn {prior, likelihood} ->
        raw = prior_weight * prior + evidence_weight * likelihood
        max(min_conf, min(max_conf, raw))
      end)
      |> normalize_to_sum_one()

    trace = trace ++ [%{step: 3, operation: :compute_posteriors,
                        posteriors: Enum.zip(Enum.map(hypotheses, & &1.id), posteriors),
                        timestamp: DateTime.utc_now()}]

    # Step 4: Select hypothesis with highest posterior
    {selected_idx, max_posterior} =
      posteriors
      |> Enum.with_index()
      |> Enum.max_by(fn {posterior, _idx} -> posterior end)
      |> then(fn {posterior, idx} -> {idx, posterior} end)

    selected = Enum.at(hypotheses, selected_idx)

    # Step 5: Compute overall confidence
    # Confidence is based on separation between top hypothesis and second-best
    sorted_posteriors = Enum.sort(posteriors, :desc)
    second_best = Enum.at(sorted_posteriors, 1, 0.0)
    separation = max_posterior - second_best

    # Higher separation = higher confidence in the selection
    confidence = max(min_conf, min(max_conf, max_posterior * (0.5 + separation)))

    trace = trace ++ [%{step: 4, operation: :select,
                        selected_id: selected.id,
                        selected_label: selected.label,
                        max_posterior: max_posterior,
                        separation: separation,
                        confidence: confidence,
                        timestamp: DateTime.utc_now()}]

    updated_selected = Hypothesis.update_confidence(selected, confidence, :bayesian_update)

    {:ok, updated_selected, confidence, trace}
  end

  @spec normalize_confidences([Hypothesis.t()]) :: [float()]
  defp normalize_confidences(hypotheses) do
    confidences = Enum.map(hypotheses, & &1.confidence)
    normalize_to_sum_one(confidences)
  end

  @spec normalize_to_sum_one([float()]) :: [float()]
  defp normalize_to_sum_one(values) do
    total = Enum.sum(values)

    if total == 0.0 do
      uniform = 1.0 / max(1, length(values))
      Enum.map(values, fn _ -> uniform end)
    else
      Enum.map(values, &(&1 / total))
    end
  end

  @spec compute_likelihoods([Hypothesis.t()], list()) :: [float()]
  defp compute_likelihoods(hypotheses, evidence) do
    Enum.map(hypotheses, fn hypothesis ->
      # Use evidence strength from the hypothesis itself plus external evidence
      base_strength = Hypothesis.evidence_strength(hypothesis)

      # Factor in external evidence if relevant to this hypothesis
      external_factor = compute_external_evidence_factor(hypothesis, evidence)

      # Combined likelihood
      base_strength * 0.6 + external_factor * 0.4
    end)
  end

  @spec compute_external_evidence_factor(Hypothesis.t(), list()) :: float()
  defp compute_external_evidence_factor(_hypothesis, []), do: 0.5

  defp compute_external_evidence_factor(hypothesis, evidence) do
    # Score each evidence item against this hypothesis
    scores =
      evidence
      |> Enum.map(fn item ->
        weight = Map.get(item, :weight, 0.5)
        relevance = compute_relevance(hypothesis, item)
        weight * relevance
      end)

    if scores == [] do
      0.5
    else
      Enum.sum(scores) / length(scores)
    end
  end

  @spec compute_relevance(Hypothesis.t(), map()) :: float()
  defp compute_relevance(_hypothesis, _evidence_item) do
    # Default relevance - in production this would use semantic similarity
    # or domain-specific matching between hypothesis and evidence
    0.5
  end
end

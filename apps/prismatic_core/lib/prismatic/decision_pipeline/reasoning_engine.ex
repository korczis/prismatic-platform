defmodule Prismatic.DecisionPipeline.ReasoningEngine do
  @moduledoc """
  Stage 3 — reasoning over extracted features.

  Produces a `:reasoning` map containing:

    * `:hypotheses` — list of hypothesis maps with `:id`, `:label`,
      `:score` (`[0.0, 1.0]`), `:supporting`, `:refuting` keys.
    * `:top_hypothesis` — the hypothesis with the highest score, or `nil`
      when no hypotheses are present.
    * `:contradiction_index` — `[0.0, 1.0]` measure of disagreement
      across hypothesis scores (0 = unanimous, 1 = perfectly split).
    * `:method` — atom labeling the reasoning method used. The default
      method is `:weighted_signals`.

  This is intentionally a small, well-typed reasoning core. Apps with
  richer reasoning plug in via the `:reasoning_method` pipeline option:

    * `:weighted_signals` (default) — pure-function weighted-signal scorer
      implemented inline below.
    * `:nabla` — delegates to `Prismatic.DecisionPipeline.Reasoners.Nabla`
      which translates a Nabla Infinity (∇∞) evaluation output into the
      canonical reasoning shape. Caller must put the Nabla output map at
      `decision.normalized.nabla_output`.

  Each method MUST return a map with the same canonical keys
  (`:hypotheses`, `:top_hypothesis`, `:contradiction_index`, `:method`).
  """

  @behaviour Prismatic.DecisionPipeline.Stage

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Reasoners

  @impl true
  def name, do: :reasoning_engine

  @impl true
  def run(%Decision{} = decision, opts) do
    method = Keyword.get(opts, :reasoning_method, :weighted_signals)
    reasoning = reason(decision, method)
    {:ok, %{decision | reasoning: reasoning}}
  end

  @doc """
  Compute reasoning from a decision using the given method.

  Supported methods:
    * `:weighted_signals` — default, pure-function scorer over `:signals`.
    * `:nabla` — delegates to `Prismatic.DecisionPipeline.Reasoners.Nabla`.
  """
  @spec reason(Decision.t(), atom()) :: map()
  def reason(%Decision{} = decision, :nabla), do: Reasoners.Nabla.reason(decision)

  def reason(%Decision{normalized: normalized, features: features}, :weighted_signals) do
    hypotheses_input = Map.get(normalized, :hypotheses, [])
    weights = Map.get(normalized, :weights, %{})
    signals = Map.get(normalized, :signals, [])

    scored = score_hypotheses(hypotheses_input, signals, weights, features)
    contradiction = contradiction_index(scored)
    top = top_hypothesis(scored)

    %{
      hypotheses: scored,
      top_hypothesis: top,
      contradiction_index: contradiction,
      method: :weighted_signals
    }
  end

  defp score_hypotheses([], signals, weights, _features) do
    case derive_default_hypothesis(signals, weights) do
      nil -> []
      hypothesis -> [hypothesis]
    end
  end

  defp score_hypotheses(hypotheses, signals, weights, _features) do
    Enum.map(hypotheses, fn hypothesis ->
      score_single(hypothesis, signals, weights)
    end)
  end

  defp score_single(hypothesis, signals, weights) when is_map(hypothesis) do
    hid = Map.get(hypothesis, :id) || Map.get(hypothesis, "id")
    label = Map.get(hypothesis, :label) || Map.get(hypothesis, "label") || "(unnamed)"
    prior = Map.get(hypothesis, :prior, 0.5)

    {supporting, refuting} = partition_signals(signals, hid)
    support_score = aggregate_strength(supporting, weights)
    refute_score = aggregate_strength(refuting, weights)
    raw = prior + 0.5 * support_score - 0.5 * refute_score

    %{
      id: hid,
      label: label,
      score: clamp(raw),
      supporting: length(supporting),
      refuting: length(refuting)
    }
  end

  defp derive_default_hypothesis([], _), do: nil

  defp derive_default_hypothesis(signals, weights) do
    support_score = aggregate_strength(Enum.filter(signals, &supports?/1), weights)
    refute_score = aggregate_strength(Enum.filter(signals, &refutes?/1), weights)
    score = clamp(0.5 + 0.5 * support_score - 0.5 * refute_score)

    %{
      id: :default,
      label: "default",
      score: score,
      supporting: Enum.count(signals, &supports?/1),
      refuting: Enum.count(signals, &refutes?/1)
    }
  end

  defp partition_signals(signals, hid) do
    Enum.reduce(signals, {[], []}, fn signal, {supp, ref} ->
      cond do
        supports?(signal) and matches_hypothesis?(signal, hid) -> {[signal | supp], ref}
        refutes?(signal) and matches_hypothesis?(signal, hid) -> {supp, [signal | ref]}
        true -> {supp, ref}
      end
    end)
  end

  defp supports?(signal), do: Map.get(signal, :direction) == :supports
  defp refutes?(signal), do: Map.get(signal, :direction) == :refutes

  defp matches_hypothesis?(signal, hid) do
    target = Map.get(signal, :hypothesis_id)
    target == nil or target == hid
  end

  defp aggregate_strength([], _weights), do: 0.0

  defp aggregate_strength(signals, weights) do
    total =
      Enum.reduce(signals, 0.0, fn signal, acc ->
        strength = Map.get(signal, :strength, 0.5)
        category = Map.get(signal, :category, :default)
        weight = Map.get(weights, category, 1.0)
        acc + strength * weight
      end)

    clamp(total / max(length(signals), 1))
  end

  defp top_hypothesis([]), do: nil

  defp top_hypothesis(hypotheses) do
    Enum.max_by(hypotheses, & &1.score, fn -> nil end)
  end

  defp contradiction_index([]), do: 0.0
  defp contradiction_index([_only_one]), do: 0.0

  defp contradiction_index(hypotheses) do
    scores = Enum.map(hypotheses, & &1.score)
    max_score = Enum.max(scores)
    min_score = Enum.min(scores)
    clamp(max_score - min_score)
  end

  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: value * 1.0
end

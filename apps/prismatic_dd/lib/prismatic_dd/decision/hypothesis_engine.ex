defmodule PrismaticDd.Decision.HypothesisEngine do
  @moduledoc """
  Deterministic hypothesis generation and evaluation engine.

  Generates competing hypotheses for a decision case based on the
  subject type, then evaluates each hypothesis against available
  evidence to compute posterior confidence scores.

  ## Standard Hypothesis Sets

  For each subject type, a standard set of competing hypotheses is
  generated. These represent the key questions a decision-maker needs
  answered:

  - **Company**: investable, compliance risk, operational fragility, opacity, distress
  - **Person**: trustworthy, integrity concern, undisclosed conflicts, regulatory exposure
  - **Deal**: favorable terms, hidden liabilities, regulatory risk, synergy overestimate

  ## Evaluation

  Hypotheses are evaluated by linking evidence items as supporting or
  contradicting, then computing posterior confidence using a simple
  Bayesian-inspired update.
  """

  alias PrismaticDd.Schemas.{EvidenceItem, HypothesisRecord}

  @doc """
  Generates standard hypotheses for a given subject type.

  Returns a list of hypothesis attribute maps ready for insertion.
  """
  @spec generate_standard(String.t(), Ecto.UUID.t()) :: [map()]
  def generate_standard(subject_type, decision_case_id) do
    hypotheses_for(subject_type)
    |> Enum.map(fn {label, category, prior} ->
      %{
        decision_case_id: decision_case_id,
        label: label,
        category: category,
        prior_confidence: prior,
        status: "active"
      }
    end)
  end

  @doc """
  Evaluates hypotheses against evidence items, computing posterior confidence.

  Links evidence to hypotheses based on category and direction matching,
  then updates posterior confidence.

  Returns a list of `{hypothesis_id, updates}` tuples.
  """
  @spec evaluate([HypothesisRecord.t()], [EvidenceItem.t()]) :: [{Ecto.UUID.t(), map()}]
  def evaluate(hypotheses, evidence_items) do
    Enum.map(hypotheses, fn hypothesis ->
      {supporting, contradicting} = classify_evidence(hypothesis, evidence_items)

      supporting_ids = Enum.map(supporting, & &1.id)
      contradicting_ids = Enum.map(contradicting, & &1.id)

      posterior = compute_posterior(
        hypothesis.prior_confidence,
        supporting,
        contradicting
      )

      updates = %{
        supporting_evidence_ids: supporting_ids,
        contradicting_evidence_ids: contradicting_ids,
        posterior_confidence: posterior,
        status: "evaluated"
      }

      {hypothesis.id, updates}
    end)
  end

  @doc """
  Ranks hypotheses by posterior confidence (descending).

  Works with both HypothesisRecord structs and plain maps.
  """
  @spec rank([HypothesisRecord.t() | map()]) :: [map()]
  def rank(hypotheses) do
    hypotheses
    |> Enum.sort_by(fn h ->
      post = Map.get(h, :posterior_confidence) || Map.get(h, :prior_confidence, 0.5)
      -post
    end)
    |> Enum.with_index(1)
    |> Enum.map(fn {h, rank} ->
      supporting = Map.get(h, :supporting_evidence_ids, [])
      contradicting = Map.get(h, :contradicting_evidence_ids, [])
      total = length(supporting) + length(contradicting)
      strength = if total == 0, do: 0.5, else: length(supporting) / total

      %{
        "rank" => rank,
        "hypothesis_id" => Map.get(h, :id),
        "label" => Map.get(h, :label),
        "category" => Map.get(h, :category),
        "confidence" => Map.get(h, :posterior_confidence) || Map.get(h, :prior_confidence, 0.5),
        "supporting_count" => length(supporting),
        "contradicting_count" => length(contradicting),
        "evidence_strength" => Float.round(strength, 3)
      }
    end)
  end

  # --- Hypothesis Templates ---

  defp hypotheses_for("company") do
    [
      {"Target is investable with acceptable risk", "opportunity", 0.5},
      {"Target has significant legal/compliance risk", "risk", 0.3},
      {"Target exhibits operational fragility", "operational", 0.3},
      {"Target demonstrates opacity or manipulation", "integrity", 0.2},
      {"Target shows signs of financial distress", "risk", 0.2}
    ]
  end

  defp hypotheses_for("person") do
    [
      {"Subject is trustworthy and reliable", "opportunity", 0.5},
      {"Subject has integrity concerns", "integrity", 0.3},
      {"Subject has undisclosed conflicts of interest", "risk", 0.2},
      {"Subject has regulatory or legal exposure", "risk", 0.3}
    ]
  end

  defp hypotheses_for("deal") do
    [
      {"Deal has favorable risk/return profile", "opportunity", 0.5},
      {"Deal has hidden liabilities or undisclosed risks", "risk", 0.3},
      {"Deal faces significant regulatory hurdles", "risk", 0.3},
      {"Synergy estimates are overstated", "operational", 0.3}
    ]
  end

  defp hypotheses_for("asset") do
    [
      {"Asset valuation is supported by fundamentals", "opportunity", 0.5},
      {"Asset has encumbrance or title issues", "risk", 0.3},
      {"Asset carries hidden environmental or regulatory liability", "risk", 0.3}
    ]
  end

  defp hypotheses_for(_) do
    [
      {"Subject presents acceptable risk", "opportunity", 0.5},
      {"Subject has elevated risk factors", "risk", 0.3},
      {"Insufficient information for reliable assessment", "neutral", 0.5}
    ]
  end

  # --- Evidence Classification ---

  defp classify_evidence(hypothesis, evidence_items) do
    relevant = relevant_evidence(hypothesis, evidence_items)

    supporting =
      Enum.filter(relevant, fn e ->
        case {hypothesis.category, Map.get(e, :direction)} do
          {"risk", "negative"} -> true
          {"opportunity", "positive"} -> true
          {"integrity", "negative"} -> true
          {"operational", "negative"} -> true
          _ -> false
        end
      end)

    contradicting =
      Enum.filter(relevant, fn e ->
        case {hypothesis.category, Map.get(e, :direction)} do
          {"risk", "positive"} -> true
          {"opportunity", "negative"} -> true
          {"integrity", "positive"} -> true
          {"operational", "positive"} -> true
          _ -> false
        end
      end)

    {supporting, contradicting}
  end

  defp relevant_evidence(hypothesis, evidence_items) do
    # Map hypothesis categories to evidence categories
    relevant_categories =
      case hypothesis.category do
        "risk" -> ["legal", "financial", "reputation", "general"]
        "opportunity" -> ["financial", "general", "reputation"]
        "integrity" -> ["integrity", "reputation", "relationships"]
        "operational" -> ["financial", "technical", "general"]
        "neutral" -> ["general"]
        _ -> ["general"]
      end

    Enum.filter(evidence_items, fn e ->
      Map.get(e, :category, "general") in relevant_categories
    end)
  end

  # --- Posterior Computation ---

  defp compute_posterior(prior, supporting, contradicting) do
    support_strength = evidence_weight(supporting)
    contra_strength = evidence_weight(contradicting)

    # Simple Bayesian-inspired update:
    # Move prior toward 1.0 or 0.0 based on evidence balance
    net_evidence = support_strength - contra_strength
    update_magnitude = min(abs(net_evidence), 0.4)

    posterior =
      if net_evidence > 0 do
        prior + update_magnitude * (1.0 - prior)
      else
        prior - update_magnitude * prior
      end

    Float.round(max(0.01, min(0.99, posterior)), 3)
  end

  defp evidence_weight(items) do
    items
    |> Enum.map(fn item ->
      reliability = Map.get(item, :reliability, 0.5)
      reliability * 0.1
    end)
    |> Enum.sum()
  end
end

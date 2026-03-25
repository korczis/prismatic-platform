defmodule Prismatic.Epistemic.IgnoranceModel do
  @moduledoc """
  STEP 2: Ignorance Model

  Explicit ignorance modeling to prevent systems from manufacturing
  "supported" verdicts just to be useful. Without this, systems tend
  to produce positive conclusions when they should admit uncertainty.

  ## Alpine Approach

  No debates. Direct implementation. This is the layer everyone postpones
  until their system starts lying with a smile.

  ## Ignorance Types

  - `:insufficient_evidence` - Not enough data to make a determination
  - `:contradictory_evidence` - Evidence points in multiple directions
  - `:low_confidence` - Confidence below acceptable thresholds
  - `:temporal_uncertainty` - Data may be stale or timing-dependent
  - `:source_unreliability` - Sources cannot be trusted
  """

  alias Prismatic.Epistemic.State

  @type ignorance_type ::
          :insufficient_evidence
          | :contradictory_evidence
          | :low_confidence
          | :temporal_uncertainty
          | :source_unreliability

  @type assessment :: %{
          should_be_ignorant: boolean(),
          ignorance_type: ignorance_type() | nil,
          confidence_in_ignorance: float(),
          reason: String.t(),
          recommended_action: String.t()
        }

  @doc """
  Assess whether the system should admit ignorance instead of
  producing a verdict.

  Returns assessment with recommendation for ignorance admission.
  """
  @spec assess_ignorance(map()) :: assessment()
  def assess_ignorance(verdict_data) do
    evidence_count = count_evidence(verdict_data)
    confidence = Map.get(verdict_data, :confidence, 0.0)
    sources = Map.get(verdict_data, :sources, [])
    evidence_quality = assess_evidence_quality(verdict_data)

    cond do
      evidence_count < 2 ->
        %{
          should_be_ignorant: true,
          ignorance_type: :insufficient_evidence,
          confidence_in_ignorance: 0.95,
          reason: "Fewer than 2 evidence sources available",
          recommended_action: "Gather more evidence before making determination"
        }

      confidence < 0.3 ->
        %{
          should_be_ignorant: true,
          ignorance_type: :low_confidence,
          confidence_in_ignorance: 0.9,
          reason: "System confidence below acceptable threshold (#{confidence})",
          recommended_action: "Admit uncertainty rather than guess"
        }

      has_contradictory_evidence?(verdict_data) ->
        %{
          should_be_ignorant: true,
          ignorance_type: :contradictory_evidence,
          confidence_in_ignorance: 0.85,
          reason: "Evidence points in multiple conflicting directions",
          recommended_action: "Escalate for human review or gather decisive evidence"
        }

      unreliable_sources?(sources) ->
        %{
          should_be_ignorant: true,
          ignorance_type: :source_unreliability,
          confidence_in_ignorance: 0.8,
          reason: "Primary sources are marked as unreliable",
          recommended_action: "Find more reliable sources before proceeding"
        }

      evidence_quality < 0.4 ->
        %{
          should_be_ignorant: true,
          ignorance_type: :temporal_uncertainty,
          confidence_in_ignorance: 0.75,
          reason: "Evidence quality too low for reliable determination",
          recommended_action: "Update evidence or admit temporal limitations"
        }

      true ->
        %{
          should_be_ignorant: false,
          ignorance_type: nil,
          confidence_in_ignorance: 1.0 - confidence,
          reason: "Sufficient evidence and confidence for determination",
          recommended_action: "Proceed with verdict"
        }
    end
  end

  @doc """
  Convert verdict to appropriate ignorance-aware epistemic state.

  This is the key function that prevents false confidence.
  """
  @spec ignorance_aware_state(atom(), float(), assessment()) :: State.state()
  def ignorance_aware_state(decision, confidence, ignorance_assessment) do
    if ignorance_assessment.should_be_ignorant do
      case ignorance_assessment.ignorance_type do
        :insufficient_evidence -> :unknown
        :contradictory_evidence -> :contested
        :low_confidence -> :unknown
        :temporal_uncertainty -> :unknown
        :source_unreliability -> :compromised
      end
    else
      # Only now do we trust the original mapping
      State.from_verdict(decision, confidence)
    end
  end

  @doc """
  Check if verdict should be overridden to admit ignorance.

  Returns {should_override, new_decision, reason}
  """
  @spec check_ignorance_override(atom(), float(), map()) ::
          {boolean(), atom() | nil, String.t() | nil}
  def check_ignorance_override(_decision, _confidence, verdict_data) do
    assessment = assess_ignorance(verdict_data)

    if assessment.should_be_ignorant do
      new_decision =
        case assessment.ignorance_type do
          :insufficient_evidence -> :undecidable
          :contradictory_evidence -> :escalate
          :low_confidence -> :undecidable
          :temporal_uncertainty -> :undecidable
          :source_unreliability -> :escalate
        end

      {true, new_decision, assessment.reason}
    else
      {false, nil, nil}
    end
  end

  @doc """
  Generate ignorance-aware confidence score.

  Applies penalties for poor evidence conditions.
  """
  @spec adjusted_confidence(float(), assessment()) :: float()
  def adjusted_confidence(original_confidence, ignorance_assessment) do
    if ignorance_assessment.should_be_ignorant do
      # Cap confidence when we should be ignorant
      penalty =
        case ignorance_assessment.ignorance_type do
          :insufficient_evidence -> 0.7
          :contradictory_evidence -> 0.6
          :low_confidence -> 0.5
          :scope_limitation -> 0.4
          :temporal_uncertainty -> 0.6
          :source_unreliability -> 0.3
        end

      min(original_confidence * penalty, 0.5)
    else
      original_confidence
    end
  end

  # Private functions

  @spec count_evidence(map()) :: integer()
  defp count_evidence(verdict_data) do
    evidence = Map.get(verdict_data, :evidence, [])
    length(evidence)
  end

  @spec assess_evidence_quality(map()) :: float()
  defp assess_evidence_quality(verdict_data) do
    evidence = Map.get(verdict_data, :evidence, [])
    timestamp = Map.get(verdict_data, :timestamp, DateTime.utc_now())

    if Enum.empty?(evidence) do
      0.0
    else
      # Simple quality heuristic based on recency and completeness
      quality_scores =
        Enum.map(evidence, fn ev ->
          age_penalty = calculate_age_penalty(ev, timestamp)
          completeness = if Map.has_key?(ev, :data) and not is_nil(ev.data), do: 1.0, else: 0.5
          age_penalty * completeness
        end)

      Enum.sum(quality_scores) / length(quality_scores)
    end
  end

  @spec calculate_age_penalty(map(), DateTime.t()) :: float()
  defp calculate_age_penalty(evidence, current_time) do
    evidence_time = Map.get(evidence, :timestamp, current_time)
    age_hours = DateTime.diff(current_time, evidence_time, :hour)

    cond do
      # Fresh
      age_hours <= 1 -> 1.0
      # Recent
      age_hours <= 24 -> 0.9
      # This week
      age_hours <= 168 -> 0.7
      # This month
      age_hours <= 720 -> 0.5
      # Stale
      true -> 0.3
    end
  end

  @spec has_contradictory_evidence?(map()) :: boolean()
  defp has_contradictory_evidence?(verdict_data) do
    evidence = Map.get(verdict_data, :evidence, [])

    if length(evidence) < 2 do
      false
    else
      # Simple contradiction detection: look for opposing types
      evidence_types = Enum.map(evidence, &Map.get(&1, :type))

      contradictory_pairs = [
        {:support, :refute},
        {:positive, :negative},
        {:confirm, :deny},
        {:valid, :invalid}
      ]

      Enum.any?(contradictory_pairs, fn {type1, type2} ->
        type1 in evidence_types and type2 in evidence_types
      end)
    end
  end

  @spec unreliable_sources?(list()) :: boolean()
  defp unreliable_sources?(sources) when is_list(sources) do
    unreliable_indicators = ["unknown", "unverified", "test", "mock", "fake", "synthetic"]

    # More than 50% of sources are unreliable
    unreliable_count =
      Enum.count(sources, fn source ->
        source_str = to_string(source) |> String.downcase()
        Enum.any?(unreliable_indicators, &String.contains?(source_str, &1))
      end)

    case sources do
      [] ->
        # No sources is unreliable
        true

      _ ->
        unreliable_count / max(length(sources), 1) >= 0.5
    end
  end

  # Non-list sources are unreliable
  defp unreliable_sources?(_), do: true
end

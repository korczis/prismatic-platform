defmodule PrismaticNabla.Output do
  @moduledoc """
  # Level 3: Output Format & Validation

  Enforces mandatory 6-section output structure.

  ## Required Sections

  1. **Entity Type Estimate** - Probabilistic classification with confidence ranges
  2. **Supporting Signal Clusters** - Grouped by modality, time-scoped
  3. **Contradictions & Tensions** - Explicit list with impact assessment
  4. **Epistemic State** - Current state with justification
  5. **Decision Recommendation** - Engage/Observe/Ignore/Escalate/Defer with risk notes
  6. **Confidence Boundaries** - What would change/invalidate the conclusion?
  """

  @type recommendation :: :engage | :observe | :ignore | :escalate | :defer

  @type t :: %__MODULE__{
          entity_estimate: map(),
          signal_clusters: [map()],
          contradictions: [map()],
          epistemic_state: map(),
          recommendation: recommendation(),
          confidence_boundaries: map(),
          generated_at: DateTime.t()
        }

  @enforce_keys [
    :entity_estimate,
    :signal_clusters,
    :contradictions,
    :epistemic_state,
    :recommendation,
    :confidence_boundaries
  ]
  defstruct [
    :entity_estimate,
    :signal_clusters,
    :contradictions,
    :epistemic_state,
    :recommendation,
    :confidence_boundaries,
    :generated_at
  ]

  alias PrismaticNabla.{Confidence, Hypothesis}

  @doc """
  Generates a complete output from hypothesis and analysis.
  """
  @spec generate(Hypothesis.t(), map(), keyword()) :: {:ok, t()} | {:error, term()}
  def generate(hypothesis, analysis, context \\ []) do
    confidence = Confidence.calculate(hypothesis)

    output = %__MODULE__{
      entity_estimate: build_entity_estimate(hypothesis, confidence),
      signal_clusters: build_signal_clusters(hypothesis.supporting_signals),
      contradictions: extract_contradictions(hypothesis, context),
      epistemic_state: build_epistemic_state(hypothesis, analysis),
      recommendation: determine_recommendation(hypothesis, confidence),
      confidence_boundaries: build_confidence_boundaries(hypothesis, confidence),
      generated_at: DateTime.utc_now()
    }

    {:ok, output}
  end

  @doc """
  Validates that output has all required sections.
  """
  @spec validate(t()) :: :valid | {:invalid, [atom()]}
  def validate(output) do
    required = [
      :entity_estimate,
      :signal_clusters,
      :contradictions,
      :epistemic_state,
      :recommendation,
      :confidence_boundaries
    ]

    missing =
      required
      |> Enum.filter(fn field -> Map.get(output, field) == nil end)

    if Enum.empty?(missing) do
      :valid
    else
      {:invalid, missing}
    end
  end

  # Builders

  defp build_entity_estimate(hypothesis, confidence) do
    %{
      classification: hypothesis.type,
      subject: hypothesis.subject,
      confidence_range: {confidence.score - 0.1, confidence.score + 0.1},
      confidence_level: confidence.level,
      alternatives: []
    }
  end

  defp build_signal_clusters(signals) do
    signals
    |> Enum.group_by(&Map.get(&1, :modality, :unknown))
    |> Enum.map(fn {modality, cluster_signals} ->
      %{
        modality: modality,
        signals: cluster_signals,
        count: length(cluster_signals),
        time_range: extract_time_range(cluster_signals)
      }
    end)
  end

  defp extract_contradictions(_hypothesis, context) do
    Keyword.get(context, :contradictions, [])
  end

  defp build_epistemic_state(hypothesis, analysis) do
    %{
      current_state: hypothesis.state,
      justification: "Trinity Gate analysis completed",
      analysis_summary: analysis,
      last_transition: DateTime.utc_now()
    }
  end

  defp determine_recommendation(hypothesis, confidence) do
    cond do
      confidence.level == :high and hypothesis.state == :held -> :engage
      confidence.level == :medium -> :observe
      confidence.level == :low and hypothesis.state == :conflicted -> :escalate
      confidence.level == :low -> :defer
      true -> :observe
    end
  end

  defp build_confidence_boundaries(_hypothesis, confidence) do
    %{
      would_change_if: [
        "Additional contradictory signals emerge",
        "Time-decay reduces signal relevance",
        "New modality provides conflicting data"
      ],
      would_invalidate_if: [
        "Core assumption proven false",
        "Subject identity changes",
        "Fundamental axiom violation detected"
      ],
      current_factors: confidence.factors,
      stability: if(confidence.level == :high, do: :stable, else: :volatile)
    }
  end

  defp extract_time_range(signals) do
    timestamps =
      signals
      |> Enum.map(&Map.get(&1, :timestamp))
      |> Enum.reject(&is_nil/1)

    case timestamps do
      [] -> {nil, nil}
      ts -> {Enum.min(ts, DateTime), Enum.max(ts, DateTime)}
    end
  end
end

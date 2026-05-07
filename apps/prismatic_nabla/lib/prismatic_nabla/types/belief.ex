defmodule PrismaticNabla.Types.Belief do
  @moduledoc """
  Belief type for NABLA-Infinity framework.

  Beliefs are propositional structures formed from signals,
  representing the agent's epistemic commitments.
  """

  alias PrismaticNabla.Types.{Modality, Signal}

  @type belief_type :: :factual | :modal | :normative | :hypothetical | :meta

  @enforce_keys [:id, :content, :level]
  defstruct [
    :id,
    :content,
    :level,
    :type,
    :confidence,
    :supporting_signals,
    :contradicting_signals,
    :derived_from,
    :timestamp,
    :last_updated,
    :metadata
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          content: term(),
          level: non_neg_integer(),
          type: belief_type(),
          confidence: float(),
          supporting_signals: [Signal.t()],
          contradicting_signals: [Signal.t()],
          derived_from: [String.t()],
          timestamp: DateTime.t(),
          last_updated: DateTime.t(),
          metadata: map()
        }

  @doc """
  Create a new belief from signals.
  """
  @spec from_signals([Signal.t()], term(), keyword()) :: {:ok, t()} | {:error, term()}
  def from_signals(signals, content, opts \\ [])
  def from_signals([], _content, _opts), do: {:error, :no_signals}

  def from_signals(signals, content, opts) do
    now = DateTime.utc_now()

    {:ok,
     %__MODULE__{
       id: generate_id(),
       content: content,
       level: Keyword.get(opts, :level, 1),
       type: Keyword.get(opts, :type, :factual),
       confidence: calculate_confidence(signals),
       supporting_signals: signals,
       contradicting_signals: [],
       derived_from: Enum.map(signals, &Signal.get_id/1),
       timestamp: now,
       last_updated: now,
       metadata: Keyword.get(opts, :metadata, %{})
     }}
  end

  @doc """
  Create a meta-belief (belief about a belief).
  """
  @spec meta_belief(t(), term(), keyword()) :: {:ok, t()} | {:error, term()}
  def meta_belief(about_belief, content, opts \\ []) do
    now = DateTime.utc_now()

    {:ok,
     %__MODULE__{
       id: generate_id(),
       content: %{about: about_belief.id, proposition: content},
       level: about_belief.level + 1,
       type: :meta,
       confidence: about_belief.confidence * 0.9,
       supporting_signals: about_belief.supporting_signals,
       contradicting_signals: [],
       derived_from: [about_belief.id],
       timestamp: now,
       last_updated: now,
       metadata: Keyword.get(opts, :metadata, %{})
     }}
  end

  @doc """
  Add contradiction to a belief.
  """
  @spec add_contradiction(t(), Signal.t()) :: t()
  def add_contradiction(belief, signal) do
    %{
      belief
      | contradicting_signals: [signal | belief.contradicting_signals],
        confidence: recalculate_confidence(belief, signal),
        last_updated: DateTime.utc_now()
    }
  end

  @doc """
  Check if belief is consistent (no contradictions).
  """
  @spec consistent?(t()) :: boolean()
  def consistent?(belief) do
    Enum.empty?(belief.contradicting_signals)
  end

  @doc """
  Get the effective confidence considering contradictions.
  """
  @spec effective_confidence(t()) :: float()
  def effective_confidence(belief) do
    contradiction_weight =
      belief.contradicting_signals
      |> Enum.map(&Signal.current_confidence/1)
      |> Enum.sum()

    support_weight =
      belief.supporting_signals
      |> Enum.map(&Signal.current_confidence/1)
      |> Enum.sum()

    if support_weight + contradiction_weight == 0 do
      0.5
    else
      support_weight / (support_weight + contradiction_weight)
    end
    |> Float.round(3)
  end

  @doc """
  Check if belief is well-supported by multiple modalities.
  """
  @spec multi_modal?(t()) :: boolean()
  def multi_modal?(belief) do
    modalities =
      belief.supporting_signals
      |> Enum.map(&get_modality/1)
      |> Enum.uniq()

    length(modalities) >= 2
  end

  @doc """
  Calculate modal convergence score.
  """
  @spec modal_convergence(t()) :: float()
  def modal_convergence(belief) do
    modalities =
      belief.supporting_signals
      |> Enum.map(&get_modality/1)
      |> Enum.uniq()

    Modality.combined_weight(modalities)
  end

  # Extract modality from signal struct or raw map
  defp get_modality(%Signal{modality: modality}), do: modality
  defp get_modality(%{modality: modality}), do: modality

  defp calculate_confidence(signals) do
    if Enum.empty?(signals) do
      0.0
    else
      signals
      |> Enum.map(&Signal.current_confidence/1)
      |> Enum.sum()
      |> Kernel./(length(signals))
      |> Float.round(3)
    end
  end

  defp recalculate_confidence(belief, contradiction) do
    contradiction_impact = Signal.current_confidence(contradiction) * 0.5
    new_confidence = max(0.0, belief.confidence - contradiction_impact)
    Float.round(new_confidence, 3)
  end

  defp generate_id do
    "bel-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end

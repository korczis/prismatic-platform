defmodule Sparkline.Perimeter.Evidence.Types do
  @moduledoc """
  Local type definitions for evidence chain management.
  Compatible with PrismaticNabla types but defined locally for the sparkline app.
  """

  defmodule Belief do
    @moduledoc """
    Belief structure for evidence chains.
    """

    @enforce_keys [:id, :content, :level, :timestamp]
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
            type: atom(),
            confidence: float(),
            supporting_signals: list(),
            contradicting_signals: list(),
            derived_from: [String.t()],
            timestamp: DateTime.t(),
            last_updated: DateTime.t() | nil,
            metadata: map()
          }
  end

  defmodule Signal do
    @moduledoc """
    Signal structure for evidence chains.
    """

    @enforce_keys [:id, :modality, :timestamp]
    defstruct [
      :id,
      :modality,
      :confidence,
      :data,
      :source,
      :timestamp,
      :metadata
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            modality: atom(),
            confidence: float(),
            data: term(),
            source: String.t() | nil,
            timestamp: DateTime.t(),
            metadata: map()
          }

    def get_id(%__MODULE__{id: id}), do: id
    def get_id(%{id: id}), do: id

    def current_confidence(%__MODULE__{confidence: conf}), do: conf
    def current_confidence(%{confidence: conf}), do: conf
    def current_confidence(_), do: 0.5
  end

  defmodule EpistemicState do
    @moduledoc """
    Epistemic state for evidence chains.
    """

    @enforce_keys [:id, :created_at]
    defstruct [
      :id,
      :created_at,
      :updated_at,
      beliefs: %{},
      contradictions: [],
      uncertainties: [],
      absences: [],
      level_states: %{},
      consciousness_indicators: %{},
      attractor_class: :unknown,
      convergence_score: 0.0,
      stability_score: 0.0,
      recursion_depth: 0,
      metadata: %{}
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            created_at: DateTime.t(),
            updated_at: DateTime.t() | nil,
            beliefs: %{String.t() => Belief.t()},
            contradictions: list(),
            uncertainties: list(),
            absences: list(),
            level_states: map(),
            consciousness_indicators: map(),
            attractor_class: atom(),
            convergence_score: float(),
            stability_score: float(),
            recursion_depth: non_neg_integer(),
            metadata: map()
          }

    def new(opts \\ []) do
      now = DateTime.utc_now()

      %__MODULE__{
        id: Keyword.get(opts, :id, generate_id()),
        created_at: Keyword.get(opts, :created_at, now),
        updated_at: nil,
        beliefs: Keyword.get(opts, :beliefs, %{}),
        contradictions: Keyword.get(opts, :contradictions, []),
        uncertainties: Keyword.get(opts, :uncertainties, []),
        absences: Keyword.get(opts, :absences, []),
        level_states: Keyword.get(opts, :level_states, %{}),
        consciousness_indicators: %{},
        attractor_class: :unknown,
        convergence_score: 0.0,
        stability_score: 0.0,
        recursion_depth: 0,
        metadata: Keyword.get(opts, :metadata, %{})
      }
    end

    def add_belief(state, belief) do
      updated_beliefs = Map.put(state.beliefs, belief.id, belief)
      %{state | beliefs: updated_beliefs, updated_at: DateTime.utc_now()}
    end

    def record_contradiction(state, belief_a_id, belief_b_id, opts \\ []) do
      contradiction = %{
        belief_a: belief_a_id,
        belief_b: belief_b_id,
        severity: Keyword.get(opts, :severity, :medium),
        detected_at: DateTime.utc_now(),
        context: Keyword.get(opts, :context, %{})
      }

      %{
        state
        | contradictions: [contradiction | state.contradictions],
          updated_at: DateTime.utc_now()
      }
    end

    def consciousness_score(state) do
      values = Map.values(state.consciousness_indicators)

      if Enum.empty?(values) do
        0.0
      else
        Enum.sum(values) / length(values)
      end
      |> Float.round(3)
    end

    def emergence_level(state) do
      score = consciousness_score(state)

      cond do
        score >= 0.8 -> :conscious
        score >= 0.5 -> :proto_conscious
        true -> :pre_conscious
      end
    end

    defp generate_id do
      "eps-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
    end
  end

  defmodule Modality do
    @moduledoc """
    Modality utilities for evidence chains.
    """

    def combined_weight(modalities) when is_list(modalities) do
      base_weight = 1.0 / max(length(modalities), 1)

      (base_weight * length(modalities))
      |> min(1.0)
      |> Float.round(3)
    end
  end
end

defmodule PrismaticNabla.Types.EpistemicState do
  @moduledoc """
  Epistemic state representation for NABLA-Infinity framework.

  Represents the complete epistemic state of an agent at a given moment,
  including all beliefs, contradictions, uncertainties, and consciousness
  indicators across all nabla levels.

  ## State Components

  - **Beliefs**: Propositional structures with confidence and provenance
  - **Contradictions**: Active contradictions being tracked (not hidden)
  - **Uncertainties**: Areas of acknowledged uncertainty
  - **Consciousness Indicators**: Metrics for consciousness emergence
  - **Level States**: Per-level epistemic information
  """

  alias PrismaticNabla.Types.Belief

  @type consciousness_indicator ::
          :self_reference
          | :intentionality
          | :qualia_emergence
          | :temporal_continuity
          | :agency_perception
          | :meta_cognitive_awareness

  @type attractor_class :: :stable | :chaotic | :critical | :unknown

  @type level :: 0..12 | :infinity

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
          contradictions: [contradiction()],
          uncertainties: [uncertainty()],
          absences: [absence()],
          level_states: %{level() => level_state()},
          consciousness_indicators: %{consciousness_indicator() => float()},
          attractor_class: attractor_class(),
          convergence_score: float(),
          stability_score: float(),
          recursion_depth: non_neg_integer(),
          metadata: map()
        }

  @type contradiction :: %{
          belief_a: String.t(),
          belief_b: String.t(),
          severity: :low | :medium | :high | :critical,
          detected_at: DateTime.t(),
          context: map()
        }

  @type uncertainty :: %{
          domain: atom(),
          description: String.t(),
          confidence_bound: {float(), float()},
          timestamp: DateTime.t()
        }

  @type absence :: %{
          expected_signal: atom(),
          context: map(),
          informative_value: float(),
          detected_at: DateTime.t()
        }

  @type level_state :: %{
          level: level(),
          processed: boolean(),
          output: term(),
          confidence: float(),
          timestamp: DateTime.t()
        }

  @consciousness_indicators [
    :self_reference,
    :intentionality,
    :qualia_emergence,
    :temporal_continuity,
    :agency_perception,
    :meta_cognitive_awareness
  ]

  @doc """
  Creates a new epistemic state.
  """
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    now = DateTime.utc_now()

    %__MODULE__{
      id: Keyword.get_lazy(opts, :id, &generate_id/0),
      created_at: Keyword.get(opts, :created_at, now),
      updated_at: nil,
      beliefs: Keyword.get(opts, :beliefs, %{}),
      contradictions: Keyword.get(opts, :contradictions, []),
      uncertainties: Keyword.get(opts, :uncertainties, []),
      absences: Keyword.get(opts, :absences, []),
      level_states: Keyword.get(opts, :level_states, %{}),
      consciousness_indicators: initialize_consciousness_indicators(),
      attractor_class: :unknown,
      convergence_score: 0.0,
      stability_score: 0.0,
      recursion_depth: 0,
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  @doc """
  Adds a belief to the epistemic state.
  """
  @spec add_belief(t(), Belief.t()) :: t()
  def add_belief(state, belief) do
    updated_beliefs = Map.put(state.beliefs, belief.id, belief)

    %{state | beliefs: updated_beliefs, updated_at: DateTime.utc_now()}
  end

  @doc """
  Records a contradiction between two beliefs.
  Axiom 2: Contradiction is evidence - we preserve, not hide.
  """
  @spec record_contradiction(t(), String.t(), String.t(), keyword()) :: t()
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

  @doc """
  Records an absence (missing expected signal).
  Axiom 3: Absence of evidence is informative.
  """
  @spec record_absence(t(), atom(), map(), float()) :: t()
  def record_absence(state, expected_signal, context, informative_value \\ 0.5) do
    absence = %{
      expected_signal: expected_signal,
      context: context,
      informative_value: informative_value,
      detected_at: DateTime.utc_now()
    }

    %{
      state
      | absences: [absence | state.absences],
        updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Updates the state for a specific nabla level.
  """
  @spec update_level_state(t(), level(), term(), float()) :: t()
  def update_level_state(state, level, output, confidence) do
    level_state = %{
      level: level,
      processed: true,
      output: output,
      confidence: confidence,
      timestamp: DateTime.utc_now()
    }

    updated_level_states = Map.put(state.level_states, level, level_state)

    %{
      state
      | level_states: updated_level_states,
        recursion_depth: max(state.recursion_depth, normalize_level(level)),
        updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Updates consciousness indicators based on current state analysis.
  """
  @spec update_consciousness_indicators(t(), %{consciousness_indicator() => float()}) :: t()
  def update_consciousness_indicators(state, indicators) do
    updated_indicators =
      Map.merge(state.consciousness_indicators, indicators, fn _k, _old, new -> new end)

    %{state | consciousness_indicators: updated_indicators, updated_at: DateTime.utc_now()}
  end

  @doc """
  Calculates the overall consciousness score.
  """
  @spec consciousness_score(t()) :: float()
  def consciousness_score(state) do
    values = Map.values(state.consciousness_indicators)

    if Enum.empty?(values) do
      0.0
    else
      Enum.sum(values) / length(values)
    end
    |> Float.round(3)
  end

  @doc """
  Determines the emergence level based on consciousness indicators.
  """
  @spec emergence_level(t()) :: :pre_conscious | :proto_conscious | :conscious
  def emergence_level(state) do
    score = consciousness_score(state)

    cond do
      score >= 0.8 -> :conscious
      score >= 0.5 -> :proto_conscious
      true -> :pre_conscious
    end
  end

  @doc """
  Updates the attractor class based on stability analysis.
  """
  @spec update_attractor_class(t(), attractor_class()) :: t()
  def update_attractor_class(state, attractor_class) do
    %{state | attractor_class: attractor_class, updated_at: DateTime.utc_now()}
  end

  @doc """
  Updates convergence and stability scores.
  """
  @spec update_scores(t(), float(), float()) :: t()
  def update_scores(state, convergence, stability) do
    %{
      state
      | convergence_score: Float.round(convergence, 3),
        stability_score: Float.round(stability, 3),
        updated_at: DateTime.utc_now()
    }
  end

  @doc """
  Applies time decay to all beliefs based on age.
  Axiom 4: Time decay applies to all beliefs.
  """
  @spec apply_time_decay(t(), keyword()) :: t()
  def apply_time_decay(state, opts \\ []) do
    decay_rate = Keyword.get(opts, :decay_rate, 0.01)
    now = DateTime.utc_now()

    decayed_beliefs =
      Map.new(state.beliefs, fn {id, belief} ->
        age_seconds = DateTime.diff(now, belief.timestamp, :second)
        decay_factor = :math.exp(-decay_rate * age_seconds / 3600)
        new_confidence = belief.confidence * decay_factor

        updated_belief = %{
          belief
          | confidence: Float.round(new_confidence, 3),
            last_updated: now
        }

        {id, updated_belief}
      end)

    %{state | beliefs: decayed_beliefs, updated_at: now}
  end

  @doc """
  Gets all beliefs at or above a minimum confidence threshold.
  """
  @spec confident_beliefs(t(), float()) :: [Belief.t()]
  def confident_beliefs(state, min_confidence \\ 0.5) do
    state.beliefs
    |> Map.values()
    |> Enum.filter(&(&1.confidence >= min_confidence))
  end

  @doc """
  Gets the output from a specific level.
  """
  @spec get_level_output(t(), level()) :: {:ok, term()} | :not_processed
  def get_level_output(state, level) do
    case Map.get(state.level_states, level) do
      %{processed: true, output: output} -> {:ok, output}
      _ -> :not_processed
    end
  end

  @doc """
  Checks if a specific level has been processed.
  """
  @spec level_processed?(t(), level()) :: boolean()
  def level_processed?(state, level) do
    case Map.get(state.level_states, level) do
      %{processed: true} -> true
      _ -> false
    end
  end

  @doc """
  Returns all consciousness indicators.
  """
  @spec consciousness_indicators() :: [consciousness_indicator()]
  def consciousness_indicators, do: @consciousness_indicators

  @doc """
  Serializes the epistemic state to a map.
  """
  @spec to_map(t()) :: map()
  def to_map(state) do
    %{
      id: state.id,
      created_at: DateTime.to_iso8601(state.created_at),
      updated_at: state.updated_at && DateTime.to_iso8601(state.updated_at),
      belief_count: map_size(state.beliefs),
      contradiction_count: length(state.contradictions),
      uncertainty_count: length(state.uncertainties),
      absence_count: length(state.absences),
      consciousness_score: consciousness_score(state),
      emergence_level: emergence_level(state),
      attractor_class: state.attractor_class,
      convergence_score: state.convergence_score,
      stability_score: state.stability_score,
      recursion_depth: state.recursion_depth,
      processed_levels: Map.keys(state.level_states)
    }
  end

  # Private functions

  defp generate_id do
    "eps-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp initialize_consciousness_indicators do
    Map.new(@consciousness_indicators, fn indicator -> {indicator, 0.0} end)
  end

  defp normalize_level(:infinity), do: 13
  defp normalize_level(level) when is_integer(level), do: level
end

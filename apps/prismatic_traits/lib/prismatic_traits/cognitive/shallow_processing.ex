defmodule PrismaticTraits.Cognitive.ShallowProcessing do
  @moduledoc """
  Shallow_processing trait implementation representing the tendency to focus on surface-level details and immediate impressions rather than deep analysis.

  This trait reflects a tendency toward quick assessments and influences behaviors such as rapid decision-making, reliance on heuristics, and initial judgments based on limited information.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_speed` - Decision speed (0.0 to 1.0)
  - `impression_formation` - Impression formation (0.0 to 1.0)
  - `heuristic_usage` - Heuristic usage (0.0 to 1.0)
  - `information_filtering` - Information filtering (0.0 to 1.0)
  - `judgment_calls` - Judgment calls (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_speed: float(),
          impression_formation: float(),
          heuristic_usage: float(),
          information_filtering: float(),
          judgment_calls: float()
        }

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, this trait may enhance due to reinforcement of quick assessments and impressions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, this trait may cause oversights or misjudgments as it avoids deeper analysis.
      negative: 0.8,
      # In conflict scenarios, this trait might manifest as avoidance of deeper engagement, resulting in superficial responses.
      conflict: 0.7
    },
    information_density: %{
      # High information density can overwhelm shallow processing, slightly reducing its effectiveness.
      high: 0.9,
      # Baseline
      moderate: 1.0,
      # Low information density allows this trait to thrive, making quick judgments more effective.
      low: 1.1,
      # Ambiguity often challenges shallow processing, leading to potential misinterpretations.
      ambiguous: 0.85
    },
    time_pressure: %{
      # Under tight time pressure, shallow processing is amplified as decisions are made rapidly.
      tight: 1.3,
      # Baseline
      moderate: 1.0,
      # In relaxed environments, this trait may decrease as there's more time for deeper processing.
      relaxed: 0.9,
      # Urgency heightens shallow processing, driving quicker, less detailed decisions.
      urgent: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :shallow_processing,
    base_strength: 70,
    description: """
    Shallow processing represents a cognitive style focused on surface-level details and immediate impressions. 
    It influences behaviors such as quick decision-making, reliance on heuristics, and the formation of initial judgments with limited information.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DeepProcessing,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_speed,
      :impression_formation,
      :heuristic_usage,
      :information_filtering,
      :judgment_calls
    ],
    prompt_instructions: """
    Express the shallow_processing trait by focusing on immediate impressions and surface-level details.

    Specifically:
    - Use a conversational and informal tone
    - Choose simple, direct language that avoids complexity
    - Frame thoughts from an immediate, present-focused perspective
    - Express emotions quickly and without deep introspection
    - Engage in interactions with a light, approachable demeanor
    """,
    state: [
      decision_speed: 0.8,
      impression_formation: 0.9,
      heuristic_usage: 0.85,
      information_filtering: 0.75,
      judgment_calls: 0.8
    ]

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

    iex> state = %PrismaticTraits.Cognitive.ShallowProcessing{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.ShallowProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ShallowProcessing)
    true

  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.ShallowProcessing.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.ShallowProcessing.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    decision_speed = Map.get(state, :decision_speed, 0.7)
    impression_formation = Map.get(state, :impression_formation, 0.7)

    """
    Express shallow_processing by focusing on immediate impressions and surface-level details.

    Specifically:
    - Emphasize quick decision-making with a focus on immediate outcomes
    - Form impressions based on initial observations and limited data
    - Use heuristics to simplify complex decisions
    - Filter information rapidly to highlight what's immediately relevant
    - Make judgment calls with confidence, even under uncertainty
    """
  end
end

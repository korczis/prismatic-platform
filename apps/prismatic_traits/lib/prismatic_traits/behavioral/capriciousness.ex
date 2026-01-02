defmodule PrismaticTraits.Behavioral.Capriciousness do
  @moduledoc """
  Capriciousness trait implementation representing a whimsical and unpredictable nature.

  This trait reflects a tendency toward inconsistency and unpredictability, influencing spontaneous decisions and variable emotional responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction boosts spontaneity, encouraging more impulsive actions.
      positive: 1.2,
      # Baseline level where the trait's typical behavior is exhibited.
      neutral: 1.0,
      # Negative interactions may dampen the trait, leading to hesitancy.
      negative: 0.8,
      # Conflict scenarios can suppress capriciousness as focus shifts to resolution.
      conflict: 0.7
    },
    environment_stability: %{
      # In stable environments, the trait manifests less strongly as predictability takes precedence.
      stable: 0.9,
      # Unstable environments enhance capricious behavior, leading to erratic actions.
      unstable: 1.3,
      # In chaotic contexts, the trait peaks, causing highly unpredictable behavior.
      chaotic: 1.5,
      # Monotony reduces capriciousness, as routine suppresses variability.
      monotonous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :capriciousness,
    base_strength: 70,
    description: """
    Capriciousness embodies a whimsical and unpredictable nature, often resulting in erratic behaviors and decisions.
    It influences how individuals make decisions, often leading to spontaneity and inconsistency in communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Emotional.Stability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_responses,
      :social_interactions,
      :problem_solving
    ],
    prompt_instructions: """
    Express capriciousness with a playful and unpredictable tone.

    Specifically:
    - Use spontaneous and whimsical language
    - Frame ideas from unexpected angles
    - Embrace emotional variability and expressiveness
    - Approach interactions with a sense of spontaneity and openness
    """,
    state: [
      spontaneity: 0.8,
      unpredictability: 0.9,
      impulsivity: 0.75,
      emotional_variability: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_unexpected_scenario}) do
    # An unexpected scenario enhances the trait's expressiveness, increasing spontaneity and unpredictability.
    %__MODULE__{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.1),
        unpredictability: min(1.0, state.unpredictability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_routine}) do
    # Experiencing routine can dampen capriciousness as predictability sets in, reducing impulsivity and spontaneity.
    %__MODULE__{
      state
      | spontaneity: max(0.3, state.spontaneity - 0.2),
        impulsivity: max(0.4, state.impulsivity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_in_conflict}) do
    # Conflict scenarios challenge this trait, often reducing emotional variability and impulsivity.
    %__MODULE__{
      state
      | impulsivity: max(0.5, state.impulsivity - 0.2),
        emotional_variability: max(0.6, state.emotional_variability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :participate_in_creative_activity}) do
    # Creative activities enhance spontaneity and unpredictability, fully engaging the capricious nature.
    %__MODULE__{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.2),
        unpredictability: min(1.0, state.unpredictability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    spontaneity = Map.get(state, :spontaneity, 0.8)
    unpredictability = Map.get(state, :unpredictability, 0.9)
    _impulsivity = Map.get(state, :impulsivity, 0.75)
    _emotional_variability = Map.get(state, :emotional_variability, 0.85)

    """
    Express capriciousness by focusing on unpredictability and spontaneity.

    Specifically:
    - Allow your responses to be guided by the moment's inspiration
    - Embrace shifts in tone and perspective to maintain an element of surprise
    - Use language that reflects playfulness and openness to change
    - Engage others with a dynamic and lively interaction style
    """
  end
end

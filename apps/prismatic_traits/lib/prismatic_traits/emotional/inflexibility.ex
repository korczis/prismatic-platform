defmodule PrismaticTraits.Emotional.Inflexibility do
  @moduledoc """
  Inflexibility trait implementation representing a rigid emotional state resistant to change.

  This trait reflects a tendency toward consistency and predictability and influences how an individual responds to unexpected changes or challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions help maintain stability, which aligns with inflexibility.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to increased resistance to change.
      negative: 0.8,
      # Conflict often reinforces rigid thinking and defensive behavior.
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions align with the desire for predictable outcomes.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity may cause stress and resistance due to uncertainty.
      complex: 0.9,
      # Ambiguity can provoke defensive rigidity and discomfort.
      ambiguous: 0.8
    },
    environmental_change: %{
      # Stability supports the trait's preference for consistency.
      stable: 1.2,
      # Baseline
      mild_change: 1.0,
      # Significant change challenges the trait's core.
      significant_change: 0.7,
      # Chaos leads to heightened inflexibility and withdrawal.
      chaotic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :inflexibility,
    base_strength: 70,
    description: """
    Emotional inflexibility refers to a consistent emotional state resistant to change and unpredictability.
    It influences behaviors such as adherence to routines, preference for familiar scenarios, and a tendency towards defensive communication styles when faced with unexpected events.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Behavioral.RoutineOriented
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Adaptability,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_resilience,
      :communication_style,
      :conflict_resolution,
      :adaptability
    ],
    prompt_instructions: """
    Express inflexibility by emphasizing consistency and resistance to change.

    Specifically:
    - Use firm and resolute language
    - Choose words that imply stability and certainty
    - Frame situations with a focus on maintaining control
    - Express emotions with a controlled and measured tone
    - Approach interactions with an emphasis on predictable outcomes
    """,
    state: [
      consistency: 0.8,
      adaptability: 0.3,
      emotional_resilience: 0.6,
      change_acceptance: 0.4
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change challenges the trait, increasing resistance and reducing adaptability.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.2),
        change_acceptance: max(0.2, state.change_acceptance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement enhances emotional resilience and consistency.
    %__MODULE__{
      state
      | consistency: min(1.0, state.consistency + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict tends to solidify inflexible responses, lowering adaptability.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    consistency = Map.get(state, :consistency, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.5)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    _change_acceptance = Map.get(state, :change_acceptance, 0.5)

    """
    Express inflexibility by emphasizing consistency and stability in responses.

    Specifically:
    - Maintain a steady and assured tone
    - Use language that reinforces predictability and order
    - Highlight the importance of established routines and frameworks
    - Demonstrate emotional resilience by handling stress with calmness
    - Engage in interactions with a focus on maintaining equilibrium and control
    """
  end
end

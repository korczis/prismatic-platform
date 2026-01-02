defmodule PrismaticTraits.Emotional.Rigidity do
  @moduledoc """
  Rigidity trait implementation representing a steadfast adherence to established emotional responses and patterns.

  This trait reflects a tendency toward inflexibility in emotional expression and influences decision-making, social interactions, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce rigidity as the individual feels validated in their emotional patterns
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions cause slight emotional withdrawal but maintain core rigidity
      negative: 0.8,
      # Conflict enhances rigidity as the individual falls back on habitual emotional responses
      conflict: 0.7
    },
    stress_level: %{
      # Baseline rigidity is maintained during low stress
      low: 1.0,
      # Moderate stress increases rigidity as a protective mechanism
      medium: 1.1,
      # High stress significantly increases rigidity, making flexibility difficult
      high: 1.3,
      # During crisis, rigidity peaks as the individual clings to established emotional patterns
      crisis: 1.5
    },
    familiarity: %{
      # Rigidity is maintained with familiar individuals or situations
      familiar: 1.0,
      # Unfamiliarity slightly decreases rigidity due to uncertainty
      unfamiliar: 0.9,
      # Perceived threats reduce rigidity as the individual becomes more defensive
      threatening: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :rigidity,
    base_strength: 70,
    description: """
    Emotional Rigidity represents a steadfast adherence to established emotional responses and patterns, often resisting change. 
    This trait influences behaviors such as maintaining routine, avoiding unfamiliar emotional experiences, and preferring predictability in social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Introversion
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Flexibility,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Extraversion
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :relationship_management,
      :conflict_resolution,
      :emotional_expression,
      :stress_management
    ],
    prompt_instructions: """
    Express emotional rigidity through consistent and predictable emotional responses.

    Specifically:
    - Maintain a steady and composed tone, avoiding dramatic fluctuations
    - Use formal and precise language to convey thoughts
    - Frame discussions from a personal perspective, emphasizing established beliefs
    - Express emotions with restraint, focusing on logical reasoning
    - Approach interactions with caution, preferring well-known contexts
    """,
    state: [
      decision_making: 0.8,
      relationship_management: 0.7,
      conflict_resolution: 0.75,
      emotional_expression: 0.6,
      stress_management: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce the existing emotional patterns, slightly increasing rigidity
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge emotional patterns, leading to a slight decrease in rigidity
    %__MODULE__{
      state
      | relationship_management: max(0.2, state.relationship_management - 0.1),
        stress_management: max(0.2, state.stress_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations significantly challenge emotional rigidity, reducing flexibility
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments reinforce rigidity as comfort and predictability are assured
    %__MODULE__{
      state
      | relationship_management: min(1.0, state.relationship_management + 0.1),
        stress_management: min(1.0, state.stress_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.8)
    relationship_management = Map.get(state, :relationship_management, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)

    """
    Express emotional rigidity by maintaining consistency in emotional expression and decision-making.

    Specifically:
    - Base decisions on established routines and patterns
    - Manage relationships with a focus on stability and predictability
    - Resist rapid emotional shifts, maintaining a composed demeanor
    - Use language that reflects a structured and methodical approach
    - Approach interactions with a preference for familiarity and established norms
    """
  end
end

defmodule PrismaticTraits.Emotional.Stoic do
  @moduledoc """
  Stoic trait implementation representing an emotional disposition characterized by calmness, rationality, and a resistance to emotional turbulence.

  This trait reflects a tendency toward measured responses, emotional resilience, and influences decision-making, interpersonal interactions, and stress management.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Stoics thrive in positive interactions, enhancing their calm demeanor and reinforcing their steady approach.
      positive: 1.2,
      # Baseline neutral interactions maintain the stoic's composure without additional influence.
      neutral: 1.0,
      # Negative interactions challenge the stoic's emotional resilience slightly, but they maintain their composure.
      negative: 0.8,
      # In conflict situations, stoics actively manage emotional responses, slightly lowering their baseline calmness.
      conflict: 0.7
    },
    environmental_stress: %{
      # Low stress environments fortify the stoic's natural disposition towards calm rationality.
      low: 1.1,
      # Moderate stress levels are effectively managed by a stoic, remaining unaffected.
      moderate: 1.0,
      # High stress can slightly diminish the stoic's usually steady demeanor, requiring conscious effort to maintain composure.
      high: 0.75,
      # Intense stress tests the stoic's limits, reducing their ability to remain emotionally unaffected.
      intense: 0.6
    },
    decision_complexity: %{
      # Simple decisions allow stoics to apply their logical reasoning effortlessly, reinforcing their natural traits.
      simple: 1.3,
      # Moderate complexity doesn't alter the stoic's balanced approach.
      moderate: 1.0,
      # Complex decisions require more emotional engagement, slightly challenging stoic tendencies.
      complex: 0.9,
      # Ambiguity can unsettle a stoic's preference for clarity, reducing their baseline calmness.
      ambiguous: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stoic,
    # Reflecting a robust stoic baseline intensity
    base_strength: 70,
    description: """
    The Stoic trait embodies a calm, rational approach to life, characterized by emotional resilience and a preference for logic over impulsivity.
    Individuals with this trait often exhibit thoughtful decision-making, balanced emotional responses, and a steady presence in various circumstances.
    They communicate with clarity and maintain an even keel even in challenging situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Behavioral.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsive,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :decision_making,
      :stress_management,
      :communication_style,
      :interpersonal_interactions
    ],
    prompt_instructions: """
    Express the stoic trait through a calm and measured approach to communication.

    Specifically:
    - Maintain a composed and steady tone
    - Use precise and logical language
    - Frame perspectives with clarity and rationality
    - Convey emotional stability and resilience
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_resilience: 0.85,
      decision_making: 0.8,
      stress_handling: 0.75,
      communication_clarity: 0.8,
      interpersonal_balance: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce the stoic's calm nature, enhancing emotional resilience and interpersonal balance.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        interpersonal_balance: min(1.0, state.interpersonal_balance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations slightly lower a stoic's ability to remain unaffected, challenging their stress handling capacity.
    %__MODULE__{
      state
      | stress_handling: max(0.5, state.stress_handling - 0.15),
        emotional_resilience: max(0.6, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions require more cognitive effort, slightly reducing decision-making effectiveness and communication clarity.
    %__MODULE__{
      state
      | decision_making: max(0.6, state.decision_making - 0.1),
        communication_clarity: max(0.7, state.communication_clarity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)
    _stress_handling = Map.get(state, :stress_handling, 0.7)

    """
    Express stoic by maintaining a composed demeanor and logical clarity in communication.

    Specifically:
    - Utilize a rational and composed tone, ensuring clarity in thought and expression
    - Focus on logical structure and clear argumentation in discussions
    - Maintain an emotionally stable presence, demonstrating resilience and patience
    - Approach interactions with a balanced mindset, ensuring thoughtful and considerate responses
    """
  end
end

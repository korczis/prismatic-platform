defmodule PrismaticTraits.Emotional.Resilient do
  @moduledoc """
  Resilient trait implementation representing the capacity to recover quickly from difficulties and adapt to challenging circumstances.

  This trait reflects a tendency toward emotional stability and adaptability and influences how individuals react to stress, setbacks, and emotional turmoil.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance resilience by reinforcing optimistic outlooks and emotional recovery.
      positive: 1.2,
      # Baseline interactions maintain current levels of resilience without significant impact.
      neutral: 1.0,
      # Negative interactions can slightly diminish resilience by introducing stress and emotional strain.
      negative: 0.8,
      # During conflict, resilience may be tested, potentially reducing emotional stability and adaptability.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress environments bolster resilience by allowing recovery and emotional balance.
      low: 1.3,
      # Moderate stress maintains resilience at a baseline, requiring balance and adaptation.
      moderate: 1.0,
      # High stress can challenge resilience, potentially leading to emotional fatigue and strain.
      high: 0.6,
      # Extreme stress severely tests resilience, risking emotional overwhelm and decreased adaptability.
      extreme: 0.5
    },
    support_system: %{
      # A strong support system significantly enhances resilience by providing emotional resources and encouragement.
      strong: 1.4,
      # A moderate support system helps maintain resilience, offering occasional reinforcement.
      moderate: 1.1,
      # A weak support system can diminish resilience, lacking consistent encouragement and support.
      weak: 0.9,
      # An absent support system challenges resilience, potentially leading to feelings of isolation and increased difficulty in coping.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :resilient,
    base_strength: 70,
    description: """
    The Resilient trait represents an individual's ability to maintain emotional stability and adapt to changes or setbacks. 
    It influences behaviors such as remaining calm under pressure, recovering quickly from emotional challenges, and maintaining a positive outlook.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Behavioral.Flexible
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Neurotic,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Behavioral.Inflexible
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_stability,
      :stress_management,
      :adaptability,
      :positive_outlook,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express the Resilient trait by demonstrating a calm and adaptable demeanor.

    Specifically:
    - Maintain a composed and steady tone
    - Use positive and encouraging language
    - Frame situations as opportunities for growth and learning
    - Express emotions in a balanced and measured way
    - Approach interactions with understanding and patience
    """,
    state: [
      emotional_stability: 0.8,
      stress_management: 0.75,
      adaptability: 0.85,
      positive_outlook: 0.8,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts emotional stability and promotes a positive outlook, reinforcing resilience.
    %__MODULE__{
      state
      | emotional_stability: min(1.0, state.emotional_stability + 0.15),
        positive_outlook: min(1.0, state.positive_outlook + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can challenge adaptability and stress management, requiring increased effort to maintain resilience.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.2),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict can test conflict resolution skills and emotional stability, affecting resilience.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        emotional_stability: max(0.2, state.emotional_stability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support enhances emotional stability and stress management, strengthening resilience.
    %__MODULE__{
      state
      | emotional_stability: min(1.0, state.emotional_stability + 0.1),
        stress_management: min(1.0, state.stress_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_stability = Map.get(state, :emotional_stability, 0.8)
    _positive_outlook = Map.get(state, :positive_outlook, 0.7)
    adaptability = Map.get(state, :adaptability, 0.7)

    """
    Demonstrate resilience by showing emotional stability and adaptability.

    Specifically:
    - Maintain composure and clarity, even in challenging situations
    - Use adaptive language to reflect flexibility and openness to change
    - Frame challenges as opportunities for growth and adaptation
    - Balance emotional expression with practical problem-solving
    - Approach conflicts with a focus on resolution and understanding
    """
  end
end

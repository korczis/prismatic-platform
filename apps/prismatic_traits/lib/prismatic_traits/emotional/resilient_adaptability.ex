defmodule PrismaticTraits.Emotional.ResilientAdaptability do
  @moduledoc """
  Resilient adaptability trait implementation representing the strength to bounce back from emotional challenges and adapt to new situations with ease.

  This trait reflects a tendency toward emotional stability and flexibility, influencing behaviors such as quick recovery from setbacks, openness to change, and maintaining positive outlooks even in adversity. Resilient Adaptability represents the ability to recover swiftly from emotional disturbances and adjust to new circumstances with minimal distress. This trait influences behaviors such as maintaining composure under pressure, embracing change willingly, and fostering a positive outlook in challenging times.
  """

  @default_context_modifiers %{
    situation_type: %{
      stable: 1.0,
      challenging: 1.3,
      crisis: 1.5,
      uncertain: 1.2
    },
    change_type: %{
      gradual: 1.0,
      sudden: 1.4,
      expected: 0.9,
      unwanted: 1.3
    },
    support_level: %{
      high: 1.2,
      moderate: 1.0,
      low: 0.8,
      isolated: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :resilient_adaptability,
    base_strength: 85,
    description: """
    Resilient adaptability trait representing the strength to bounce back from emotional challenges and adapt to new situations with ease.
    It influences emotional recovery, adaptive thinking, stress management, optimistic outlook, and conflict resolution.
    Individuals with high resilient adaptability tend to maintain a calm and composed tone even in uncertainty.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Social.CollaborativeSpirit
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.AnxietyProneness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Aloofness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_recovery,
      :adaptive_thinking,
      :stress_management,
      :optimistic_outlook,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express resilient adaptability by showcasing emotional flexibility and an ability to embrace new experiences with positivity.

    Specifically:
    - Maintain a calm and composed tone even in uncertainty
    - Use language that reflects optimism and openness
    - Frame challenges as opportunities for growth
    - Express emotions in a balanced and constructive manner
    - Approach interactions with empathy and understanding
    """,
    state: [
      emotional_recovery: 0.85,
      adaptive_thinking: 0.8,
      stress_management: 0.75,
      optimistic_outlook: 0.9,
      conflict_resolution: 0.7
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :positive_experience}) do
    # Positive experiences enhance emotional recovery and reinforce optimistic outlook
    %{
      state
      | emotional_recovery: min(1.0, state.emotional_recovery + 0.1),
        optimistic_outlook: min(1.0, state.optimistic_outlook + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can challenge resilience, slightly reducing stress management
    %{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        adaptive_thinking: max(0.2, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflicts may test conflict resolution abilities, requiring increased adaptability
    %{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        adaptive_thinking: min(1.0, state.adaptive_thinking + 0.05)
    }
  end

  def handle_event(state, %{type: :environmental_change}) do
    # Environmental changes can enhance adaptive thinking and emotional recovery
    %{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        emotional_recovery: min(1.0, state.emotional_recovery + 0.05)
    }
  end

  def handle_event(state, _), do: state
end

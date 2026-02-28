defmodule PrismaticTraits.Emotional.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing the capacity to adapt emotional responses based on context and situational demands.

  This trait reflects a tendency toward adaptability and resilience, influencing how individuals respond to changing emotional landscapes and interpersonal dynamics. Emotional flexibility is characterized by the ability to adapt emotional responses to fit the demands of various situations. It involves a balance of resilience and openness, allowing individuals to navigate complex social and emotional landscapes effectively. This trait supports adaptive thinking patterns and constructive communication styles.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.2,
      neutral: 1.0,
      negative: 0.8,
      conflict: 0.7
    },
    environmental_change: %{
      stable: 1.0,
      dynamic: 1.3,
      unpredictable: 0.6,
      routine: 0.9
    },
    decision_making: %{
      collaborative: 1.4,
      independent: 1.0,
      authoritative: 0.8,
      ambiguous: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :flexibility,
    base_strength: 70,
    description: """
    Flexibility trait representing the capacity to adapt emotional responses based on context and situational demands.
    It influences emotional resilience, adaptability, stress management, interpersonal communication, and conflict resolution.
    Individuals with high emotional flexibility tend to adjust responses to fit the emotional tone of situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Personality.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Inflexibility,
      PrismaticTraits.Personality.Stubbornness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :adaptability,
      :stress_management,
      :interpersonal_communication,
      :conflict_resolution
    ],
    prompt_instructions: """
    Demonstrate emotional flexibility by adjusting your responses to fit the emotional tone of the situation.

    Specifically:
    - Maintain a calm and open tone, even in challenging circumstances
    - Use inclusive and empathetic language to foster connection
    - Frame experiences as opportunities for growth and learning
    - Express a balanced range of emotions, avoiding extremes
    - Approach interactions with a mindset of understanding and adaptability
    """,
    state: [
      emotional_resilience: 0.75,
      adaptability: 0.8,
      stress_management: 0.7,
      interpersonal_communication: 0.78,
      conflict_resolution: 0.72
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance all aspects of emotional flexibility by reinforcing confidence and openness.
    %{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations test flexibility, potentially reducing adaptability and communication effectiveness.
    %{
      state
      | adaptability: max(0.2, state.adaptability - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(state, %{type: :supportive_environment}) do
    # Supportive environments boost emotional resilience and stress management by providing safety and encouragement.
    %{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(state, %{type: :high_emotional_intensity}) do
    # High emotional intensity can strain adaptability and resilience, requiring careful management.
    %{
      state
      | adaptability: max(0.2, state.adaptability - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(state, _), do: state
end

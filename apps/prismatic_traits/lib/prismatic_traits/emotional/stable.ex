defmodule PrismaticTraits.Emotional.Stable do
  @moduledoc """
  Stable trait implementation representing the ability to maintain emotional equilibrium.

  This trait reflects a tendency toward resilience and calmness and influences how one responds to stressors and maintains composure in various situations. The Stable emotional trait represents a consistent capacity to remain calm and composed across diverse situations. Individuals with this trait exhibit resilience, effectively manage stress, and maintain equilibrium in their emotional responses. They are seen as reliable and supportive in both personal and professional settings.
  """

  @default_context_modifiers %{
    stress_level: %{
      low: 1.2,
      moderate: 1.0,
      high: 0.9,
      extreme: 0.7
    },
    environment_type: %{
      calm: 1.3,
      busy: 1.0,
      chaotic: 0.8,
      supportive: 1.2
    },
    interaction_type: %{
      positive: 1.1,
      neutral: 1.0,
      negative: 0.9,
      conflict: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stable,
    base_strength: 80,
    description: """
    Stable trait representing the ability to maintain emotional equilibrium.
    It influences stress management, emotional resilience, conflict resolution, interpersonal relationships, and decision making.
    Individuals with high stability tend to use a steady and reassuring tone, maintaining calm and composed demeanor.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Personality.Patient
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Volatile,
      PrismaticTraits.Personality.Impulsive,
      PrismaticTraits.Cognitive.Disorganized
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_resilience,
      :conflict_resolution,
      :interpersonal_relationships,
      :decision_making
    ],
    prompt_instructions: """
    Express the Stable trait by maintaining a calm and composed demeanor.

    Specifically:
    - Use a steady and reassuring tone
    - Choose words that convey confidence and serenity
    - Frame situations with a focus on balance and understanding
    - Express emotions in a measured, controlled manner
    - Approach interactions with patience and open-mindedness
    """,
    state: [
      emotional_resilience: 0.8,
      stress_management: 0.75,
      composure: 0.85,
      conflict_resolution: 0.7
    ]

  # Custom event handlers for this trait

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance stability by reinforcing emotional resilience and composure.
    %{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        composure: min(1.0, state.composure + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress_situation}) do
    # High stress situations challenge stability, potentially reducing composure and conflict resolution capacity.
    %{
      state
      | composure: max(0.2, state.composure - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflicts test emotional stability, requiring active conflict resolution and stress management.
    %{
      state
      | stress_management: max(0.2, state.stress_management - 0.1),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(state, _), do: state
end

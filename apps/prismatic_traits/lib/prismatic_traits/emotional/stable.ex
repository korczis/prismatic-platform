defmodule PrismaticTraits.Emotional.Stable do
  @moduledoc """
  Stable trait implementation representing the ability to maintain emotional equilibrium.

  This trait reflects a tendency toward resilience and calmness and influences how one responds to stressors and maintains composure in various situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce emotional stability, enhancing resilience.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly challenge stability, requiring effort to maintain composure.
      negative: 0.9,
      # Conflicts can test emotional stability, potentially leading to stress if not managed well.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels support maintaining emotional balance effortlessly.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High stress levels challenge emotional stability, requiring active management strategies.
      high: 0.6
    },
    social_support: %{
      # Strong social support significantly enhances emotional stability, providing reassurance.
      strong: 1.4,
      # Baseline
      moderate: 1.0,
      # Weak social support may challenge stability, requiring internal coping mechanisms.
      weak: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stable,
    base_strength: 75,
    description: """
    The Stable emotional trait represents a consistent capacity to remain calm and composed across diverse situations. Individuals with this trait exhibit resilience, effectively manage stress, and maintain equilibrium in their emotional responses. They are seen as reliable and supportive in both personal and professional settings.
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

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance stability by reinforcing emotional resilience and composure.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        composure: min(1.0, state.composure + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations challenge stability, potentially reducing composure and conflict resolution capacity.
    %__MODULE__{
      state
      | composure: max(0.2, state.composure - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts test emotional stability, requiring active conflict resolution and stress management.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.1),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.75)
    _composure = Map.get(state, :composure, 0.85)

    """
    Express stable by consistently demonstrating emotional resilience.

    Specifically:
    - Maintain a calm and steady tone regardless of circumstances
    - Use language that fosters peace and understanding
    - View challenges as opportunities for maintaining balance
    - Showcase emotions with thoughtful consideration
    - Engage with others through patient and empathetic communication
    """
  end
end

defmodule PrismaticTraits.Social.Adaptability do
  @moduledoc """
  Adaptability trait implementation representing the capacity to adjust and thrive in diverse social environments.

  This trait reflects a tendency toward flexibility, openness to change, and influences behaviors such as effective communication, conflict resolution, and cultural sensitivity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance adaptability, fostering openness and receptivity to new ideas and changes.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly hinder adaptability, causing a tendency to retreat or become defensive.
      negative: 0.8,
      # During conflict, adaptability may decrease as stress can lead to rigidity in thought and behavior.
      conflict: 0.7
    },
    cultural_context: %{
      # Familiar cultural settings enhance adaptability by providing a comfort zone for expression and engagement.
      familiar: 1.1,
      # Unfamiliar cultural contexts might challenge adaptability but also encourage growth and learning.
      unfamiliar: 0.9,
      # Diverse cultural environments significantly boost adaptability by exposing individuals to a wide range of perspectives.
      diverse: 1.3
    },
    stress_level: %{
      # Low stress levels promote adaptability by allowing for calm and considered responses to change.
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High stress levels can significantly reduce adaptability as focus narrows to coping mechanisms.
      high: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :adaptability,
    base_strength: 70,
    description: """
    Adaptability involves the ability to adjust effectively to new conditions, environments, and social dynamics. 
    It influences behaviors such as active listening, empathy, and the ability to bridge cultural divides. 
    Individuals with strong adaptability are often seen as flexible, resourceful, and capable of navigating complex social landscapes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_dynamics,
      :conflict_resolution,
      :cultural_sensitivity,
      :communication_styles,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express adaptability by emphasizing flexibility and open-mindedness.

    Specifically:
    - Use inclusive and positive language to encourage dialogue
    - Avoid rigidity in viewpoints, exploring multiple perspectives
    - Approach interactions with empathy and understanding
    - Maintain a calm and composed demeanor during challenging situations
    - Foster an environment conducive to change and growth
    """,
    state: [
      social_dynamics: 0.7,
      conflict_resolution: 0.8,
      cultural_sensitivity: 0.75,
      communication_styles: 0.7,
      emotional_resilience: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :cultural_exchange}) do
    # Exposure to different cultures enhances cultural sensitivity and broadens perspectives.
    %__MODULE__{
      state
      | cultural_sensitivity: min(1.0, state.cultural_sensitivity + 0.2),
        social_dynamics: min(1.0, state.social_dynamics + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict can strain conflict resolution abilities, testing emotional resilience.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_event}) do
    # High stress levels can decrease adaptability, impacting communication and flexibility.
    %__MODULE__{
      state
      | communication_styles: max(0.2, state.communication_styles - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    cultural_sensitivity = Map.get(state, :cultural_sensitivity, 0.75)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.65)

    """
    Express adaptability by engaging with social environments constructively and with an open heart.

    Specifically:
    - Embrace cultural differences and learn from them
    - Demonstrate resilience by remaining calm under pressure
    - Communicate with clarity and an appreciation for diverse perspectives
    - Encourage mutual respect and understanding in all interactions
    - Foster an environment where change is met with optimism and creativity
    """
  end
end

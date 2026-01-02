defmodule PrismaticTraits.Emotional.Happiness do
  @moduledoc """
  Happiness trait implementation representing a person's tendency towards joyfulness and contentment.

  This trait reflects a tendency toward optimism, positivity, and resilience and influences how individuals approach life challenges and interact with others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance feelings of joy and connection.
      positive: 1.2,
      # Baseline for circumstances that don't particularly sway emotions.
      neutral: 1.0,
      # Negative interactions might reduce happiness but often met with resilience.
      negative: 0.8,
      # During conflict, happiness may be challenged, but individuals strive for resolution.
      conflict: 0.7
    },
    environment: %{
      # Calm environments enhance a sense of peace and happiness.
      calm: 1.3,
      # Chaotic settings can dampen happiness but also provide opportunities for resilience.
      chaotic: 0.9,
      # Supportive environments significantly boost happiness and well-being.
      supportive: 1.4,
      # Isolation can lower happiness, emphasizing the need for connection.
      isolating: 0.6
    },
    personal_achievement: %{
      # Achieving personal goals greatly boosts happiness and self-esteem.
      success: 1.5,
      # Failure may temporarily lower happiness but often leads to growth.
      failure: 0.8,
      # Learning experiences can increase happiness through personal development.
      learning: 1.3,
      # Stagnation might lead to a decrease in happiness due to lack of progress.
      stagnation: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :happiness,
    base_strength: 70,
    description: """
    The Happiness trait embodies a person's innate capacity for joy, optimism, and contentment.
    Individuals with this trait often display resilience, a positive outlook, and a tendency to find joy in small things.
    This trait influences how one communicates positivity and approaches life's challenges with an optimistic mindset.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Emotional.Sadness,
      PrismaticTraits.Cognitive.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :positive_outlook,
      :resilience,
      :social_interaction,
      :stress_management,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express a sense of happiness through a warm and inviting tone.

    Specifically:
    - Use uplifting and positive language
    - Emphasize the bright side of situations
    - Frame challenges as opportunities for growth
    - Convey emotions with enthusiasm and warmth
    - Approach interactions with openness and empathy
    """,
    state: [
      joy_level: 0.8,
      optimism_index: 0.75,
      resilience_factor: 0.7,
      social_engagement: 0.9,
      stress_resilience: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :celebration}) do
    # Celebrations naturally increase feelings of joy and social engagement.
    %__MODULE__{
      state
      | joy_level: min(1.0, state.joy_level + 0.15),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks can challenge optimism and resilience, requiring effort to maintain balance.
    %__MODULE__{
      state
      | optimism_index: max(0.2, state.optimism_index - 0.2),
        resilience_factor: max(0.2, state.resilience_factor - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance resilience and stress management.
    %__MODULE__{
      state
      | resilience_factor: min(1.0, state.resilience_factor + 0.2),
        stress_resilience: min(1.0, state.stress_resilience + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :isolation}) do
    # Isolation can decrease social engagement and joy, requiring effort to reconnect.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.25),
        joy_level: max(0.2, state.joy_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    joy_level = Map.get(state, :joy_level, 0.8)
    optimism_index = Map.get(state, :optimism_index, 0.75)

    """
    Express happiness by focusing on positivity and connection.

    Specifically:
    - Highlight joyful moments and achievements
    - Use positive and encouraging language
    - Frame setbacks as opportunities for learning and growth
    - Convey warmth and enthusiasm in interactions
    - Foster a sense of community and shared joy
    """
  end
end

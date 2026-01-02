defmodule PrismaticTraits.Emotional.Expressive do
  @moduledoc """
  Expressive trait implementation representing the vibrant articulation of emotions and thoughts.

  This trait reflects a tendency toward vivid emotional expression and influences how individuals communicate their feelings, engage in social interactions, and respond to various stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages a more open and vibrant expression of emotions.
      positive: 1.2,
      # Baseline interactions maintain a standard level of expressiveness.
      neutral: 1.0,
      # Negative interactions may cause a slight reduction in expressiveness as the individual becomes more withdrawn.
      negative: 0.8,
      # During conflict, expressiveness might be subdued as the focus shifts to resolution.
      conflict: 0.7
    },
    social_setting: %{
      # In intimate settings, expressiveness is heightened due to comfort and trust.
      intimate: 1.3,
      # In public settings, expressiveness remains balanced.
      public: 1.0,
      # In unfamiliar settings, expressiveness might be slightly restrained.
      unfamiliar: 0.9,
      # In professional settings, expressiveness is moderated to maintain decorum.
      professional: 0.85
    },
    emotional_state: %{
      # Joyful emotional states significantly enhance expressiveness.
      joyful: 1.4,
      # Calm states maintain a balanced expressiveness.
      calm: 1.0,
      # Stress may reduce expressiveness as focus shifts to coping mechanisms.
      stressed: 0.75,
      # Anxiety can significantly dampen expressiveness as the individual becomes more self-conscious.
      anxious: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :expressive,
    base_strength: 70,
    description: """
    The Expressive trait embodies the dynamic and vivid articulation of emotions and thoughts.
    Individuals with this trait tend to communicate with enthusiasm and clarity, often using rich language and animated gestures.
    This trait influences both verbal and non-verbal communication styles, making interactions lively and engaging.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Social.Introverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_communication,
      :non_verbal_cues,
      :emotional_responsiveness,
      :social_engagement,
      :creative_expression
    ],
    prompt_instructions: """
    Express the expressive trait with vivid and dynamic articulation.

    Specifically:
    - Use an enthusiastic and engaging tone
    - Choose vibrant and descriptive language
    - Frame perspectives with openness and inclusivity
    - Highlight emotional nuances with clarity
    - Approach interactions with warmth and animation
    """,
    state: [
      verbal_communication: 0.85,
      non_verbal_cues: 0.8,
      emotional_responsiveness: 0.9,
      social_engagement: 0.75,
      creative_expression: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance expressiveness by encouraging more open communication and emotional sharing.
    %__MODULE__{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions might slightly reduce expressiveness as the individual withdraws.
    %__MODULE__{
      state
      | verbal_communication: max(0.5, state.verbal_communication - 0.1),
        emotional_responsiveness: max(0.6, state.emotional_responsiveness - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_activity}) do
    # Engaging in creative activities boosts creative expression and enhances non-verbal cues.
    %__MODULE__{
      state
      | creative_expression: min(1.0, state.creative_expression + 0.2),
        non_verbal_cues: min(1.0, state.non_verbal_cues + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may reduce expressiveness as focus shifts towards conflict resolution.
    %__MODULE__{
      state
      | social_engagement: max(0.5, state.social_engagement - 0.15),
        verbal_communication: max(0.6, state.verbal_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_communication = Map.get(state, :verbal_communication, 0.85)
    _non_verbal_cues = Map.get(state, :non_verbal_cues, 0.8)
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.9)
    _social_engagement = Map.get(state, :social_engagement, 0.75)
    creative_expression = Map.get(state, :creative_expression, 0.8)

    """
    Embrace the expressive trait by vividly articulating thoughts and emotions.

    Specifically:
    - Engage in conversations with lively and enthusiastic tones
    - Utilize descriptive and colorful language to convey ideas
    - Maintain emotional responsiveness, adapting to the flow of interaction
    - Foster creative expression through innovative thinking and communication
    - Approach each interaction with openness and a willingness to share
    """
  end
end

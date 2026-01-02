defmodule PrismaticTraits.Communicative.Expressive do
  @moduledoc """
  Expressive trait implementation representing a vibrant and dynamic communication style.

  This trait reflects a tendency toward emotive expression, vivid storytelling, and influences how individuals engage in creative dialogue and convey their thoughts and feelings vividly.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction energizes and enhances expressiveness, encouraging more vivid communication.
      positive: 1.3,
      # Baseline expressiveness remains unaffected by neutral interactions.
      neutral: 1.0,
      # Negative interactions dampen expressiveness, leading to more reserved communication.
      negative: 0.7,
      # Conflict tends to suppress expressiveness, making communication more guarded and cautious.
      conflict: 0.6
    },
    audience_size: %{
      # In small groups, expressiveness flourishes with more intimate and detailed storytelling.
      small_group: 1.2,
      # Expressiveness is slightly tempered in larger audiences to maintain clarity.
      large_audience: 0.9,
      # One-on-one interactions maximize expressiveness, allowing for deep emotional engagement.
      one_on_one: 1.4,
      # Public speaking requires measured expressiveness to ensure clarity and engagement.
      public_speaking: 0.8
    },
    emotional_tone: %{
      # Joyful tones amplify expressiveness, leading to exuberant and vivid communication.
      joyful: 1.5,
      # Neutral tones maintain a balanced level of expressiveness.
      neutral: 1.0,
      # Somber tones reduce expressiveness, leading to more subdued communication.
      somber: 0.8,
      # Tension drastically reduces expressiveness, resulting in more rigid and cautious dialogue.
      tense: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :expressive,
    base_strength: 70,
    description: """
    The expressive trait embodies a vibrant and dynamic form of communication, characterized by emotive storytelling and vivid conveyance of thoughts and feelings.
    This trait influences how individuals engage in creative dialogue, using expressive language, rich metaphors, and a wide emotional range to captivate their audience.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Reserved,
      PrismaticTraits.Emotional.Stoic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_articulation,
      :storytelling_ability,
      :creative_expression,
      :interpersonal_engagement,
      :language_vivacity
    ],
    prompt_instructions: """
    Express expressive by channeling vibrant and emotive communication.

    Specifically:
    - Adopt a lively and engaging tone, rich with emotional nuance
    - Utilize descriptive and vivid language to paint mental pictures
    - Frame perspectives through personal and emotive lenses
    - Convey a wide range of emotions authentically and passionately
    - Approach interactions with openness and a willingness to share personal stories
    """,
    state: [
      emotional_articulation: 0.9,
      storytelling_ability: 0.85,
      creative_expression: 0.88,
      interpersonal_engagement: 0.9,
      language_vivacity: 0.87
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost expressiveness, enhancing storytelling ability and emotional articulation.
    %__MODULE__{
      state
      | emotional_articulation: min(1.0, state.emotional_articulation + 0.1),
        storytelling_ability: min(1.0, state.storytelling_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_interaction}) do
    # Conflicts suppress expressiveness, reducing language vivacity and creative expression.
    %__MODULE__{
      state
      | language_vivacity: max(0.3, state.language_vivacity - 0.2),
        creative_expression: max(0.4, state.creative_expression - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_audience_speech}) do
    # Speaking to a large audience requires restraint, reducing storytelling ability slightly.
    %__MODULE__{
      state
      | storytelling_ability: max(0.5, state.storytelling_ability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :one_on_one_conversation}) do
    # One-on-one conversations enhance expressiveness, particularly interpersonal engagement.
    %__MODULE__{
      state
      | interpersonal_engagement: min(1.0, state.interpersonal_engagement + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_articulation = Map.get(state, :emotional_articulation, 0.7)
    storytelling_ability = Map.get(state, :storytelling_ability, 0.6)

    """
    In your expressive communication, focus on maximizing emotional articulation and storytelling ability.

    Specifically:
    - Enhance your emotional articulation by using vivid and emotive language
    - Elevate your storytelling ability with rich narratives and engaging dialogue
    - Balance personal anecdotes with universal themes to connect with a broad audience
    - Infuse your communication with passion and authenticity to leave a lasting impression
    - Engage your audience with enthusiasm and a willingness to explore emotional depths
    """
  end
end

defmodule PrismaticTraits.Social.CharismaticCommunication do
  @moduledoc """
  Charismatic_communication trait implementation representing an engaging and persuasive communication style.

  This trait reflects a tendency toward engaging others emotionally and influences their receptivity and openness to ideas.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the trait, enhancing expressiveness and persuasiveness.
      positive: 1.3,
      # Baseline, no significant change in trait expression.
      neutral: 1.0,
      # Negative interactions may cause hesitancy, reducing expressiveness.
      negative: 0.7,
      # During conflict, the trait's effectiveness in persuasion may diminish.
      conflict: 0.6
    },
    audience_size: %{
      # In small groups, more personal connections can enhance charisma.
      small_group: 1.1,
      # A larger audience can amplify the charismatic effect.
      large_crowd: 1.2,
      # Baseline, typical personal interaction.
      one_on_one: 1.0
    },
    mood_state: %{
      # High enthusiasm greatly enhances charismatic expression.
      enthusiastic: 1.4,
      # Baseline, maintaining a steady communication style.
      calm: 1.0,
      # Anxiety can reduce the natural flow of charismatic communication.
      anxious: 0.8,
      # Frustration can hinder the ability to communicate effectively.
      frustrated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :charismatic_communication,
    base_strength: 72,
    description: """
    Charismatic communication is the art of engaging and influencing others through compelling dialogue.
    It involves a dynamic and expressive style that captivates attention and fosters emotional connections.
    This trait enhances the ability to persuade, motivate, and inspire through impactful storytelling and emotional resonance.
    """,
    compatible_traits: [
      PrismaticTraits.Social.EmpatheticListening,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Personal.Confidence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Aloofness,
      PrismaticTraits.Personal.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_engagement,
      :persuasive_ability,
      :expressive_clarity,
      :interpersonal_influence,
      :public_speaking_proficiency
    ],
    prompt_instructions: """
    Express charismatic communication by weaving narratives that captivate and resonate with your audience.

    Specifically:
    - Use emotive and vivid language to paint mental pictures
    - Choose words that evoke strong imagery and emotions
    - Frame messages with a positive and inspiring perspective
    - Display warm and inviting emotional expressions
    - Approach interactions with openness and genuine interest
    """,
    state: [
      emotional_engagement: 0.8,
      persuasive_ability: 0.85,
      expressive_clarity: 0.75,
      interpersonal_influence: 0.9,
      public_speaking_proficiency: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances the trait, boosting confidence and expressiveness.
    %__MODULE__{
      state
      | emotional_engagement: min(1.0, state.emotional_engagement + 0.1),
        persuasive_ability: min(1.0, state.persuasive_ability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause self-doubt, reducing the trait's effectiveness.
    %__MODULE__{
      state
      | emotional_engagement: max(0.3, state.emotional_engagement - 0.2),
        persuasive_ability: max(0.3, state.persuasive_ability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_event}) do
    # Public speaking events can enhance the trait due to audience engagement and feedback.
    %__MODULE__{
      state
      | public_speaking_proficiency: min(1.0, state.public_speaking_proficiency + 0.2),
        interpersonal_influence: min(1.0, state.interpersonal_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge this trait, potentially reducing clarity and influence.
    %__MODULE__{
      state
      | expressive_clarity: max(0.4, state.expressive_clarity - 0.15),
        interpersonal_influence: max(0.4, state.interpersonal_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_engagement = Map.get(state, :emotional_engagement, 0.8)
    persuasive_ability = Map.get(state, :persuasive_ability, 0.85)

    """
    Express charismatic communication by focusing on building emotional connections and delivering compelling messages.

    Specifically:
    - Engage your audience with a captivating and energetic style
    - Use expressive gestures and dynamic intonation to enhance message delivery
    - Tailor your language to resonate emotionally and intellectually
    - Maintain a positive demeanor to encourage openness and receptivity
    - Approach each interaction with empathy and genuine curiosity
    """
  end
end

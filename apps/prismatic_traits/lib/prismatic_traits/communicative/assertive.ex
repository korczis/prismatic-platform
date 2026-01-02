defmodule PrismaticTraits.Communicative.Assertive do
  @moduledoc """
  Assertive trait implementation representing a strong, confident communication style that expresses ideas and opinions directly and firmly.

  This trait reflects a tendency toward self-assuredness, clear articulation, and influences behaviors such as taking initiative in conversations, expressing opinions openly, and addressing conflicts head-on.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Assertive individuals thrive in positive interactions, increasing their confidence and willingness to express their ideas.
      positive: 1.2,
      # Baseline interaction where assertive traits are expressed in a balanced manner.
      neutral: 1.0,
      # In negative interactions, assertiveness may lead to defensive communication, slightly reducing the trait's effectiveness.
      negative: 0.8,
      # During conflict, assertive individuals may become overly dominant, potentially reducing the trait's effectiveness.
      conflict: 0.7
    },
    social_dynamics: %{
      # In supportive environments, assertiveness is encouraged, enhancing clarity and articulation.
      supportive: 1.3,
      # Competitiveness can sharpen assertive traits, leading to more decisive communication.
      competitive: 1.1,
      # Hierarchical contexts might slightly suppress assertiveness due to power dynamics.
      hierarchical: 0.9,
      # Collaboration boosts assertive expression as ideas are shared openly.
      collaborative: 1.2
    },
    emotional_state: %{
      # High confidence amplifies assertive communication, leading to more direct expression.
      confident: 1.4,
      # Anxiety can hinder assertive communication, leading to reduced expression.
      anxious: 0.7,
      # A neutral state maintains a balanced assertive expression.
      neutral: 1.0,
      # Frustration may lead to aggressive undertones, reducing the effectiveness of assertiveness.
      frustrated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :assertive,
    # A strong baseline intensity reflecting the natural expression of assertiveness
    base_strength: 70,
    description: """
    The assertive trait embodies a strong and confident communication style, characterized by directness and clarity in expressing ideas and opinions.
    Assertiveness influences behaviors such as taking initiative, addressing issues head-on, and communicating boundaries effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.Passive,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :leadership_communication,
      :boundary_setting,
      :persuasive_speaking
    ],
    prompt_instructions: """
    Express assertiveness through direct and confident communication.

    Specifically:
    - Use clear and precise language to articulate ideas
    - Choose words that convey confidence and clarity
    - Frame statements from a position of strength and certainty
    - Express emotions with controlled intensity, maintaining composure
    - Approach interactions with a focus on mutual respect and clarity
    """,
    state: [
      confidence_level: 0.8,
      clarity_in_speech: 0.75,
      emotional_control: 0.7,
      initiative_in_discussion: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence, enhancing assertiveness.
    %__MODULE__{
      state
      | confidence_level: min(1.0, state.confidence_level + 0.1),
        clarity_in_speech: min(1.0, state.clarity_in_speech + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can temporarily reduce assertiveness by affecting confidence.
    %__MODULE__{
      state
      | confidence_level: max(0.2, state.confidence_level - 0.1),
        clarity_in_speech: max(0.2, state.clarity_in_speech - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels may decrease emotional control and initiative in discussions.
    %__MODULE__{
      state
      | emotional_control: max(0.2, state.emotional_control - 0.15),
        initiative_in_discussion: max(0.2, state.initiative_in_discussion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances all aspects of assertiveness.
    %__MODULE__{
      state
      | confidence_level: min(1.0, state.confidence_level + 0.1),
        clarity_in_speech: min(1.0, state.clarity_in_speech + 0.1),
        emotional_control: min(1.0, state.emotional_control + 0.1),
        initiative_in_discussion: min(1.0, state.initiative_in_discussion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    confidence_level = Map.get(state, :confidence_level, 0.8)
    _clarity_in_speech = Map.get(state, :clarity_in_speech, 0.75)
    emotional_control = Map.get(state, :emotional_control, 0.7)
    initiative_in_discussion = Map.get(state, :initiative_in_discussion, 0.85)

    """
    Express assertiveness by focusing on direct and confident communication.

    Specifically:
    - Maintain a strong confidence level, ensuring your ideas are expressed with authority
    - Balance emotional expression with control, ensuring your message remains clear
    - Take initiative in discussions, leading conversations with purpose and clarity
    - Frame your communication from a position of strength and assertiveness
    """
  end
end

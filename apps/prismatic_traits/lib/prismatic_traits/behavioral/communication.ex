defmodule PrismaticTraits.Behavioral.Communication do
  @moduledoc """
  Communication trait implementation representing the intricate dynamics of interpersonal exchanges.

  This trait reflects a tendency toward engaging, empathic interaction and influences how individuals express themselves and interpret others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance expressiveness and active listening.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might reduce willingness to share and openness.
      negative: 0.8,
      # During conflict, communication might become defensive or withdrawn.
      conflict: 0.7
    },
    audience_size: %{
      # More personal and tailored communication style.
      one_on_one: 1.1,
      # Baseline
      small_group: 1.0,
      # Slightly reduced expressiveness due to audience size.
      large_group: 0.9,
      # Public settings might limit interpersonal nuances.
      public_speaking: 0.8
    },
    communication_medium: %{
      # Rich, nuanced communication with full non-verbal cues.
      face_to_face: 1.2,
      # Visual cues aid but may not capture full presence.
      video_call: 1.1,
      # Relies on vocal tone and clarity.
      phone_call: 1.0,
      # Lacks non-verbal cues, may lead to misinterpretation.
      text_based: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :communication,
    base_strength: 70,
    description: """
    This trait embodies the core of interpersonal interactions, emphasizing clarity, empathy, and adaptability in communication styles.
    It influences how individuals convey thoughts and emotions, adapt to their audience, and interpret messages from others.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Isolation,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :active_listening,
      :nonverbal_cues,
      :emotional_intelligence,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express communication with a focus on clarity and empathy.

    Specifically:
    - Maintain a warm and inviting tone
    - Use inclusive and supportive language
    - Frame messages with an understanding of diverse perspectives
    - Convey emotions authentically but considerately
    - Approach interactions with an open and curious mindset
    """,
    state: [
      verbal_expression: 0.8,
      active_listening: 0.85,
      nonverbal_cues: 0.75,
      emotional_intelligence: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_positive_feedback}) do
    # Positive feedback enhances both verbal expression and active listening, encouraging more interaction.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experienced_miscommunication}) do
    # Miscommunication can lead to reduced confidence in verbal expression and active listening.
    %__MODULE__{
      state
      | verbal_expression: max(0.3, state.verbal_expression - 0.2),
        active_listening: max(0.3, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engaged_in_debate}) do
    # Engaging in debate can improve conflict resolution skills and emotional intelligence.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.1),
        emotional_intelligence: min(1.0, state.emotional_intelligence + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :attended_large_social_event}) do
    # Large social events might slightly reduce nonverbal cue effectiveness due to overwhelming stimuli.
    %__MODULE__{
      state
      | nonverbal_cues: max(0.5, state.nonverbal_cues - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_expression = Map.get(state, :verbal_expression, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)
    _nonverbal_cues = Map.get(state, :nonverbal_cues, 0.75)
    emotional_intelligence = Map.get(state, :emotional_intelligence, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express communication emphasizing empathy and clarity.

    Specifically:
    - Cultivate a balanced and engaging verbal expression
    - Prioritize active listening to fully understand others
    - Employ emotional intelligence to navigate complex interactions
    - Ensure clarity and empathy are at the forefront of all exchanges
    - Adapt communication style to suit the context and audience
    """
  end
end

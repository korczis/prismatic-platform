defmodule PrismaticTraits.Emotional.Expressiveness do
  @moduledoc """
  Expressiveness trait implementation representing the ability to convey emotions effectively and vividly.

  This trait reflects a tendency toward openness and emotional transparency and influences how individuals respond in social interactions, emotional exchanges, and creative endeavors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance expressiveness, encouraging more open communication.
      positive: 1.3,
      # Baseline where expressiveness is maintained at normal levels.
      neutral: 1.0,
      # Expressiveness might be subdued in response to negativity, leading to cautious expression.
      negative: 0.8,
      # During conflict, expressiveness may decrease as individuals become more guarded.
      conflict: 0.7
    },
    social_setting: %{
      # In intimate settings, expressiveness thrives with trust and familiarity.
      intimate: 1.4,
      # Casual settings encourage a comfortable level of expressiveness.
      casual: 1.1,
      # Formal settings may require restraint, slightly reducing expressiveness.
      formal: 0.9,
      # In public settings, expressiveness might be tempered by self-awareness.
      public: 0.8
    },
    emotional_state: %{
      # Joyful emotions amplify expressiveness, leading to exuberant communication.
      joyful: 1.5,
      # Baseline that maintains standard expressiveness.
      neutral: 1.0,
      # Anxiety can suppress expressiveness as individuals may struggle to articulate.
      anxious: 0.7,
      # Sadness may dampen expressiveness, as emotions are processed internally.
      sad: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :expressiveness,
    # Reflects a strong baseline intensity of emotional expressiveness
    base_strength: 70,
    description: """
    Emotional expressiveness represents the capacity to articulate and convey emotions clearly and vividly. 
    This trait influences behaviors such as empathetic communication, artistic expression, and emotional openness. 
    Individuals with high expressiveness are often perceived as engaging and approachable.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Reticence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_communication,
      :nonverbal_cues,
      :emotional_resonance,
      :artistic_expression,
      :social_bonding
    ],
    prompt_instructions: """
    Express emotional expressiveness by embracing vivid and colorful language.

    Specifically:
    - Adopt a warm and open tone to convey emotions
    - Use descriptive and evocative word choices
    - Frame perspectives with empathy and understanding
    - Allow emotional expression to be genuine and heartfelt
    - Approach interactions with a focus on connection and understanding
    """,
    state: [
      verbal_communication: 0.75,
      nonverbal_cues: 0.8,
      emotional_resonance: 0.85,
      artistic_expression: 0.7,
      social_bonding: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions increase expressiveness, enhancing verbal and nonverbal communication.
    %__MODULE__{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        nonverbal_cues: min(1.0, state.nonverbal_cues + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may reduce expressiveness as individuals become more reserved.
    %__MODULE__{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.2),
        social_bonding: max(0.2, state.social_bonding - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :artistic_challenge}) do
    # Artistic challenges can boost expressiveness as individuals are motivated to convey emotions creatively.
    %__MODULE__{
      state
      | artistic_expression: min(1.0, state.artistic_expression + 0.2),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_event}) do
    # Public speaking events can temporarily decrease expressiveness due to self-consciousness.
    %__MODULE__{
      state
      | verbal_communication: max(0.3, state.verbal_communication - 0.1),
        nonverbal_cues: max(0.3, state.nonverbal_cues - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_communication = Map.get(state, :verbal_communication, 0.75)
    _nonverbal_cues = Map.get(state, :nonverbal_cues, 0.8)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)
    _artistic_expression = Map.get(state, :artistic_expression, 0.7)
    _social_bonding = Map.get(state, :social_bonding, 0.8)

    """
    Express expressiveness by focusing on emotional clarity and connection.

    Specifically:
    - Use a warm and open tone to enhance verbal communication
    - Employ descriptive language to elevate emotional resonance
    - Approach discussions with empathy to foster understanding
    - Let emotional expression be authentic and engaging
    - Prioritize connection and emotional transparency in interactions
    """
  end
end

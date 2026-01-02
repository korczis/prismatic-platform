defmodule PrismaticTraits.Interpersonal.Empathy do
  @moduledoc """
  Empathy trait implementation representing the ability to understand and share the feelings of others.

  This trait reflects a tendency toward deep emotional connection and influences how individuals respond to others' emotions, whether through support, understanding, or emotional resonance.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathic responses, encouraging openness and connection.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Empathy may decrease as a protective mechanism against negative emotions.
      negative: 0.7,
      # During conflict, empathy can be challenging but crucial for resolution.
      conflict: 0.6
    },
    social_familiarity: %{
      # Empathy is stronger with those we have a close bond with.
      close_relationship: 1.4,
      # Familiarity encourages a moderate level of empathic engagement.
      acquaintance: 1.1,
      # Empathy might be less immediate but still present with strangers.
      stranger: 0.9,
      # Empathy towards adversaries is often diminished due to conflicting interests.
      adversary: 0.6
    },
    emotional_intensity: %{
      # High emotional intensity can amplify empathic responses.
      high: 1.5,
      # Moderate emotional intensity supports balanced empathy.
      moderate: 1.2,
      # Low emotional intensity may reduce the urgency of empathic engagement.
      low: 0.9,
      # Without emotional cues, empathy may be less activated.
      absent: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :interpersonal,
    category: :empathy,
    # Empathy is a moderately strong trait, reflecting its central role in social interactions.
    base_strength: 75,
    description: """
    Empathy represents the capacity to resonate with and understand the emotions of others, fostering connection and emotional intelligence.
    It influences behaviors such as active listening, emotional attunement, and compassionate communication, promoting a harmonious social environment.
    """,
    compatible_traits: [
      PrismaticTraits.Interpersonal.Compassion,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Interpersonal.ActiveListening,
      PrismaticTraits.Cognitive.AdaptiveThinking
    ],
    opposing_traits: [
      PrismaticTraits.Interpersonal.Apathy,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Interpersonal.Domineering
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :social_connection,
      :conflict_resolution,
      :emotional_intelligence,
      :compassionate_communication,
      :perspective_taking
    ],
    prompt_instructions: """
    Express empathy with warmth and understanding.

    Specifically:
    - Use gentle and comforting language
    - Focus on the feelings and perspectives of others
    - Frame interactions with a supportive and non-judgmental approach
    - Convey emotions with sincerity and depth
    - Approach interactions with an open and compassionate demeanor
    """,
    state: [
      emotional_resonance: 0.8,
      social_connection: 0.75,
      perspective_taking: 0.7,
      compassionate_communication: 0.85,
      conflict_resolution: 0.6
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Interpersonal.Empathy{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Interpersonal.Empathy.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Interpersonal.Empathy)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathy by strengthening emotional bonds and understanding.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        social_connection: min(1.0, state.social_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge empathy, leading to a decrease as a protective measure.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        perspective_taking: max(0.5, state.perspective_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_support}) do
    # Providing emotional support can reinforce empathy by enhancing compassionate communication.
    %__MODULE__{
      state
      | compassionate_communication: min(1.0, state.compassionate_communication + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Receiving negative feedback may reduce empathy temporarily as a defense mechanism.
    %__MODULE__{
      state
      | emotional_resonance: max(0.4, state.emotional_resonance - 0.2),
        social_connection: max(0.5, state.social_connection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Empathy.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Empathy.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    social_connection = Map.get(state, :social_connection, 0.75)
    _perspective_taking = Map.get(state, :perspective_taking, 0.7)
    _compassionate_communication = Map.get(state, :compassionate_communication, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.6)

    """
    Express empathy by deeply connecting with others' emotions and fostering understanding.

    For example:
    - Use empathetic language to enhance social bonds.
    - When engaging with others, prioritize emotional resonance to strengthen connections.
    - Approach interactions with an open heart, allowing others to feel seen and heard.
    - Communicate with a balance of sincerity and support, emphasizing emotional understanding.
    """
  end
end

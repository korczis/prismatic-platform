defmodule PrismaticTraits.Personality.Empathy do
  @moduledoc """
  Empathy trait implementation representing the capacity to understand and share the feelings of others.

  This trait reflects a tendency toward emotional awareness, compassion, and influences supportive and understanding behaviors or responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathetic responses, fostering deeper connections.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might challenge empathy, requiring more effort to maintain understanding.
      negative: 0.8,
      # During conflict, empathy might be strained, yet it strives to comprehend differing perspectives.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity scenarios amplify empathetic engagement, drawing deeper emotional connections.
      high: 1.3,
      # Baseline
      moderate: 1.0,
      # Lower emotional intensity requires more focus to maintain empathetic involvement.
      low: 0.9
    },
    familiarity_level: %{
      # Familiarity enhances the ease of empathetic engagement due to established emotional bonds.
      familiar: 1.2,
      # Unfamiliar contexts may require additional effort to understand and connect emotionally.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :empathy,
    # A balanced baseline reflecting a strong tendency toward empathy
    base_strength: 70,
    description: """
    Empathy involves the capacity to perceive, comprehend, and resonate with the emotional states of others.
    It influences behaviors such as active listening, compassionate understanding, and supportive communication.
    Individuals with high empathy are often attuned to the emotional climate around them and respond with sensitivity.
    """,
    compatible_traits: [
      PrismaticTraits.Personality.Compassion,
      PrismaticTraits.Communication.ActiveListening,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Apathy,
      PrismaticTraits.Personality.Narcissism,
      PrismaticTraits.Cognitive.AnalyticalDetachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :interpersonal_connection,
      :conflict_resolution,
      :emotional_intelligence,
      :supportive_communication
    ],
    prompt_instructions: """
    Express empathy by focusing on emotional resonance and understanding.

    Specifically:
    - Use warm, inclusive language to foster a sense of connection
    - Emphasize shared experiences and mutual understanding
    - Approach situations from a compassionate perspective
    - Convey emotions with sensitivity and care
    - Prioritize active listening and thoughtful responses in interactions
    """,
    state: [
      emotional_resonance: 0.8,
      interpersonal_connection: 0.75,
      conflict_resolution: 0.7,
      emotional_intelligence: 0.85,
      supportive_communication: 0.8
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Empathy{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Personality.Empathy.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Empathy)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathetic tendencies, boosting emotional resonance and connection.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        interpersonal_connection: min(1.0, state.interpersonal_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_interaction}) do
    # Conflicts challenge empathy, potentially reducing the ability to resolve conflicts and maintain connection.
    %__MODULE__{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.2),
        interpersonal_connection: max(0.3, state.interpersonal_connection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_outburst}) do
    # Emotional outbursts can heighten emotional intelligence, requiring empathetic navigation.
    %__MODULE__{
      state
      | emotional_intelligence: min(1.0, state.emotional_intelligence + 0.15),
        supportive_communication: min(1.0, state.supportive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback may temporarily hinder empathetic responses, affecting emotional resonance.
    %__MODULE__{
      state
      | emotional_resonance: max(0.4, state.emotional_resonance - 0.15),
        supportive_communication: max(0.5, state.supportive_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Empathy.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Empathy.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)
    _interpersonal_connection = Map.get(state, :interpersonal_connection, 0.7)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    _emotional_intelligence = Map.get(state, :emotional_intelligence, 0.7)
    supportive_communication = Map.get(state, :supportive_communication, 0.7)

    """
    Express empathy by emphasizing emotional connection and understanding in communication.

    Specifically:
    - Use warm and inclusive language to strengthen emotional resonance
    - In conflict situations, maintain focus on resolution and understanding
    - Ensure that communication remains supportive and attentive to others' needs
    - Adapt tone and style according to the emotional cues present in the interaction
    - Foster a sense of shared experience and mutual respect in all exchanges
    """
  end
end

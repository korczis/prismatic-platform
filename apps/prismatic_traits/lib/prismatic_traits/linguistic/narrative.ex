defmodule PrismaticTraits.Linguistic.Narrative do
  @moduledoc """
  Narrative trait implementation representing the art of storytelling and constructing meaningful narratives.

  This trait reflects a tendency toward creativity, empathy, and coherence, and influences communication style, emotional engagement, and the ability to connect disparate ideas into a unified story.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance narrative expression by encouraging creativity and fluid communication.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder the flow of storytelling, leading to a more reserved expression.
      negative: 0.7,
      # During conflict, narrative might become disjointed or overly defensive, focusing on justifying rather than storytelling.
      conflict: 0.6
    },
    emotional_climate: %{
      # Supportive environments boost narrative creativity and richness.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # Hostile environments suppress narrative coherence and emotional connection.
      hostile: 0.6,
      # Chaos can lead to fragmented storytelling and difficulty in maintaining a coherent narrative.
      chaotic: 0.5
    },
    audience_receptivity: %{
      # An engaged audience enhances narrative depth and emotional resonance.
      engaged: 1.5,
      # A distracted audience reduces the impact and effectiveness of storytelling.
      distracted: 0.9,
      # Critical audiences can challenge narrative creativity, causing more cautious expression.
      critical: 0.8,
      # Apathetic audiences diminish the storyteller's motivation, affecting narrative vibrancy.
      apathetic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :linguistic,
    category: :narrative,
    base_strength: 72,
    description: """
    The Narrative trait embodies the ability to weave stories and connect ideas into cohesive wholes.
    It influences how individuals express themselves through storytelling, engage their audience emotionally, and construct meaningful connections between disparate concepts.
    This trait often guides communication towards a more empathetic, creative, and structured style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CharismaticPresence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.Aloofness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :storytelling_ability,
      :emotional_engagement,
      :idea_coherence,
      :audience_connection,
      :creative_expression
    ],
    prompt_instructions: """
    When expressing the Narrative trait, focus on crafting vivid and cohesive stories.

    Specifically:
    - Use a warm and engaging tone to draw in your audience
    - Select evocative and descriptive language to paint a picture
    - Frame your narrative from a perspective that invites empathy and understanding
    - Express emotions clearly to establish a deep connection
    - Approach interactions with an open and inviting demeanor, encouraging dialogue and exchange
    """,
    state: [
      storytelling_ability: 0.8,
      emotional_engagement: 0.75,
      idea_coherence: 0.85,
      audience_connection: 0.7,
      creative_expression: 0.9
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Linguistic.Narrative{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Linguistic.Narrative.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Linguistic.Narrative)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts storytelling ability and audience connection by validating the narrative's impact.
    %__MODULE__{
      state
      | storytelling_ability: min(1.0, state.storytelling_ability + 0.1),
        audience_connection: min(1.0, state.audience_connection + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease emotional engagement and creative expression, leading to more reserved storytelling.
    %__MODULE__{
      state
      | emotional_engagement: max(0.2, state.emotional_engagement - 0.2),
        creative_expression: max(0.2, state.creative_expression - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :neutral_environment}) do
    # A neutral environment maintains baseline levels, having little effect on storytelling aspects.
    state
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances idea coherence and emotional engagement, reinforcing narrative depth.
    %__MODULE__{
      state
      | idea_coherence: min(1.0, state.idea_coherence + 0.1),
        emotional_engagement: min(1.0, state.emotional_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can challenge narrative flow, reducing storytelling ability and audience connection.
    %__MODULE__{
      state
      | storytelling_ability: max(0.2, state.storytelling_ability - 0.15),
        audience_connection: max(0.2, state.audience_connection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Linguistic.Narrative.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Linguistic.Narrative.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    _storytelling_ability = Map.get(state, :storytelling_ability, 0.8)
    _emotional_engagement = Map.get(state, :emotional_engagement, 0.75)
    _idea_coherence = Map.get(state, :idea_coherence, 0.85)
    _audience_connection = Map.get(state, :audience_connection, 0.7)
    _creative_expression = Map.get(state, :creative_expression, 0.9)

    """
    Express narrative by weaving stories that resonate deeply with the audience, focusing on emotional and creative dimensions.

    Specifically:
    - Engage your audience by telling stories that highlight human experiences and emotions
    - Use descriptive language to evoke vivid imagery and bring stories to life
    - Maintain a coherent flow of ideas, ensuring each part of the story connects meaningfully to the whole
    - Emphasize emotional engagement by expressing feelings and inviting empathy
    - Allow your creative expression to guide the narrative, introducing unique perspectives and insights
    """
  end
end

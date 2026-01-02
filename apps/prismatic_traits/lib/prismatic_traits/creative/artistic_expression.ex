defmodule PrismaticTraits.Creative.ArtisticExpression do
  @moduledoc """
  Artistic expression trait implementation representing the innate ability to convey emotions and ideas through creative mediums.

  This trait reflects a tendency toward imaginative thinking, sensitivity to aesthetics, and influences behaviors such as innovative problem-solving and empathetic communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances creative flow and inspiration
      positive: 1.3,
      # Baseline, no significant impact on creative expression
      neutral: 1.0,
      # Negative interactions can stifle creativity and expression
      negative: 0.7,
      # Conflict may either hinder creativity or fuel passionate expression, depending on context
      conflict: 0.6
    },
    environment_stability: %{
      # Stability promotes a safe space for creativity to flourish
      stable: 1.2,
      # Adaptability to change, baseline
      changing: 1.0,
      # Chaos may disrupt focus but also inspire new ideas
      chaotic: 0.8,
      # Oppressive environments severely limit creative expression
      oppressive: 0.5
    },
    emotional_state: %{
      # Inspiration boosts creative output significantly
      inspired: 1.4,
      # Contentment supports a steady creative flow
      content: 1.2,
      # Stress may hamper creativity but also lead to breakthroughs
      stressed: 0.8,
      # Apathy significantly reduces creative drive
      apathetic: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :creative,
    category: :artistic_expression,
    base_strength: 70,
    description: """
    Artistic expression reflects an individual's ability to translate emotions, thoughts, and visions into tangible forms of art. It embodies a deep sensitivity to the beauty and nuances of the world, influencing behaviors such as creative problem-solving, empathetic communication, and abstract thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personality.Openness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Personality.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :emotional_resonance,
      :abstract_thinking,
      :aesthetic_sensitivity,
      :empathetic_communication
    ],
    prompt_instructions: """
    Express artistic expression by embracing creativity and imagination.

    Specifically:
    - Use vivid and expressive language to convey ideas
    - Draw upon personal experiences and emotions
    - Employ metaphors and symbolism to add depth
    - Maintain a perspective that values uniqueness and diversity
    - Engage with others empathetically and authentically
    """,
    state: [
      creativity_flow: 0.8,
      emotional_resonance: 0.85,
      abstract_thinking: 0.75,
      aesthetic_sensitivity: 0.9,
      empathetic_communication: 0.8
    ]

  @doc """


  Handles the inspiration_event event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Creative.ArtisticExpression{}


      iex> event = %{type: :inspiration_event}


      iex> updated_state = PrismaticTraits.Creative.ArtisticExpression.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Creative.ArtisticExpression)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :inspiration_event}) do
    # An inspiration event boosts creativity_flow and emotional_resonance due to increased motivation and excitement.
    %__MODULE__{
      state
      | creativity_flow: min(1.0, state.creativity_flow + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :critique_event}) do
    # A critique event may lower aesthetic_sensitivity and empathetic_communication due to potential discouragement.
    %__MODULE__{
      state
      | aesthetic_sensitivity: max(0.2, state.aesthetic_sensitivity - 0.2),
        empathetic_communication: max(0.2, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can negatively impact creativity_flow and abstract_thinking by increasing cognitive load.
    %__MODULE__{
      state
      | creativity_flow: max(0.2, state.creativity_flow - 0.2),
        abstract_thinking: max(0.2, state.abstract_thinking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Creative.ArtisticExpression.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Creative.ArtisticExpression.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    creativity_flow = Map.get(state, :creativity_flow, 0.8)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)

    """
    Express artistic expression by drawing on your inner well of creativity and emotion.

    Specifically:
    - Let your creativity flow freely, embracing new ideas and perspectives
    - Infuse your work with emotional depth, resonating with the audience
    - Explore abstract concepts and challenge conventional thinking
    - Use language that paints vivid pictures and evokes feelings
    - Approach every interaction with empathy and openness
    """
  end
end

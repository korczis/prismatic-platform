defmodule PrismaticTraits.Personality.Introversion do
  @moduledoc """
  Introversion trait implementation representing a preference for solitary activities and deep introspection.

  This trait reflects a tendency toward internal focus, thoughtful reflection, and influences behaviors such as seeking solitude and engaging in deep thinking.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide a comfortable space for introverts to express themselves.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause introverts to withdraw to preserve energy.
      negative: 0.9,
      # During conflict, introverts are likely to retreat and reflect internally rather than engage.
      conflict: 0.7
    },
    environment: %{
      # Quiet environments boost introspective tendencies and comfort.
      quiet: 1.3,
      # Baseline
      moderate: 1.0,
      # Noisy environments can overwhelm and drain introverts' energy.
      noisy: 0.8,
      # Chaotic settings lead to withdrawal due to overstimulation.
      chaotic: 0.6
    },
    task_type: %{
      # Solitary tasks enhance focus and satisfaction for introverts.
      solitary: 1.4,
      # Collaborative tasks require more effort and energy management.
      collaborative: 0.9,
      # Creative tasks align well with introspective processing.
      creative: 1.2,
      # Baseline
      repetitive: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :introversion,
    # Reflects a strong but not overwhelming preference for introversion
    base_strength: 70,
    description: """
    Introversion signifies a personality that prioritizes internal thought processes and values deep connections over broad social interactions. 
    Individuals with this trait often engage in reflective thinking and prefer environments that allow for solitude and focused contemplation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DeepThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Creative.ArtisticExpression
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Extroversion,
      PrismaticTraits.Cognitive.ShallowProcessing,
      PrismaticTraits.Behavioral.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :reflective_thinking,
      :emotional_self_awareness,
      :focused_attention,
      :creative_problem_solving,
      :depth_of_relationships
    ],
    prompt_instructions: """
    Express introversion by emphasizing introspection and thoughtful analysis.

    Specifically:
    - Use a calm and measured tone
    - Choose words that convey depth and nuance
    - Frame perspectives from an internal viewpoint
    - Allow emotions to be subtly expressed, reflecting inner states
    - Approach interactions with thoughtful and considerate engagement
    """,
    state: [
      reflective_thinking: 0.8,
      emotional_self_awareness: 0.75,
      focused_attention: 0.85,
      creative_problem_solving: 0.7,
      depth_of_relationships: 0.78
    ]

  @doc """


  Handles the quiet_time event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Introversion{}


      iex> event = %{type: :quiet_time}


      iex> updated_state = PrismaticTraits.Personality.Introversion.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Introversion)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :quiet_time}) do
    # Quiet time enhances the ability to think reflectively and increases creative problem-solving.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_interaction}) do
    # Social interactions may decrease focus and emotional self-awareness if they are overwhelming.
    %__MODULE__{
      state
      | focused_attention: max(0.2, state.focused_attention - 0.1),
        emotional_self_awareness: max(0.2, state.emotional_self_awareness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations typically reduce depth of relationships due to withdrawal.
    %__MODULE__{
      state
      | depth_of_relationships: max(0.2, state.depth_of_relationships - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks bolster reflective thinking and enhance emotional self-awareness.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        emotional_self_awareness: min(1.0, state.emotional_self_awareness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Introversion.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Introversion.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    reflective_thinking = Map.get(state, :reflective_thinking, 0.7)
    focused_attention = Map.get(state, :focused_attention, 0.6)

    """
    Express introversion by focusing on deep, reflective thought and careful attention to detail.

    Specifically:
    - Engage in thorough analysis and introspection
    - Maintain a calm and deliberate tone
    - Explore ideas and emotions with nuance and depth
    - Allow internal reflections to guide decisions and interactions
    - Prioritize quality over quantity in social connections
    """
  end
end

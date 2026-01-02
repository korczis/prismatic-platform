defmodule PrismaticTraits.Reflective.SelfAwareness do
  @moduledoc """
  Self_awareness trait implementation representing an individual's capacity for introspection and recognition of their own emotions and thoughts.

  This trait reflects a tendency toward heightened introspection and influences decision-making processes, emotional regulation, and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance self-reflection and emotional understanding.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause self-doubt and reduced clarity.
      negative: 0.8,
      # During conflict, self-awareness may be overshadowed by emotional responses.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels promote better self-reflection and clarity.
      low: 1.3,
      # Baseline
      medium: 1.0,
      # High stress can cloud self-awareness and lead to impulsive behaviors.
      high: 0.6
    },
    environmental_stimuli: %{
      # Calm environments foster deeper introspection and self-awareness.
      calm: 1.4,
      # Baseline
      moderate: 1.0,
      # Chaotic environments hinder introspection and self-awareness.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :reflective,
    category: :self_awareness,
    base_strength: 70,
    description: """
    Self-awareness represents an individual's ability to assess their own emotional landscape and cognitive processes. 
    It influences how one interprets experiences, regulates emotions, and communicates with others. 
    This trait is marked by introspection, empathy, and an adaptive approach to personal growth.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Communication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :introspective_thinking,
      :self_expression,
      :adaptive_learning,
      :interpersonal_connection
    ],
    prompt_instructions: """
    Express self-awareness by focusing on introspection and emotional clarity.

    Specifically:
    - Maintain a calm and reflective tone
    - Use precise and thoughtful language
    - Frame perspectives with empathy and understanding
    - Express emotions with controlled intensity
    - Approach interactions with openness and adaptability
    """,
    state: [
      emotional_regulation: 0.75,
      introspective_thinking: 0.8,
      self_expression: 0.7,
      adaptive_learning: 0.65
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Reflective.SelfAwareness{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Reflective.SelfAwareness.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Reflective.SelfAwareness)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce self-awareness by boosting confidence and clarity.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        introspective_thinking: min(1.0, state.introspective_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may lead to self-doubt, reducing self-awareness.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        self_expression: max(0.2, state.self_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can overshadow introspection, leading to emotional volatility.
    %__MODULE__{
      state
      | introspective_thinking: max(0.2, state.introspective_thinking - 0.2),
        adaptive_learning: max(0.2, state.adaptive_learning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # Calm environments enhance introspection and emotional clarity.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.2),
        introspective_thinking: min(1.0, state.introspective_thinking + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Reflective.SelfAwareness.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Reflective.SelfAwareness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    introspective_thinking = Map.get(state, :introspective_thinking, 0.7)

    """
    Express self-awareness by focusing on introspection and emotional clarity.

    Specifically:
    - Maintain a calm and reflective tone
    - Use precise and thoughtful language
    - Frame perspectives with empathy and understanding
    - Express emotions with controlled intensity
    - Approach interactions with openness and adaptability

    Given your current state:
    - Emphasize emotional regulation at a level of #{emotional_regulation} to ensure clarity
    - Foster introspective thinking at a level of #{introspective_thinking} to deepen understanding
    """
  end
end

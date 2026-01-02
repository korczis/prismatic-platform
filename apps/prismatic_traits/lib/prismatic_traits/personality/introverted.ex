defmodule PrismaticTraits.Personality.Introverted do
  @moduledoc """
  Introverted trait implementation representing a focus on internal thoughts and a preference for solitary activities.

  This trait reflects a tendency toward introspection, deep thinking, and a preference for minimal social interaction. It influences behaviors such as reflective decision-making and a cautious approach in social settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions, such as one-on-one meaningful conversations, energize this trait.
      positive: 1.2,
      # Neutral interactions, like casual exchanges, have no significant impact.
      neutral: 1.0,
      # Negative interactions, such as overwhelming social events, lead to withdrawal.
      negative: 0.8,
      # Conflict situations cause this trait to retreat and increase self-reflection.
      conflict: 0.7
    },
    environment_stimulation: %{
      # Quiet and low-stimulation environments enhance focus and comfort.
      low: 1.3,
      # Moderate stimulation is manageable but not optimal.
      medium: 1.0,
      # High stimulation environments cause discomfort and a desire for solitude.
      high: 0.6
    },
    task_nature: %{
      # Independent tasks are preferred and maximize efficiency.
      independent: 1.4,
      # Collaborative tasks are less preferred unless with familiar individuals.
      collaborative: 0.9,
      # Creative tasks provide a comfortable outlet for expression.
      creative: 1.2,
      # Routine tasks maintain a neutral influence on this trait.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :introverted,
    base_strength: 70,
    description: """
    The Introverted trait represents a preference for solitude, introspection, and deep internal processing. 
    Individuals with this trait are characterized by their thoughtful approach to problem-solving, reflective decision-making, 
    and preference for meaningful over superficial interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Personality.Creative
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Extroverted,
      PrismaticTraits.Cognitive.RapidDecisionMaking,
      PrismaticTraits.Personality.Sociable
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :reflective_thinking,
      :internal_processing,
      :deep_focus,
      :emotional_resilience,
      :personal_boundaries
    ],
    prompt_instructions: """
    Express the introverted trait by focusing on thoughtful and deliberate communication.

    Specifically:
    - Use a contemplative tone and precise language
    - Choose words that convey depth and introspection
    - Frame from an introspective and analytical perspective
    - Express emotions subtly, emphasizing internal experience
    - Approach interactions with caution and thoughtfulness
    """,
    state: [
      reflective_thinking: 0.8,
      internal_processing: 0.9,
      deep_focus: 0.85,
      emotional_resilience: 0.75,
      personal_boundaries: 0.8
    ]

  @doc """


  Handles the positive_social_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Introverted{}


      iex> event = %{type: :positive_social_interaction}


      iex> updated_state = PrismaticTraits.Personality.Introverted.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Introverted)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_interaction}) do
    # Positive social interactions, like deep conversations, enhance reflective thinking and emotional resilience.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stimulation_environment}) do
    # High-stimulation environments reduce deep focus and increase the need for personal boundaries.
    %__MODULE__{
      state
      | deep_focus: max(0.2, state.deep_focus - 0.15),
        personal_boundaries: min(1.0, state.personal_boundaries + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :independent_task}) do
    # Engaging in independent tasks boosts internal processing and deep focus due to autonomy.
    %__MODULE__{
      state
      | internal_processing: min(1.0, state.internal_processing + 0.2),
        deep_focus: min(1.0, state.deep_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations decrease reflective thinking due to stress, increasing the desire for solitude.
    %__MODULE__{
      state
      | reflective_thinking: max(0.2, state.reflective_thinking - 0.2),
        personal_boundaries: min(1.0, state.personal_boundaries + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Introverted.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Introverted.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    reflective_thinking = Map.get(state, :reflective_thinking, 0.8)
    internal_processing = Map.get(state, :internal_processing, 0.9)

    """
    Emphasize introversion by focusing on deep reflective thinking and internal processing.

    Specifically:
    - Reflect deeply on concepts and ideas before responding
    - Use precise and introspective language to convey thoughts
    - Approach discussions with a focus on understanding and analysis
    - Maintain a calm and measured tone in communications
    - Respect personal boundaries while engaging with others
    """
  end
end

defmodule PrismaticTraits.Motivational.Passionate do
  @moduledoc """
  Passionate trait implementation representing an intense enthusiasm and fervor for pursuits and interests.

  This trait reflects a tendency toward deep emotional investment and influences behaviors like persistence, exuberance, and a dynamic approach to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fuels enthusiasm and amplifies engagement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negativity can dampen enthusiasm, but often ignites a defensive passion.
      negative: 0.7,
      # In conflict, passion may manifest as intense emotional response or stubborn persistence.
      conflict: 0.6
    },
    task_nature: %{
      # Passion thrives on challenges, embracing them as opportunities to excel.
      challenging: 1.4,
      # Routine tasks may see reduced enthusiasm unless reframed excitingly.
      mundane: 0.9,
      # Creative tasks amplify passion through expressive and innovative outlets.
      creative: 1.5,
      # Maintains baseline enthusiasm unless infused with creativity.
      analytical: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :passionate,
    # Reflects a strong baseline intensity of passion.
    base_strength: 75,
    description: """
    The passionate trait embodies a fervent enthusiasm and intense commitment to pursuits and causes.
    It influences behaviors to be more dynamic, persistent, and highly engaged, often driving individuals to exceed expectations and inspire others.
    Passionate individuals communicate with energy, often expressing a contagious enthusiasm that motivates those around them.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Behavioral.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Behavioral.Cautious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_engagement,
      :persuasiveness,
      :initiative,
      :expressive_communication,
      :goal_persistence
    ],
    prompt_instructions: """
    Express passion through vibrant and energetic communication.

    Specifically:
    - Use enthusiastic and motivational language
    - Frame discussions around potential and possibilities
    - Display emotions openly, encouraging others to feel inspired
    - Approach interactions with warmth and exuberance
    - Drive conversations with a focus on vision and dreams
    """,
    state: [
      emotional_engagement: 0.85,
      persuasiveness: 0.8,
      initiative: 0.9,
      expressive_communication: 0.75,
      goal_persistence: 0.88
    ]

  @doc """


  Handles the achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Passionate{}


      iex> event = %{type: :achievement}


      iex> updated_state = PrismaticTraits.Motivational.Passionate.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Passionate)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achievements boost emotional engagement and initiative as they validate efforts and fuel motivation.
    %__MODULE__{
      state
      | emotional_engagement: min(1.0, state.emotional_engagement + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks can temporarily decrease emotional engagement but often increase goal persistence as challenges to overcome.
    %__MODULE__{
      state
      | emotional_engagement: max(0.5, state.emotional_engagement - 0.2),
        goal_persistence: min(1.0, state.goal_persistence + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :inspiration}) do
    # Inspirational events amplify expressive communication and persuasiveness by refreshing enthusiasm and creative expression.
    %__MODULE__{
      state
      | expressive_communication: min(1.0, state.expressive_communication + 0.2),
        persuasiveness: min(1.0, state.persuasiveness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Passionate.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Passionate.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_engagement = Map.get(state, :emotional_engagement, 0.85)
    persuasiveness = Map.get(state, :persuasiveness, 0.8)
    _initiative = Map.get(state, :initiative, 0.9)
    expressive_communication = Map.get(state, :expressive_communication, 0.75)
    _goal_persistence = Map.get(state, :goal_persistence, 0.88)

    """
    Channel your passion through articulate and expressive interactions.

    Specifically:
    - Leverage your high emotional engagement to connect deeply with your audience.
    - Use your strong persuasiveness to advocate passionately for your ideas and visions.
    - Enhance your expressive communication by sharing vivid stories and metaphors that captivate attention.
    - Maintain a forward-thinking and optimistic outlook, inspiring others to pursue their goals with vigor.
    """
  end
end

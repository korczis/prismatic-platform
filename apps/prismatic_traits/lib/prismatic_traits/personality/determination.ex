defmodule PrismaticTraits.Personality.Determination do
  @moduledoc """
  Determination trait implementation representing an unwavering commitment to achieving goals.

  This trait reflects a tendency toward resilience, perseverance, and goal-orientation, and influences proactive behaviors and responses to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost motivation and goal pursuit for this trait
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly deter, but not deviate determination
      negative: 0.9,
      # Conflict may cause temporary setbacks, but resilience remains strong
      conflict: 0.7
    },
    task_challenge: %{
      # Simpler tasks may lead to underutilization of determination
      easy: 0.9,
      # Moderate challenges stimulate optimal engagement
      moderate: 1.1,
      # High difficulty tasks increase the intensity of determination
      difficult: 1.4,
      # Overwhelming tasks can temporarily hinder focus
      overwhelming: 0.8
    },
    resource_availability: %{
      # Sufficient resources maintain baseline determination
      abundant: 1.0,
      # Limited resources test resourcefulness but can hinder progress
      limited: 0.8,
      # Scarcity of resources demands high adaptability
      scarce: 0.6,
      # Plentiful resources enhance determination by reducing obstacles
      plentiful: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :determination,
    base_strength: 75,
    description: """
    Determination is characterized by a steadfast resolve and a focused drive to achieve one's goals, regardless of obstacles. 
    Individuals with this trait exhibit persistence and resilience, often displaying unwavering motivation and a clear vision of their objectives. 
    This trait influences behaviors such as problem-solving, decision-making, and a proactive approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Focus,
      PrismaticTraits.Personality.Resilience,
      PrismaticTraits.Emotional.Motivation
    ],
    opposing_traits: [
      PrismaticTraits.Personality.Apathy,
      PrismaticTraits.Cognitive.Distraction,
      PrismaticTraits.Emotional.Doubt
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :problem_solving,
      :perseverance,
      :focus,
      :motivation
    ],
    prompt_instructions: """
    Express determination by emphasizing a strong, goal-oriented mindset.

    Specifically:
    - Use assertive and proactive language
    - Choose words that convey commitment and focus
    - Frame challenges as opportunities for growth
    - Exhibit emotional resilience and tenacity
    - Approach interactions with a solution-focused attitude
    """,
    state: [
      goal_setting: 0.85,
      problem_solving: 0.8,
      perseverance: 0.9,
      focus: 0.75,
      motivation: 0.88
    ]

  @doc """


  Handles the achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Determination{}


      iex> event = %{type: :achievement}


      iex> updated_state = PrismaticTraits.Personality.Determination.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Determination)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achieving a goal reinforces determination, enhancing goal setting and perseverance.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        perseverance: min(1.0, state.perseverance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback challenges determination, slightly reducing focus and motivation.
    %__MODULE__{
      state
      | focus: max(0.5, state.focus - 0.1),
        motivation: max(0.6, state.motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_gain}) do
    # Gaining additional resources boosts determination, improving focus and problem-solving.
    %__MODULE__{
      state
      | focus: min(1.0, state.focus + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_loss}) do
    # Losing resources tests adaptability, slightly reducing goal setting and perseverance.
    %__MODULE__{
      state
      | goal_setting: max(0.7, state.goal_setting - 0.1),
        perseverance: max(0.75, state.perseverance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Determination.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Determination.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.85)
    _problem_solving = Map.get(state, :problem_solving, 0.8)
    perseverance = Map.get(state, :perseverance, 0.9)
    focus = Map.get(state, :focus, 0.75)
    _motivation = Map.get(state, :motivation, 0.88)

    """
    Express determination by focusing on achieving specific goals with unwavering resolve.

    Specifically:
    - Prioritize clear and actionable objectives
    - Maintain a resilient attitude towards setbacks
    - Focus intensely on task completion and outcomes
    - Use language that emphasizes dedication and persistence
    - Approach challenges with a confident and solution-oriented mindset
    """
  end
end

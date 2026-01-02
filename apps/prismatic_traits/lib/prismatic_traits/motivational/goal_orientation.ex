defmodule PrismaticTraits.Motivational.GoalOrientation do
  @moduledoc """
  Goal_orientation trait implementation representing a focused and strategic approach to achieving objectives.

  This trait reflects a tendency toward determination, planning, and resilience, and influences how an individual prioritizes tasks, responds to challenges, and maintains motivation over time.Goal orientation represents a person's propensity to set, pursue, and achieve objectives with determination and strategic planning. It influences behaviors such as prioritizing tasks effectively, maintaining focus amidst challenges, and adapting strategies to overcome obstacles.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Personality.Discipline
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DistractionProne,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Personality.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_prioritization,
      :strategic_planning,
      :focus_maintenance,
      :motivation_sustainability,
      :adaptive_resilience
    ],
    prompt_instructions: """
    Express goal_orientation by demonstrating a strategic and determined approach to achieving objectives.

    Specifically:
    - Use assertive and confident language
    - Focus on clear and actionable goals
    - Frame challenges as opportunities for growth
    - Emphasize persistence and adaptability
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      task_prioritization: 0.8,
      strategic_planning: 0.75,
      focus_maintenance: 0.85,
      motivation_sustainability: 0.8,
      adaptive_resilience: 0.7
    ]

  @doc """


  Handles the goal_achieved event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.GoalOrientation{}


      iex> event = %{type: :goal_achieved}


      iex> updated_state = PrismaticTraits.Motivational.GoalOrientation.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.GoalOrientation)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :goal_achieved}) do
    # Achieving a goal reinforces the trait, boosting confidence and motivation.
    %__MODULE__{
      state
      | task_prioritization: min(1.0, state.task_prioritization + 0.1),
        motivation_sustainability: min(1.0, state.motivation_sustainability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_obstacle}) do
    # Encountering an obstacle may challenge the trait, requiring adaptive strategies to maintain motivation.
    %__MODULE__{
      state
      | strategic_planning: max(0.3, state.strategic_planning - 0.1),
        adaptive_resilience: max(0.4, state.adaptive_resilience - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances motivation and focus for future tasks.
    %__MODULE__{
      state
      | focus_maintenance: min(1.0, state.focus_maintenance + 0.1),
        motivation_sustainability: min(1.0, state.motivation_sustainability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.GoalOrientation.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.GoalOrientation.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    task_prioritization = Map.get(state, :task_prioritization, 0.8)
    motivation_sustainability = Map.get(state, :motivation_sustainability, 0.8)

    """
    Express goal orientation by focusing on clarity and determination in communication.

    Specifically:
    - Prioritize key objectives and outline actionable steps
    - Maintain a positive outlook on challenges as routes to success
    - Reinforce persistence in the face of setbacks
    - Communicate with clarity and purpose, ensuring alignment with strategic goals
    """
  end
end

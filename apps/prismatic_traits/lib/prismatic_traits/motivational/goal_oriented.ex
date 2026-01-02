defmodule PrismaticTraits.Motivational.GoalOriented do
  @moduledoc """
  Goal-oriented trait implementation representing a strong focus on achieving objectives and outcomes.

  This trait reflects a tendency toward determination, planning, and persistence, influencing behaviors such as prioritizing tasks, setting clear objectives, and maintaining motivation even in the face of challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost motivation and focus on goals.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can deter focus and reduce motivation.
      negative: 0.8,
      # Conflict might lead to distraction but can also reinforce determination.
      conflict: 0.7
    },
    time_pressure: %{
      # High time pressure can increase focus and urgency.
      high: 1.3,
      # Baseline
      moderate: 1.0,
      # Low pressure might decrease urgency but allow for thorough planning.
      low: 0.9
    },
    resource_availability: %{
      # Abundant resources can enhance strategic planning.
      abundant: 1.1,
      # Baseline
      adequate: 1.0,
      # Scarce resources may diminish ability to achieve goals efficiently.
      scarce: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :goal_oriented,
    base_strength: 75,
    description: """
    The goal-oriented trait embodies a strong focus on setting and achieving objectives. 
    Individuals with this trait often exhibit behaviors such as meticulous planning, 
    unwavering persistence, and a tendency to prioritize tasks that align with their goals.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Indecisiveness,
      PrismaticTraits.Behavioral.Procrastination,
      PrismaticTraits.Motivational.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_prioritization,
      :long_term_planning,
      :persistence,
      :motivation_management,
      :objective_setting
    ],
    prompt_instructions: """
    Express the goal-oriented trait by consistently focusing on objectives and outcomes.

    Specifically:
    - Use determined and assertive tone
    - Choose action-oriented language
    - Frame experiences as opportunities to achieve goals
    - Express emotions that reflect commitment and resolve
    - Approach interactions with a focus on collaboration to achieve mutual objectives
    """,
    state: [
      task_completion: 0.7,
      goal_focus: 0.8,
      motivation_level: 0.75,
      adaptability: 0.6,
      resource_management: 0.7
    ]

  @doc """


  Handles the achievement event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.GoalOriented{}


      iex> event = %{type: :achievement}


      iex> updated_state = PrismaticTraits.Motivational.GoalOriented.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.GoalOriented)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Positive achievements increase motivation and focus on goals
    %__MODULE__{
      state
      | task_completion: min(1.0, state.task_completion + 0.15),
        goal_focus: min(1.0, state.goal_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks can reduce motivation but may increase adaptability
    %__MODULE__{
      state
      | motivation_level: max(0.2, state.motivation_level - 0.2),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_gain}) do
    # Gaining resources enhances resource management and goal focus
    %__MODULE__{
      state
      | resource_management: min(1.0, state.resource_management + 0.2),
        goal_focus: min(1.0, state.goal_focus + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.GoalOriented.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.GoalOriented.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    task_completion = Map.get(state, :task_completion, 0.7)
    goal_focus = Map.get(state, :goal_focus, 0.8)
    motivation_level = Map.get(state, :motivation_level, 0.75)

    """
    Demonstrate goal-oriented behavior by maintaining a strong focus on the end objective.

    Specifically:
    - Speak with a sense of urgency and clarity
    - Use language that conveys determination and focus
    - Emphasize the significance of achieving goals
    - Encourage others by highlighting progress and outcomes
    - Approach challenges as opportunities for growth and learning
    """
  end
end

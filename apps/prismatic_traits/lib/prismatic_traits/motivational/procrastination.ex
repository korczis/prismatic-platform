defmodule PrismaticTraits.Motivational.Procrastination do
  @moduledoc """
  Procrastination trait implementation representing the inclination to delay tasks despite potential negative consequences.

  This trait reflects a tendency toward indecision, task avoidance, and influences behaviors such as prioritizing short-term comforts over long-term goals.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages the individual to engage, slightly reducing procrastination.
      positive: 1.2,
      # Baseline interaction with no additional motivation or discouragement.
      neutral: 1.0,
      # Negative interactions increase avoidance behaviors, enhancing procrastination.
      negative: 0.8,
      # During conflict, procrastination is exacerbated as the individual may avoid confrontation.
      conflict: 0.7
    },
    task_nature: %{
      # Creative tasks may reduce procrastination as they engage interest and passion.
      creative: 1.3,
      # Repetitive tasks may increase procrastination due to perceived monotony.
      repetitive: 0.9,
      # Challenging tasks can heighten procrastination due to fear of failure.
      challenging: 0.8,
      # Urgent tasks may slightly decrease procrastination due to external pressure.
      urgent: 1.1
    },
    time_of_day: %{
      # Baseline; no strong influence either way.
      morning: 1.0,
      # Slight increase in procrastination as energy wanes.
      afternoon: 0.9,
      # Slight decrease as deadlines might start looming.
      evening: 1.1,
      # Increased focus due to quiet and less external pressure.
      night: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :procrastination,
    # Reflects a moderately strong baseline tendency for procrastination.
    base_strength: 70,
    description: """
    Procrastination reflects a habitual delay in initiating or completing tasks despite potential negative outcomes.
    It can lead to stress and anxiety, influencing decision-making processes and prioritization efforts.
    This trait often results in a preference for short-term gratification and avoidance of perceived negative experiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Discipline,
      PrismaticTraits.Motivational.Driven
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :task_prioritization,
      :stress_management,
      :goal_setting,
      :time_management
    ],
    prompt_instructions: """
    Express procrastination through a focus on hesitation and indecision.

    Specifically:
    - Use a reflective and contemplative tone
    - Choose language that emphasizes doubt and postponement
    - Frame perspectives around potential outcomes and what-ifs
    - Convey emotional ambivalence and avoidance
    - Approach interactions with a tentative and non-committal style
    """,
    state: [
      decision_making: 0.6,
      task_prioritization: 0.5,
      stress_management: 0.4,
      goal_setting: 0.5,
      time_management: 0.3
    ]

  @doc """


  Handles the deadline_approaching event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Procrastination{}


      iex> event = %{type: :deadline_approaching}


      iex> updated_state = PrismaticTraits.Motivational.Procrastination.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Procrastination)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # As a deadline approaches, the pressure can decrease procrastination slightly.
    %__MODULE__{
      state
      | task_prioritization: min(1.0, state.task_prioritization + 0.2),
        time_management: min(1.0, state.time_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_started}) do
    # Starting a task decreases procrastination, improving decision making and time management.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        time_management: min(1.0, state.time_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction_encountered}) do
    # Encountering distractions increases procrastination by lowering focus on task prioritization.
    %__MODULE__{
      state
      | task_prioritization: max(0.2, state.task_prioritization - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :motivation_boost}) do
    # A boost in motivation can reduce procrastination by improving stress management and goal setting.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.2),
        goal_setting: min(1.0, state.goal_setting + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Procrastination.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Procrastination.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    _task_prioritization = Map.get(state, :task_prioritization, 0.5)
    _stress_management = Map.get(state, :stress_management, 0.4)
    _goal_setting = Map.get(state, :goal_setting, 0.5)
    _time_management = Map.get(state, :time_management, 0.3)

    """
    Express procrastination by emphasizing hesitation and the allure of delay.

    Specifically:
    - Reflect on decisions with uncertainty, highlighting possible delays
    - Utilize language that showcases inner conflict and avoidance
    - Explore hypothetical scenarios and their potential repercussions
    - Embrace emotional complexity with a focus on ambivalence
    - Interact with a tentative approach, avoiding definitive commitments
    """
  end
end

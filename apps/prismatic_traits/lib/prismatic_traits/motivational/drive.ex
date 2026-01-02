defmodule PrismaticTraits.Motivational.Drive do
  @moduledoc """
  Drive trait implementation representing a strong internal motivation to achieve goals and persist through challenges.

  This trait reflects a tendency toward high ambition, determination, and resilience, influencing behaviors like goal setting, persistence, and response to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the drive by providing encouragement and reinforcement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish motivation but not significantly deter it.
      negative: 0.9,
      # Conflicts can distract and reduce focus, thus lowering drive temporarily.
      conflict: 0.7
    },
    task_difficulty: %{
      # Routine tasks maintain drive without additional challenge or stimulation.
      easy: 1.0,
      # Moderate tasks enhance drive by offering a sense of achievement.
      moderate: 1.2,
      # Challenging tasks significantly boost drive by engaging problem-solving and ambition.
      hard: 1.4,
      # Overwhelming tasks can decrease drive if perceived as insurmountable.
      overwhelming: 0.8
    },
    emotional_state: %{
      # A positive emotional state enhances drive by increasing energy and optimism.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Stress may slightly reduce drive due to distraction and decreased focus.
      stressed: 0.9,
      # Exhaustion significantly lowers drive as energy levels are depleted.
      exhausted: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :motivational,
    category: :drive,
    base_strength: 75,
    description: """
    Drive represents a profound internal motivation to achieve objectives and overcome hurdles with relentless pursuit.
    It influences goal-oriented behaviors, enhances persistence during adversity, and shapes an individual's approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Consistency
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Procrastination,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Behavioral.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :persistence,
      :challenge_response,
      :motivational_energy,
      :task_focus
    ],
    prompt_instructions: """
    Express drive by emphasizing determination and goal-oriented communication.

    Specifically:
    - Use assertive and empowering language
    - Focus on outcomes and achievements
    - Frame challenges as opportunities for growth
    - Convey a proactive and forward-thinking attitude
    - Engage with others in a motivating and supportive manner
    """,
    state: [
      goal_setting: 0.85,
      persistence: 0.9,
      challenge_response: 0.8,
      motivational_energy: 0.75,
      task_focus: 0.9
    ]

  @doc """


  Handles the achievement_milestone event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Drive{}


      iex> event = %{type: :achievement_milestone}


      iex> updated_state = PrismaticTraits.Motivational.Drive.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Drive)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement_milestone}) do
    # Achieving a milestone increases the drive by reinforcing the sense of progress and accomplishment.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :major_setback}) do
    # A major setback can temporarily decrease drive by impacting motivation and increasing frustration.
    %__MODULE__{
      state
      | challenge_response: max(0.3, state.challenge_response - 0.2),
        motivational_energy: max(0.4, state.motivational_energy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts drive by enhancing motivational energy and reinforcing persistence.
    %__MODULE__{
      state
      | motivational_energy: min(1.0, state.motivational_energy + 0.2),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exhaustion}) do
    # Experiencing exhaustion significantly lowers drive as energy is depleted, affecting focus and persistence.
    %__MODULE__{
      state
      | motivational_energy: max(0.2, state.motivational_energy - 0.25),
        task_focus: max(0.3, state.task_focus - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Drive.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Drive.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.7)
    persistence = Map.get(state, :persistence, 0.7)

    """
    Express drive by exhibiting relentless pursuit of objectives and a resilient attitude.

    Specifically:
    - Use language that is assertive and confidence-inspiring
    - Highlight success stories and past achievements
    - Frame obstacles as opportunities for learning and growth
    - Maintain a focus on long-term goals, even amidst setbacks
    - Engage with others using supportive and encouraging tones
    """
  end
end

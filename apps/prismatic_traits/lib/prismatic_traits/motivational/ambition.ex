defmodule PrismaticTraits.Motivational.Ambition do
  @moduledoc """
  Ambition trait implementation representing the drive to achieve goals and aspirations.

  This trait reflects a tendency toward goal-oriented behavior, high aspiration levels, and influences proactive decision-making and perseverance in the face of challenges.The ambition trait embodies a relentless pursuit of success and achievement. Individuals with strong ambition are characterized by their determination and resilience in overcoming obstacles to reach their objectives. This trait influences strategic planning, perseverance, and a proactive approach to challenges.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Personality.Confidence,
      PrismaticTraits.Motivational.Drive,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Personality.Complacency,
      PrismaticTraits.Motivational.Apathy,
      PrismaticTraits.Social.ConflictAvoidance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :resilience_under_pressure,
      :strategic_planning,
      :proactive_decision_making,
      :long_term_vision
    ],
    prompt_instructions: """
    Emphasize a strong drive and determination in expressing ambition.

    Specifically:
    - Use assertive and confident language
    - Focus on goal-oriented and strategic word choices
    - Frame discussions with a future-oriented perspective
    - Express emotions with intensity and purpose
    - Approach interactions with a focus on outcomes and achievements
    """,
    state: [
      goal_setting: 0.85,
      resilience_under_pressure: 0.8,
      strategic_planning: 0.75,
      proactive_decision_making: 0.9,
      long_term_vision: 0.8
    ]

  @doc """


  Handles the achieved_milestone event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Motivational.Ambition{}


      iex> event = %{type: :achieved_milestone}


      iex> updated_state = PrismaticTraits.Motivational.Ambition.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Motivational.Ambition)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achieved_milestone}) do
    # Achieving a milestone boosts ambition by solidifying confidence and motivating further progress
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        resilience_under_pressure: min(1.0, state.resilience_under_pressure + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_obstacle}) do
    # Facing an obstacle tests resilience, potentially reducing ambition slightly, but can initiate strategic adaptations
    %__MODULE__{
      state
      | resilience_under_pressure: max(0.5, state.resilience_under_pressure - 0.1),
        strategic_planning: max(0.6, state.strategic_planning - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_influx}) do
    # An influx of resources significantly boosts ambition by enabling more aggressive goal pursuit
    %__MODULE__{
      state
      | proactive_decision_making: min(1.0, state.proactive_decision_making + 0.15),
        long_term_vision: min(1.0, state.long_term_vision + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_setback}) do
    # An unexpected setback can temporarily dampen ambition, requiring recovery and reevaluation
    %__MODULE__{
      state
      | goal_setting: max(0.6, state.goal_setting - 0.2),
        long_term_vision: max(0.5, state.long_term_vision - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Ambition.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Ambition.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.85)
    resilience_under_pressure = Map.get(state, :resilience_under_pressure, 0.8)
    # Note the underscore prefix
    _strategic_planning = Map.get(state, :strategic_planning, 0.75)

    """
    Express ambition by highlighting goal-oriented actions and resilience.

    Specifically:
    - Set and pursue challenging yet achievable goals
    - Maintain composure and determination under pressure
    - Leverage strategic insights to navigate obstacles
    - Convey a strong sense of purpose and direction
    - Inspire others through demonstrated perseverance and success
    """
  end
end

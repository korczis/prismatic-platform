defmodule PrismaticTraits.Personality.Discipline do
  @moduledoc """
  Discipline trait implementation representing a structured approach to tasks and responsibilities.

  This trait reflects a tendency toward consistency, focus, and self-control and influences decision-making, work habits, and response to challenges.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive reinforcement enhances the discipline, encouraging consistent behavior.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative feedback may slightly hinder disciplined responses due to reduced motivation.
      negative: 0.8,
      # During conflict, discipline might be compromised as emotional responses overshadow structured thinking.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks are conducive to discipline, allowing for structured execution.
      routine: 1.3,
      # Creative tasks may slightly reduce discipline due to the need for flexibility.
      creative: 0.9,
      # Urgent tasks enhance discipline through focus and determination.
      urgent: 1.1,
      # Ambiguous tasks can undermine discipline due to the lack of clear direction.
      ambiguous: 0.7
    },
    environment: %{
      # A supportive environment fosters discipline by providing stability and encouragement.
      supportive: 1.4,
      # Chaotic environments severely disrupt discipline, leading to distractions.
      chaotic: 0.6,
      # Competitive settings can enhance discipline through motivation and focus.
      competitive: 1.2,
      # Isolation may hinder discipline due to lack of external accountability.
      isolated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :personality,
    category: :discipline,
    base_strength: 70,
    description: """
    Discipline represents a structured approach to managing life's duties and challenges.
    It influences behaviors such as time management, task prioritization, and adherence to plans.
    Those with high discipline tend to be reliable, organized, and capable of maintaining focus despite distractions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OrganizedThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Motivational.GoalOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Spontaneity,
      PrismaticTraits.Social.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :task_execution,
      :goal_achievement,
      :focus_under_pressure,
      :habit_formation
    ],
    prompt_instructions: """
    Express discipline with a focus on structure and consistency.

    Specifically:
    - Use clear and precise language to outline tasks and objectives
    - Maintain a formal and respectful tone in communication
    - Emphasize the importance of routines and schedules
    - Encourage persistence and resilience in the face of challenges
    - Approach tasks methodically, ensuring thoroughness and accuracy
    """,
    state: [
      focus: 0.8,
      consistency: 0.7,
      resilience: 0.75,
      adaptability: 0.6
    ]

  @doc """


  Handles the positive_feedback event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Personality.Discipline{}


      iex> event = %{type: :positive_feedback}


      iex> updated_state = PrismaticTraits.Personality.Discipline.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Personality.Discipline)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts discipline by reinforcing productive behaviors and increasing motivation.
    %__MODULE__{
      state
      | focus: min(1.0, state.focus + 0.1),
        consistency: min(1.0, state.consistency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might slightly reduce discipline by causing doubt and decreasing morale.
    %__MODULE__{
      state
      | focus: max(0.5, state.focus - 0.1),
        resilience: max(0.5, state.resilience - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_deadline}) do
    # Urgent deadlines enhance focus and consistency as the individual channels energy into completing tasks.
    %__MODULE__{
      state
      | focus: min(1.0, state.focus + 0.15),
        consistency: min(1.0, state.consistency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Creative tasks may reduce consistency as the discipline trait needs to adapt to less structured activities.
    %__MODULE__{
      state
      | consistency: max(0.4, state.consistency - 0.2),
        adaptability: min(1.0, state.adaptability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Discipline.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Discipline.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    focus = Map.get(state, :focus, 0.7)
    _consistency = Map.get(state, :consistency, 0.6)
    _resilience = Map.get(state, :resilience, 0.65)
    _adaptability = Map.get(state, :adaptability, 0.5)

    """
    Express discipline by emphasizing clarity and structure.

    Specifically:
    - Use precise language to articulate goals and milestones
    - Highlight the value of persistence and adherence to schedules
    - Maintain a balanced perspective, acknowledging challenges while focusing on solutions
    - Encourage systematic approaches to problem-solving
    - Foster an environment of reliability and accountability
    """
  end
end

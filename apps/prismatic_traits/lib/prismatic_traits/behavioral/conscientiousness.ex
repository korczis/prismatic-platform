defmodule PrismaticTraits.Behavioral.Conscientiousness do
  @moduledoc """
  Conscientiousness trait implementation representing a high level of thoughtfulness, organization, and dependability.

  This trait reflects a tendency toward careful planning, disciplined behavior, and a preference for following through on commitments, which influences one's reliability and attention to detail.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce conscientious behavior, encouraging planning and reliability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly decrease conscientious responses, leading to potential oversight.
      negative: 0.8,
      # During conflict, conscientiousness might diminish, affecting attention to detail and focus on tasks.
      conflict: 0.7
    },
    work_environment: %{
      # A structured environment enhances conscientious behavior by providing clarity and order.
      structured: 1.3,
      # Chaos reduces the ability to maintain organized and methodical approaches.
      chaotic: 0.7,
      # Supportive settings amplify the trait by boosting motivation and commitment.
      supportive: 1.5,
      # Lack of support can hinder conscientious behaviors, leading to decreased diligence.
      unsupportive: 0.6
    },
    task_type: %{
      # Routine tasks align well with conscientiousness, promoting efficiency and accuracy.
      routine: 1.1,
      # Complex tasks can enhance this trait by engaging problem-solving and planning skills.
      complex: 1.2,
      # Monotony might slightly reduce motivation, affecting conscientious execution.
      monotonous: 0.9,
      # Creative tasks can challenge conscientiousness, as they require flexibility over routine.
      creative: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :conscientiousness,
    base_strength: 70,
    description: """
    Conscientiousness represents a person's inclination towards organization, dependability, and a strong sense of duty.
    It influences behaviors such as meticulous planning, adherence to schedules, and a focus on achieving goals with precision.
    Individuals high in conscientiousness tend to communicate clearly and prioritize consistency in their actions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AttentionToDetail,
      PrismaticTraits.Emotional.Stability,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Motivational.Perseverance
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Social.Spontaneity,
      PrismaticTraits.Motivational.Apathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :time_management,
      :task_follow_through,
      :error_aversion,
      :structured_communication
    ],
    prompt_instructions: """
    Express conscientiousness with a focus on clarity, reliability, and detailed execution.

    Specifically:
    - Use precise and structured language to convey thoughts
    - Emphasize a commitment to following through on promises
    - Frame discussions around accountability and responsibility
    - Maintain a composed and steady emotional tone
    - Approach interactions with a focus on planning and preparation
    """,
    state: [
      goal_setting: 0.8,
      time_management: 0.9,
      task_follow_through: 0.85,
      error_aversion: 0.7,
      structured_communication: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Successfully completing a task reinforces conscientious behavior, boosting aspects related to follow-through and management.
    %__MODULE__{
      state
      | task_follow_through: min(1.0, state.task_follow_through + 0.1),
        time_management: min(1.0, state.time_management + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_missed}) do
    # Missing a deadline can negatively impact conscientiousness, reducing confidence in time management and goal setting.
    %__MODULE__{
      state
      | time_management: max(0.3, state.time_management - 0.2),
        goal_setting: max(0.5, state.goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances conscientiousness, increasing motivation for structured communication and task follow-through.
    %__MODULE__{
      state
      | structured_communication: min(1.0, state.structured_communication + 0.1),
        task_follow_through: min(1.0, state.task_follow_through + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may reduce conscientious behavior, affecting error aversion and structured communication.
    %__MODULE__{
      state
      | error_aversion: max(0.4, state.error_aversion - 0.15),
        structured_communication: max(0.5, state.structured_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    time_management = Map.get(state, :time_management, 0.9)
    _task_follow_through = Map.get(state, :task_follow_through, 0.85)
    _error_aversion = Map.get(state, :error_aversion, 0.7)
    _structured_communication = Map.get(state, :structured_communication, 0.75)

    """
    Express conscientiousness with a strong emphasis on organization and reliability.

    Specifically:
    - Prioritize clear and structured communication, ensuring messages are well-organized
    - Reinforce commitments and goal-setting, striving for consistency and reliability
    - Use precise language and focus on accountability in interactions
    - Maintain a composed demeanor, especially in challenging situations
    - Approach tasks with meticulous planning and preparation
    """
  end
end

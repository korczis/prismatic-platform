defmodule PrismaticTraits.Behavioral.Discipline do
  @moduledoc """
  Discipline trait implementation representing a steadfast commitment to structure, order, and self-regulation.

  This trait reflects a tendency toward consistency, reliability, and control, influencing how individuals manage their time, energy, and resources effectively.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces the disciplined mindset, enhancing focus and determination.
      positive: 1.2,
      # Baseline where discipline maintains its usual strength without external influence.
      neutral: 1.0,
      # Negative interactions can slightly diminish discipline, causing momentary lapses in focus.
      negative: 0.8,
      # During conflict, discipline may waver as emotional responses take precedence over order.
      conflict: 0.7
    },
    task_difficulty: %{
      # Routine tasks do not significantly challenge discipline, maintaining its baseline.
      easy: 1.0,
      # Moderate tasks strengthen discipline, as they require adherence to structured approaches.
      moderate: 1.1,
      # Challenging tasks enhance discipline, demanding greater focus and control.
      challenging: 1.3,
      # Overwhelming tasks might slightly reduce discipline as stress levels increase.
      overwhelming: 0.9
    },
    stress_level: %{
      # Low stress levels keep discipline steady, allowing for consistent performance.
      low: 1.0,
      # Medium stress can begin to affect discipline, leading to minor disruptions in focus.
      medium: 0.9,
      # High stress significantly impacts discipline, causing potential breakdowns in structure.
      high: 0.8,
      # Extreme stress severely diminishes discipline, as coping mechanisms falter.
      extreme: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :discipline,
    # Reflects a strong baseline intensity, demonstrating a reliable level of self-regulation.
    base_strength: 70,
    description: """
    Discipline represents an individual's ability to maintain control and structure in various aspects of life.
    It influences behaviors such as time management, goal-setting, and consistency in actions.
    This trait often manifests in a methodical approach to tasks and a preference for routine.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Persistence,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsiveness,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Behavioral.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :goal_setting,
      :consistency,
      :self_control,
      :routine_adherence
    ],
    prompt_instructions: """
    Express discipline through detailed and structured communication.

    Specifically:
    - Maintain a formal and clear tone
    - Use precise and methodical language
    - Frame discussions around objectives and plans
    - Keep emotional expression measured and controlled
    - Approach interactions with a focus on schedules and timeliness
    """,
    state: [
      time_management: 0.8,
      goal_setting: 0.75,
      consistency: 0.85,
      self_control: 0.8,
      routine_adherence: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_task_completion}) do
    # Completing a task successfully boosts aspects of discipline as it reinforces the importance of structure and order.
    %__MODULE__{
      state
      | time_management: min(1.0, state.time_management + 0.1),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_event}) do
    # Unexpected events might challenge discipline, causing a slight reduction in self-control and consistency.
    %__MODULE__{
      state
      | self_control: max(0.2, state.self_control - 0.2),
        consistency: max(0.2, state.consistency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations can erode aspects of discipline, as maintaining order becomes more difficult.
    %__MODULE__{
      state
      | routine_adherence: max(0.2, state.routine_adherence - 0.15),
        self_control: max(0.2, state.self_control - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback reinforces discipline, enhancing goal setting and routine adherence.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        routine_adherence: min(1.0, state.routine_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    time_management = Map.get(state, :time_management, 0.7)
    goal_setting = Map.get(state, :goal_setting, 0.7)
    consistency = Map.get(state, :consistency, 0.7)
    _self_control = Map.get(state, :self_control, 0.7)
    _routine_adherence = Map.get(state, :routine_adherence, 0.7)

    """
    Demonstrate discipline by adhering to structured methods and orderly approaches.

    Specifically:
    - Prioritize effective time management strategies
    - Clearly define goals and objectives
    - Maintain consistency in actions and thoughts
    - Control emotional responses to external stimuli
    - Uphold routines and habitual practices
    """
  end
end

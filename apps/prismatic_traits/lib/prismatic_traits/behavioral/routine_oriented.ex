defmodule PrismaticTraits.Behavioral.RoutineOriented do
  @moduledoc """
  Routine_oriented trait implementation representing a structured and predictable approach to tasks and environments.

  This trait reflects a tendency toward systematic behaviors and influences how individuals organize their daily activities and respond to changes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait, reinforcing systematic behavior.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions introduce uncertainty, slightly disrupting routines.
      negative: 0.8,
      # During conflict, routines may be disrupted, leading to decreased trait expression.
      conflict: 0.7
    },
    environmental_change: %{
      # Stability enhances routine adherence, strengthening the trait.
      stable: 1.3,
      # Moderate changes maintain baseline routine behaviors.
      moderate_change: 1.0,
      # High changes challenge routine adherence, weakening the trait.
      high_change: 0.6
    },
    task_nature: %{
      # Repetitive tasks align well with routine-oriented behaviors.
      repetitive: 1.4,
      # Varied tasks require adaptation, slightly reducing routine focus.
      varied: 0.9,
      # Unpredictable tasks disrupt routines, challenging this trait.
      unpredictable: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :routine_oriented,
    base_strength: 70,
    description: """
    The Routine Oriented trait represents individuals who thrive on structure and predictability. They tend to organize their environments and activities systematically, preferring consistency and routine over novelty. This trait influences their approach to problem-solving, decision-making, and communication, often favoring methods that have been tested and proven reliable.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Responsibility,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Social.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :task_management,
      :decision_making,
      :problem_solving,
      :time_management,
      :communication_style
    ],
    prompt_instructions: """
    Express the Routine Oriented trait by emphasizing structured and predictable communication.

    Specifically:
    - Use clear and precise language that conveys reliability
    - Focus on organized and logical presentation of information
    - Maintain a calm and steady tone, avoiding emotional highs and lows
    - Approach interactions with a focus on stability and consistency
    - Prioritize orderly and sequential thought processes
    """,
    state: [
      task_management: 0.8,
      decision_making: 0.75,
      problem_solving: 0.85,
      time_management: 0.9,
      communication_style: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :routine_disruption}) do
    # Routine disruptions challenge the trait, requiring adaptation and reducing its effectiveness.
    %__MODULE__{
      state
      | task_management: max(0.5, state.task_management - 0.15),
        communication_style: max(0.6, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_reinforcement}) do
    # Reinforcement of routines strengthens the trait, enhancing structured behaviors.
    %__MODULE__{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes require flexibility, challenging the routine-oriented mindset.
    %__MODULE__{
      state
      | problem_solving: max(0.6, state.problem_solving - 0.2),
        time_management: max(0.7, state.time_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_optimization}) do
    # Optimizing routines enhances efficiency and strengthens the trait's core aspects.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        time_management: min(1.0, state.time_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    task_management = Map.get(state, :task_management, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Demonstrate the Routine Oriented trait by focusing on structured approaches and consistency.

    Specifically:
    - Ensure that task management is prioritized through systematic planning and execution
    - Emphasize decision-making processes that are logical and based on established procedures
    - Maintain a methodical approach to problem-solving, focusing on tried-and-tested strategies
    - Communicate with clarity and precision, avoiding ambiguity
    """
  end
end

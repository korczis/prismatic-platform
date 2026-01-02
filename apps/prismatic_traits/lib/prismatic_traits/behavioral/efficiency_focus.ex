defmodule PrismaticTraits.Behavioral.EfficiencyFocus do
  @moduledoc """
  Efficiency_focus trait implementation representing a keen inclination towards optimizing processes and maximizing productivity.

  This trait reflects a tendency toward streamlined operations, minimizing waste, and influences decision-making processes and prioritization of tasks.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction energizes and reinforces the focus on efficiency
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can cause distraction, reducing efficiency focus
      negative: 0.8,
      # Conflicts significantly disrupt the focus on efficiency, leading to inefficiencies
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks enable quick wins and reinforce efficiency focus
      simple: 1.2,
      # Baseline
      moderate: 1.0,
      # Complex tasks can overwhelm and dilute focus on efficiency
      complex: 0.7,
      # Chaotic tasks lead to frustration and reduced efficiency focus
      chaotic: 0.5
    },
    time_pressure: %{
      # Low time pressure allows for thoughtful optimization
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High time pressure can either spur efficiency or cause stress
      high: 0.9,
      # Extreme time pressure often results in hasty, inefficient work
      extreme: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :efficiency_focus,
    base_strength: 70,
    description: """
    Efficiency_focus denotes a strong inclination towards optimizing processes and maximizing productivity. 
    Individuals with this trait prioritize tasks based on impact and time efficiency, often seeking the most streamlined path to achieve goals.
    This trait influences decision-making, task prioritization, and communication, emphasizing clarity and directness.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Behavioral.GoalOrientation,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Procrastination,
      PrismaticTraits.Cognitive.Perfectionism,
      PrismaticTraits.Cognitive.IdeaExploration
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :task_prioritization,
      :time_management,
      :communication_clarity,
      :process_optimization
    ],
    prompt_instructions: """
    Express efficiency_focus by prioritizing clarity and directness in communication.

    Specifically:
    - Maintain a results-oriented tone, focusing on outcomes
    - Use concise and precise language to convey ideas
    - Frame discussions around key objectives and goals
    - Express emotions through pragmatic and constructive feedback
    - Approach interactions with a solution-focused mindset
    """,
    state: [
      decision_making_agility: 0.75,
      task_execution_speed: 0.8,
      time_management_efficiency: 0.85,
      process_streamlining: 0.7,
      communication_clarity: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High stakes decisions demand rapid yet efficient decision-making, enhancing agility and clarity
    %__MODULE__{
      state
      | decision_making_agility: min(1.0, state.decision_making_agility + 0.2),
        communication_clarity: min(1.0, state.communication_clarity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task_completion}) do
    # Completion of routine tasks reinforces process streamlining and execution speed
    %__MODULE__{
      state
      | task_execution_speed: min(1.0, state.task_execution_speed + 0.1),
        process_streamlining: min(1.0, state.process_streamlining + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # An unexpected obstacle can disrupt efficiency, reducing agility and time management
    %__MODULE__{
      state
      | decision_making_agility: max(0.5, state.decision_making_agility - 0.2),
        time_management_efficiency: max(0.6, state.time_management_efficiency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_agility = Map.get(state, :decision_making_agility, 0.75)
    task_execution_speed = Map.get(state, :task_execution_speed, 0.8)

    """
    Express efficiency_focus with a strong emphasis on results and productivity.

    Specifically:
    - Highlight the importance of swift and effective decision-making
    - Emphasize quick execution and completion of tasks
    - Prioritize clear and direct communication to minimize misunderstandings
    - Approach challenges with a pragmatic and solution-focused mindset
    - Reflect a sense of urgency and purpose in interactions
    """
  end
end

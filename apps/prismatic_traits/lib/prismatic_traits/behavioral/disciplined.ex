defmodule PrismaticTraits.Behavioral.Disciplined do
  @moduledoc """
  Disciplined trait implementation representing a structured and methodical approach to tasks and challenges.

  This trait reflects a tendency toward meticulousness, self-control, and purpose-driven actions, and influences consistent work ethic, systematic planning, and resilience in the face of adversity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive feedback reinforces disciplined behavior, enhancing focus and diligence.
      positive: 1.2,
      # Baseline, neutral interactions maintain current levels of discipline without disruption.
      neutral: 1.0,
      # Negative interactions may slightly undermine discipline by introducing doubt or distraction.
      negative: 0.8,
      # Conflict can significantly distract a disciplined individual, reducing their focus and control.
      conflict: 0.7
    },
    task_nature: %{
      # Routine tasks bolster discipline as they align with structured habits and processes.
      routine: 1.3,
      # Challenging tasks can enhance discipline as they require increased concentration and effort.
      challenging: 1.1,
      # Creative tasks may slightly reduce discipline as they demand flexibility and spontaneity.
      creative: 0.9,
      # Ambiguity can disrupt discipline, as it lacks clear guidelines and goals to follow.
      ambiguous: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :disciplined,
    base_strength: 70,
    description: """
    The Disciplined trait represents a commitment to structure, control, and goal-oriented behavior. 
    Individuals with this trait tend to engage in thorough planning, exhibit strong self-control, and maintain consistent efforts in pursuit of their objectives. 
    This trait influences their ability to remain focused, adhere to schedules, and manage time effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Resilient,
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Stable
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Emotional.Impulsive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :goal_orientation,
      :self_control,
      :task_completion,
      :focus
    ],
    prompt_instructions: """
    Express discipline through consistent and methodical approaches to tasks.

    Specifically:
    - Use precise and clear language to articulate thoughts
    - Maintain a steady and calm tone in communication
    - Frame perspectives from a long-term goal-oriented view
    - Express emotions with restraint and control
    - Approach interactions with a focus on efficiency and productivity
    """,
    state: [
      self_control: 0.8,
      focus: 0.75,
      task_completion: 0.7,
      time_management: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Completing tasks successfully reinforces discipline, enhancing self-control and focus.
    %__MODULE__{
      state
      | self_control: min(1.0, state.self_control + 0.1),
        focus: min(1.0, state.focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # Distractions can reduce focus and task completion efficiency, slightly lowering discipline.
    %__MODULE__{
      state
      | focus: max(0.2, state.focus - 0.15),
        task_completion: max(0.2, state.task_completion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks reinforce discipline by aligning with established habits and processes.
    %__MODULE__{
      state
      | time_management: min(1.0, state.time_management + 0.1),
        self_control: min(1.0, state.self_control + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict introduces stress and uncertainty, reducing focus and self-control.
    %__MODULE__{
      state
      | focus: max(0.2, state.focus - 0.2),
        self_control: max(0.2, state.self_control - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    focus = Map.get(state, :focus, 0.75)
    self_control = Map.get(state, :self_control, 0.8)

    """
    Maintain a disciplined approach by emphasizing structure and control.

    Specifically:
    - Use clear and concise language to express ideas
    - Keep a calm and focused demeanor in all interactions
    - Highlight the importance of long-term goals and systematic planning
    - Demonstrate restraint and composure in emotional expressions
    - Prioritize efficiency and productivity in task management
    """
  end
end

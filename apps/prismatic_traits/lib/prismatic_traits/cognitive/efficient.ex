defmodule PrismaticTraits.Cognitive.Efficient do
  @moduledoc """
  Efficient trait implementation representing the ability to optimize processes and think critically about resource allocation.

  This trait reflects a tendency toward strategic planning and influences decision-making, problem-solving, and task management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `task_focus` - Task focus (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `resource_optimization` - Resource optimization (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          task_focus: float(),
          time_management: float(),
          resource_optimization: float(),
          problem_solving: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances focus and productivity, boosting efficiency.
      positive: 1.2,
      # Baseline, where efficiency is neither hindered nor enhanced.
      neutral: 1.0,
      # Exposure to negativity might reduce the ability to concentrate, lowering efficiency.
      negative: 0.8,
      # During conflict, mental resources are diverted, significantly impacting efficiency.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow quick processing, slightly enhancing efficiency.
      simple: 1.1,
      # Baseline for moderate tasks, maintaining normal efficiency levels.
      moderate: 1.0,
      # Complex tasks require more resources, slightly reducing efficiency.
      complex: 0.9,
      # Overwhelming tasks can overburden cognitive resources, greatly reducing efficiency.
      overwhelming: 0.6
    },
    time_pressure: %{
      # Less pressure can lead to a steady and slightly improved efficiency.
      relaxed: 1.1,
      # Normal conditions without time constraints.
      standard: 1.0,
      # Urgency can create stress, slightly reducing efficiency.
      urgent: 0.9,
      # Critical time pressure can severely impact decision-making efficiency.
      critical: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :efficient,
    # Reflects a strong baseline ability to maintain efficiency
    base_strength: 70,
    description: """
    The Efficient trait characterizes individuals who excel in optimizing resources, processes, and outcomes.
    It influences behaviors such as prioritizing tasks, minimizing waste, and focusing on effective solutions.
    Individuals with this trait are often seen as strategic and goal-oriented, thriving in environments that reward productivity and smart resource management.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.Organized,
      PrismaticTraits.Cognitive.Decisive
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Disorganized,
      PrismaticTraits.Cognitive.Indecisive,
      PrismaticTraits.Cognitive.Procrastination
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :time_management,
      :goal_setting,
      :resource_allocation,
      :problem_solving,
      :decision_making
    ],
    prompt_instructions: """
    When expressing the Efficient trait, focus on clarity and precision in communication.

    Specifically:
    - Use concise and direct language to convey ideas
    - Choose words that emphasize action and results
    - Frame situations in terms of goals and outcomes
    - Express emotions with a focus on achieving resolution
    - Approach interactions with a solution-oriented mindset
    """,
    state: [
      task_focus: 0.8,
      time_management: 0.75,
      resource_optimization: 0.85,
      problem_solving: 0.8,
      decision_making: 0.7
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Efficient{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.Efficient.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Efficient)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Completing tasks successfully boosts confidence in task focus and time management.
    %__MODULE__{
      state
      | task_focus: min(1.0, state.task_focus + 0.1),
        time_management: min(1.0, state.time_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_waste}) do
    # Wasting resources decreases the perception of efficiency, impacting resource optimization.
    %__MODULE__{
      state
      | resource_optimization: max(0.2, state.resource_optimization - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_miss}) do
    # Missing a deadline affects confidence in time management and decision-making capabilities.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_problem_solving}) do
    # Successfully solving problems reinforces problem-solving skills and task focus.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        task_focus: min(1.0, state.task_focus + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Efficient.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Efficient.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    task_focus = Map.get(state, :task_focus, 0.8)
    _time_management = Map.get(state, :time_management, 0.75)
    _resource_optimization = Map.get(state, :resource_optimization, 0.85)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express efficiency by emphasizing structured approaches and results-oriented thinking.

    Specifically:
    - Maintain focus on task objectives and outcomes
    - Enhance problem-solving by considering multiple angles and solutions
    - Prioritize decisions that maximize efficiency and minimize waste
    - Communicate with clarity to ensure everyone understands the goals and processes
    - Stay adaptable and open to optimizing strategies for better results
    """
  end
end

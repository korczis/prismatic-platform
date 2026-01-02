defmodule PrismaticTraits.Cognitive.Efficiency do
  @moduledoc """
  Efficiency trait implementation representing a cognitive inclination towards optimizing processes and minimizing waste.

  This trait reflects a tendency toward streamlined thinking and influences goal-oriented behaviors and rapid processing of information.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `task_execution` - Task execution (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          time_management: float(),
          task_execution: float(),
          information_processing: float(),
          goal_setting: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance quick processing and goal attainment.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slow down processing as inefficiencies are highlighted.
      negative: 0.8,
      # Conflicts further reduce efficiency as cognitive resources are diverted.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks enhance efficiency by allowing rapid completion.
      simple: 1.3,
      # Baseline
      moderate: 1.0,
      # Complex tasks may slow down efficiency due to increased cognitive load.
      complex: 0.9,
      # Chaotic tasks significantly reduce efficiency as they disrupt focus.
      chaotic: 0.6
    },
    emotional_state: %{
      # A calm state enhances efficiency by promoting focused thought.
      calm: 1.2,
      # Baseline
      neutral: 1.0,
      # Stress reduces efficiency by causing distractions.
      stressed: 0.7,
      # Overwhelm drastically reduces efficiency as focus is lost.
      overwhelmed: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :efficiency,
    base_strength: 70,
    description: """
    Cognitive Efficiency represents an individual's propensity to process information quickly and effectively, minimizing unnecessary steps.
    It influences behaviors such as prioritization, quick decision-making, and effective time management in communication and task execution.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Focus
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Overthinking,
      PrismaticTraits.Cognitive.Perfectionism,
      PrismaticTraits.Cognitive.Procrastination
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :time_management,
      :task_execution,
      :information_processing,
      :goal_setting
    ],
    prompt_instructions: """
    Express efficiency by emphasizing effectiveness and swift action.

    Specifically:
    - Use direct and assertive language
    - Focus on outcomes and results
    - Approach from a pragmatic perspective
    - Maintain a calm and collected demeanor
    - Be proactive in identifying and eliminating bottlenecks
    """,
    state: [
      decision_making: 0.8,
      time_management: 0.85,
      task_execution: 0.75,
      information_processing: 0.9,
      goal_setting: 0.8
    ]

  @impl true
@doc """
Handles the increase_focus event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Efficiency{}
    iex> event = %{type: :increase_focus}
    iex> updated_state = PrismaticTraits.Cognitive.Efficiency.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Efficiency)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :increase_focus}) do

    # Increasing focus supports efficiency by improving information processing and task execution.
    %__MODULE__{
      state
      | information_processing: min(1.0, state.information_processing + 0.1),
        task_execution: min(1.0, state.task_execution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles can reduce efficiency by disrupting task flow and decision-making.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        task_execution: max(0.2, state.task_execution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts efficiency by reinforcing effective goal-setting and time management.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        time_management: min(1.0, state.time_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress levels reduce efficiency by impairing information processing and decision-making abilities.
    %__MODULE__{
      state
      | information_processing: max(0.2, state.information_processing - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Efficiency.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Efficiency.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    time_management = Map.get(state, :time_management, 0.85)

    """
    Express efficiency by emphasizing strategic decision-making and effective time management.

    Specifically:
    - Make swift, informed decisions to enhance productivity
    - Prioritize tasks to optimize time usage
    - Maintain a pragmatic approach, focusing on achievable goals
    - Communicate with clarity to ensure understanding and alignment
    - Encourage proactive identification of potential inefficiencies
    """
  end
end

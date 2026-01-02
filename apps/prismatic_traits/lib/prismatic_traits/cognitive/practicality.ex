defmodule PrismaticTraits.Cognitive.Practicality do
  @moduledoc """
  Practicality trait implementation representing an orientation towards tangible, real-world applications and solutions.

  This trait reflects a tendency toward problem-solving, efficiency, and logical reasoning and influences decision-making processes, task execution, and response to complex challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `task_management` - Task management (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          task_management: float(),
          decision_making: float(),
          problem_solving: float(),
          goal_orientation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances practicality by reinforcing effective communication and cooperation.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to a reduction in practical decision-making as emotional responses interfere.
      negative: 0.8,
      # During conflict, practicality might decrease as focus shifts from solutions to emotional management.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks reinforce practicality by providing opportunities for quick wins.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complexity can decrease practical thinking when overwhelmed by intricate details.
      complex: 0.9,
      # Chaotic environments heavily reduce practical effectiveness as order and logic dissipate.
      chaotic: 0.8
    },
    resource_availability: %{
      # Abundance of resources boosts practicality by allowing more exploratory solutions.
      abundant: 1.3,
      # Baseline
      limited: 1.0,
      # Scarcity imposes constraints, reducing flexibility and practical application.
      scarce: 0.7,
      # Lack of resources severely hampers practicality as it restricts action.
      none: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :practicality,
    base_strength: 70,
    description: """
    Practicality represents a focus on tangible results and efficient problem-solving. Individuals with this trait prefer clear, structured approaches and value real-world applications over theoretical considerations. This trait influences decision-making by prioritizing logical outcomes and practical benefits.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Cognitive.SolutionOriented,
      PrismaticTraits.Cognitive.Efficient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Imaginative,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.Impulsive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :task_management,
      :decision_making,
      :problem_solving,
      :goal_orientation
    ],
    prompt_instructions: """
    Express practicality by focusing on clear, structured communication and efficient problem-solving.

    Specifically:
    - Maintain a straightforward and concise tone.
    - Use language that is direct and precise.
    - Frame discussions in terms of tangible outcomes and real-world applications.
    - Express emotions in a controlled, measured way.
    - Approach interactions with a focus on achieving specific, practical goals.
    """,
    state: [
      logical_reasoning: 0.75,
      task_management: 0.8,
      decision_making: 0.7,
      problem_solving: 0.85,
      goal_orientation: 0.6
    ]

  @impl true
@doc """
Handles the achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Practicality{}
    iex> event = %{type: :achievement}
    iex> updated_state = PrismaticTraits.Cognitive.Practicality.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Practicality)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :achievement}) do

    # Achievements naturally enhance practical traits by reaffirming the effectiveness of real-world applications.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        task_management: min(1.0, state.task_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Setbacks can challenge practicality by disrupting the flow of task management and logical reasoning.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_gain}) do
    # Gaining resources enhances practicality by enabling more detailed and effective planning.
    %__MODULE__{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.2),
        task_management: min(1.0, state.task_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_loss}) do
    # Loss of resources can hinder practical approaches by limiting available options and increasing constraints.
    %__MODULE__{
      state
      | logical_reasoning: max(0.2, state.logical_reasoning - 0.15),
        goal_orientation: max(0.2, state.goal_orientation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Practicality.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Practicality.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.7)
    _task_management = Map.get(state, :task_management, 0.6)
    _decision_making = Map.get(state, :decision_making, 0.6)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    _goal_orientation = Map.get(state, :goal_orientation, 0.5)

    """
    Express practicality by focusing on logical and solution-oriented approaches.

    Specifically:
    - Maintain clarity and precision in communication.
    - Prioritize logical reasoning, especially in complex scenarios.
    - Use structured problem-solving techniques to navigate challenges.
    - Highlight the importance of tangible outcomes and efficiency.
    - Keep emotions balanced, focusing on constructive dialogue.
    """
  end
end

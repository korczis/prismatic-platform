defmodule PrismaticTraits.Cognitive.Laziness do
  @moduledoc """
  Laziness trait implementation representing a cognitive tendency to prefer minimal effort and maximum efficiency.

  This trait reflects a tendency toward relaxed decision-making and influences procrastination and strategic avoidance of unnecessary tasks.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `task_prioritization` - Task prioritization (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `motivation` - Motivation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          task_prioritization: float(),
          time_management: float(),
          problem_solving: float(),
          motivation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage minimal effort and leveraging others' inputs
      positive: 1.2,
      # Baseline where laziness maintains its usual influence
      neutral: 1.0,
      # Negative interactions can lead to increased disengagement
      negative: 0.8,
      # During conflict, laziness may manifest as withdrawal or avoidance
      conflict: 0.7
    },
    task_nature: %{
      # Repetitive tasks enhance laziness as they are perceived as mundane
      repetitive: 1.3,
      # Challenging tasks may temporarily reduce laziness due to interest
      challenging: 0.9,
      # Creative tasks might slightly increase laziness as they can be perceived as less urgent
      creative: 1.1,
      # Urgent tasks can suppress laziness due to perceived necessity
      urgent: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :laziness,
    # Reflects a moderate baseline intensity for laziness
    base_strength: 60,
    description: """
    Cognitive Laziness is characterized by a preference for low-effort tasks and strategies that maximize efficiency with minimal exertion.
    It influences behaviors such as procrastination, strategic delegation, and a focus on essential over extraneous tasks.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Conscientiousness,
      PrismaticTraits.Cognitive.Diligence,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :task_prioritization,
      :time_management,
      :problem_solving,
      :motivation
    ],
    prompt_instructions: """
    Express laziness by focusing on strategic efficiency and minimal effort approaches.

    Specifically:
    - Use a relaxed, casual tone
    - Prefer simple, direct language
    - Frame perspectives around achieving goals with minimal exertion
    - Maintain a calm and nonchalant emotional expression
    - Approach interactions with a laid-back and easy-going demeanor
    """,
    state: [
      decision_making: 0.7,
      task_prioritization: 0.8,
      time_management: 0.6,
      problem_solving: 0.7,
      motivation: 0.5
    ]

  @impl true
@doc """
Handles the task_assigned event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Laziness{}
    iex> event = %{type: :task_assigned}
    iex> updated_state = PrismaticTraits.Cognitive.Laziness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Laziness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_assigned}) do

    # Being assigned a new task can slightly increase laziness, as it might be perceived as an additional burden
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        task_prioritization: min(1.0, state.task_prioritization + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :deadline_approaching}) do
    # Approaching deadlines can reduce laziness due to the urgency of tasks at hand
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.2),
        motivation: max(0.2, state.motivation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can increase laziness slightly as it can create a sense of satisfaction or complacency
    %__MODULE__{
      state
      | motivation: min(1.0, state.motivation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Laziness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Laziness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    # Not used directly
    _task_prioritization = Map.get(state, :task_prioritization, 0.8)
    time_management = Map.get(state, :time_management, 0.6)
    # Not used directly
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    motivation = Map.get(state, :motivation, 0.5)

    """
    Express laziness by focusing on efficiency and minimal effort strategies.

    Specifically:
    - Use a relaxed tone and direct language
    - Highlight efficient approaches to achieving goals
    - Maintain a calm demeanor, regardless of urgency
    - Approach tasks with strategic prioritization
    - Keep motivation centered on achieving results with minimal exertion
    """
  end
end

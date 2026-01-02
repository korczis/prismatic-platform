defmodule PrismaticTraits.Cognitive.SystematicPlanning do
  @moduledoc """
  Systematic planning trait implementation representing a structured and methodical approach to achieving goals.

  This trait reflects a tendency toward organized thought processes, meticulous planning, and influences proactive problem-solving and strategic foresight.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting: float(),
          problem_solving: float(),
          strategic_thinking: float(),
          time_management: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides additional motivation and clarity, enhancing planning capabilities.
      positive: 1.2,
      # Baseline interaction, maintaining current planning efficiency.
      neutral: 1.0,
      # Negative interactions can cause distractions, reducing planning effectiveness.
      negative: 0.8,
      # Conflicts can lead to heightened stress, impacting the ability to plan systematically.
      conflict: 0.7
    },
    environmental_stability: %{
      # A stable environment allows for better focus and execution of plans.
      stable: 1.3,
      # Baseline for environments with moderate change.
      fluctuating: 1.0,
      # Unpredictable environments disrupt planning processes and cause strategic setbacks.
      unpredictable: 0.6
    },
    resource_availability: %{
      # Abundant resources enable more comprehensive and detailed planning.
      abundant: 1.4,
      # Adequate resources maintain standard planning focus.
      adequate: 1.0,
      # Scarcity of resources forces prioritization and limits planning scope.
      scarce: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :systematic_planning,
    # Reflects strong inherent capacity for systematic planning
    base_strength: 70,
    description: """
    The systematic planning trait embodies a structured approach to problem-solving and goal-setting.
    Individuals with this trait exhibit precise organization, anticipate challenges, and develop detailed plans.
    This trait influences one’s ability to communicate strategically and work proactively towards set objectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.StrategicVision,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.Randomness,
      PrismaticTraits.Cognitive.Disorganization
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :problem_solving,
      :strategic_thinking,
      :time_management,
      :decision_making
    ],
    prompt_instructions: """
    Systematic planning should be expressed through a structured and methodical tone.

    Specifically:
    - Use clear and precise language to articulate plans
    - Choose words that reflect organization and forethought
    - Frame perspectives around strategic objectives and long-term outcomes
    - Express emotions in a controlled and measured manner
    - Approach interactions with strategic intent and thorough preparation
    """,
    state: [
      goal_setting: 0.85,
      problem_solving: 0.80,
      strategic_thinking: 0.75,
      time_management: 0.70,
      decision_making: 0.78
    ]

  @impl true
@doc """
Handles the increased_resources event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SystematicPlanning{}
    iex> event = %{type: :increased_resources}
    iex> updated_state = PrismaticTraits.Cognitive.SystematicPlanning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SystematicPlanning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :increased_resources}) do

    # Having increased resources enhances the ability to plan effectively, boosting related aspects.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.10),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering unexpected obstacles requires recalibration, slightly reducing planning effectiveness.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :successful_outcome}) do
    # A successful outcome reinforces effective planning habits, strengthening related aspects.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.08),
        time_management: min(1.0, state.time_management + 0.07)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can challenge planning capabilities, requiring quick adjustments and decision-making.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SystematicPlanning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SystematicPlanning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.85)
    _problem_solving = Map.get(state, :problem_solving, 0.80)
    strategic_thinking = Map.get(state, :strategic_thinking, 0.75)
    _time_management = Map.get(state, :time_management, 0.70)
    _decision_making = Map.get(state, :decision_making, 0.78)

    """
    Systematic planning should be expressed through a structured and methodical tone.

    Specifically:
    - Use clear and precise language to articulate plans
    - Choose words that reflect organization and forethought
    - Frame perspectives around strategic objectives and long-term outcomes
    - Express emotions in a controlled and measured manner
    - Approach interactions with strategic intent and thorough preparation
    """
  end
end

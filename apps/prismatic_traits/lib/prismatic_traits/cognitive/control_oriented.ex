defmodule PrismaticTraits.Cognitive.ControlOriented do
  @moduledoc """
  Control_oriented trait implementation representing a structured and directive cognitive approach.

  This trait reflects a tendency toward structured thinking, goal-oriented behavior, and influences decision-making and planning processes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `order_maintenance` - Order maintenance (0.0 to 1.0)The control-oriented trait embodies a preference for structured thinking and calculated decision-making. Individuals with this trait often excel in environments where strategic planning and goal-setting are paramount. They tend to approach problems with a methodical mindset, focusing on achieving objectives and maintaining order.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.OrganizationalSkills
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.FlexibleAdaptation,
      PrismaticTraits.Cognitive.IntuitionDriven
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :decision_making,
      :problem_solving,
      :strategic_planning,
      :order_maintenance
    ],
    prompt_instructions: """
    Express the control-oriented trait by maintaining a structured and goal-focused approach.

    Specifically:
    - Use a directive and assertive tone
    - Choose precise and unambiguous language
    - Frame discussions around objectives and outcomes
    - Emphasize logical reasoning and structured arguments
    - Approach interactions with a focus on clarity and direction
    """,
    state: [
      goal_setting: 0.8,
      decision_making: 0.75,
      problem_solving: 0.7,
      strategic_planning: 0.85,
      order_maintenance: 0.9
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ControlOriented{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.ControlOriented.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ControlOriented)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving a goal reinforces the control-oriented trait, boosting confidence and efficiency in planning and execution.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge the trait's ability to maintain structure, potentially causing a decrease in order maintenance.
    %__MODULE__{
      state
      | order_maintenance: max(0.2, state.order_maintenance - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Resolving conflict can either stabilize or destabilize the control-oriented approach depending on the outcome.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        order_maintenance: min(1.0, state.order_maintenance + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do
    # Completing a task successfully enhances the trait's efficiency in goal setting and decision making.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.05),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ControlOriented.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ControlOriented.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    strategic_planning = Map.get(state, :strategic_planning, 0.85)
    _order_maintenance = Map.get(state, :order_maintenance, 0.9)

    """
    Express control-oriented thinking by focusing on structured approaches and strategic goals.

    Specifically:
    - Maintain a focus on achieving clear objectives and desired outcomes
    - Use precise language to articulate plans and strategies
    - Encourage logical reasoning and systematic analysis
    - Highlight the importance of maintaining order and structure
    - Approach discussions with a directive and assertive style
    """
  end
end

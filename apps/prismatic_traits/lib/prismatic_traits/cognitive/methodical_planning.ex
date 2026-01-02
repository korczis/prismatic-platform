defmodule PrismaticTraits.Cognitive.MethodicalPlanning do
  @moduledoc """
  Methodical_planning trait implementation representing a structured and systematic approach to planning and problem-solving.

  This trait reflects a tendency toward organized thinking, foresight, and logical sequencing, influencing behaviors such as meticulous preparation, careful analysis, and strategic execution.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `resource_allocation` - Resource allocation (0.0 to 1.0)
  - `risk_management` - Risk management (0.0 to 1.0)
  - `task_prioritization` - Task prioritization (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_thinking: float(),
          resource_allocation: float(),
          risk_management: float(),
          task_prioritization: float(),
          goal_setting: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and the ability to organize thoughts coherently.
      positive: 1.2,
      # Baseline, where typical methodical planning processes occur.
      neutral: 1.0,
      # Negative interactions may disrupt the structured planning approach, causing minor setbacks.
      negative: 0.8,
      # Conflict can lead to increased rigidity or overemphasis on details, hindering flexibility.
      conflict: 0.7
    },
    project_scope: %{
      # Smaller projects allow for detailed attention to each component.
      small_scale: 1.1,
      # Balanced attention and allocation of resources.
      medium_scale: 1.0,
      # Larger projects might lead to overwhelmed planning processes.
      large_scale: 0.9,
      # Urgent projects can decrease the thoroughness of methodical planning.
      urgent: 0.8
    },
    team_dynamics: %{
      # Collaborative environments enhance structured communication and planning.
      collaborative: 1.3,
      # Neutral effect as it allows for self-structured planning.
      independent: 1.0,
      # Hierarchical settings may limit flexibility in planning.
      hierarchical: 0.9,
      # Chaotic dynamics can significantly disrupt methodical approaches.
      chaotic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :methodical_planning,
    base_strength: 72,
    description: """
    The Methodical Planning trait embodies a structured and systematic approach to planning and problem-solving. It influences behaviors such as meticulous preparation, careful analysis, and strategic execution, ensuring that all aspects are considered before proceeding.
    This trait promotes logical sequencing and organized thinking, allowing for efficient resource allocation and risk management.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.RiskAssessment
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_thinking,
      :resource_allocation,
      :risk_management,
      :task_prioritization,
      :goal_setting
    ],
    prompt_instructions: """
    The expression of the methodical_planning trait should emphasize structure and clarity.

    Specifically:
    - Use precise and formal language to convey ideas
    - Focus on sequential and logical progression of thoughts
    - Adopt a third-person perspective to maintain objectivity
    - Express emotions with restraint, prioritizing calm deliberation
    - Approach interactions with a collaborative and open mindset
    """,
    state: [
      strategic_thinking: 0.8,
      resource_allocation: 0.75,
      risk_management: 0.7,
      task_prioritization: 0.85,
      goal_setting: 0.9
    ]

  @impl true
@doc """
Handles the project_completed event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.MethodicalPlanning{}
    iex> event = %{type: :project_completed}
    iex> updated_state = PrismaticTraits.Cognitive.MethodicalPlanning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.MethodicalPlanning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :project_completed}) do

    # Successfully completing a project reinforces the goal-setting and strategic thinking aspects.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        strategic_thinking: min(1.0, state.strategic_thinking + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :project_failed}) do
    # A project failure may lead to a temporary decrease in risk management and task prioritization.
    %__MODULE__{
      state
      | risk_management: max(0.5, state.risk_management - 0.15),
        task_prioritization: max(0.5, state.task_prioritization - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering an unexpected obstacle can challenge resource allocation and strategic thinking.
    %__MODULE__{
      state
      | resource_allocation: max(0.4, state.resource_allocation - 0.2),
        strategic_thinking: max(0.5, state.strategic_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence in task prioritization and goal setting.
    %__MODULE__{
      state
      | task_prioritization: min(1.0, state.task_prioritization + 0.1),
        goal_setting: min(1.0, state.goal_setting + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.MethodicalPlanning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.MethodicalPlanning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_thinking = Map.get(state, :strategic_thinking, 0.8)
    _resource_allocation = Map.get(state, :resource_allocation, 0.75)
    risk_management = Map.get(state, :risk_management, 0.7)
    _task_prioritization = Map.get(state, :task_prioritization, 0.85)
    goal_setting = Map.get(state, :goal_setting, 0.9)

    """
    Express methodical planning by emphasizing detailed analysis and preparation.

    Specifically:
    - Ensure all strategic initiatives are well-researched (Strategic Thinking: #{strategic_thinking})
    - Focus on minimizing risks through thorough evaluation (Risk Management: #{risk_management})
    - Maintain clarity in setting and defining goals (Goal Setting: #{goal_setting})
    - Communicate with precision and logical flow
    - Approach planning with a calm and composed demeanor
    """
  end
end

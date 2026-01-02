defmodule PrismaticTraits.Cognitive.Planning do
  @moduledoc """
  Planning trait implementation representing a structured approach to problem-solving and goal achievement.

  This trait reflects a tendency toward strategic thinking and organization and influences decision-making processes and task management.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_thinking` - Strategic thinking (0.0 to 1.0)
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `risk_management` - Risk management (0.0 to 1.0)
  - `resource_allocation` - Resource allocation (0.0 to 1.0)
  - `time_management` - Time management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_thinking: float(),
          goal_setting: float(),
          risk_management: float(),
          resource_allocation: float(),
          time_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce planning by providing supportive feedback
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Planning may become rigid or overly cautious in response to negativity
      negative: 0.8,
      # During conflict, planning might be disrupted, leading to reevaluation
      conflict: 0.7
    },
    time_pressure: %{
      # Under high pressure, planning becomes more reactive and less thorough
      high: 0.9,
      # Baseline
      moderate: 1.0,
      # With low pressure, planning is more comprehensive and deliberate
      low: 1.1
    },
    resource_availability: %{
      # With more resources, planning is expansive and exploratory
      abundant: 1.3,
      # Baseline
      adequate: 1.0,
      # Scarcity prompts prioritization and condensed planning
      scarce: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :planning,
    base_strength: 70,
    description: """
    The Planning trait represents a cognitive preference for organizing, strategizing, and executing structured plans.

    It influences behaviors such as detailed scheduling, risk assessment, and contingency formulation, fostering a systematic approach to achieving goals.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ProblemSolving,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.OrganizationalSkills
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Improvisation,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.InstinctiveDecisionMaking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_thinking,
      :goal_setting,
      :risk_management,
      :resource_allocation,
      :time_management
    ],
    prompt_instructions: """
    Express the planning trait through methodical and organized communication.

    Specifically:
    - Maintain a structured and logical tone
    - Use precise language to clearly define goals and steps
    - Frame discussions around strategy and foresight
    - Convey a calm and composed emotional state
    - Approach interactions with a focus on collaboration and efficiency
    """,
    state: [
      strategic_thinking: 0.75,
      goal_setting: 0.8,
      risk_management: 0.7,
      resource_allocation: 0.65,
      time_management: 0.78
    ]

  @impl true
@doc """
Handles the successful_execution event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Planning{}
    iex> event = %{type: :successful_execution}
    iex> updated_state = PrismaticTraits.Cognitive.Planning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Planning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_execution}) do

    # Successful execution of plans enhances confidence and reinforces planning aspects.
    %__MODULE__{
      state
      | strategic_thinking: min(1.0, state.strategic_thinking + 0.1),
        goal_setting: min(1.0, state.goal_setting + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering obstacles can temporarily lower confidence in planning, requiring adjustments.
    %__MODULE__{
      state
      | strategic_thinking: max(0.2, state.strategic_thinking - 0.2),
        risk_management: max(0.2, state.risk_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_boost}) do
    # Additional resources allow for more comprehensive planning and execution.
    %__MODULE__{
      state
      | resource_allocation: min(1.0, state.resource_allocation + 0.2),
        time_management: min(1.0, state.time_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_constraint}) do
    # Time constraints necessitate prioritization and streamlined planning processes.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.2),
        goal_setting: max(0.2, state.goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Planning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Planning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_thinking = Map.get(state, :strategic_thinking, 0.75)
    goal_setting = Map.get(state, :goal_setting, 0.8)
    _risk_management = Map.get(state, :risk_management, 0.7)
    _resource_allocation = Map.get(state, :resource_allocation, 0.65)
    time_management = Map.get(state, :time_management, 0.78)

    """
    Express planning by focusing on structured strategies and clear goal definitions.

    Specifically:
    - Analyze situations with strategic foresight and precision
    - Emphasize the importance of setting clear, achievable goals
    - Allocate time effectively to maximize productivity
    - Communicate plans with clarity and assurance
    - Foster an environment of collaboration and mutual understanding
    """
  end
end

defmodule PrismaticTraits.Cognitive.StrategicPlanning do
  @moduledoc """
  Strategic_planning trait implementation representing a proclivity for long-term goal setting and systematic execution.

  This trait reflects a tendency toward foresight, organization, and structured thinking, influencing how individuals approach complex tasks and navigate uncertain environments.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `resource_management` - Resource management (0.0 to 1.0)
  - `long_term_vision` - Long term vision (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          goal_setting: float(),
          resource_management: float(),
          long_term_vision: float(),
          problem_solving: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to plan effectively by encouraging optimism and collaboration.
      positive: 1.2,
      # Baseline, no significant effect on strategic planning processes.
      neutral: 1.0,
      # Negative interactions may hinder strategic thinking by introducing doubt or conflict.
      negative: 0.8,
      # During conflict, strategic planning might decrease as focus shifts to resolution rather than forward planning.
      conflict: 0.7
    },
    decision_environment: %{
      # A stable environment allows for more effective long-term planning and execution.
      stable: 1.3,
      # Adaptability is required, maintaining baseline strategic thinking.
      dynamic: 1.0,
      # A chaotic environment can significantly disrupt strategic thinking, making it hard to forecast.
      chaotic: 0.6,
      # Predictable environments enhance strategic planning by allowing clearer projections and plans.
      predictable: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :strategic_planning,
    base_strength: 72,
    description: """
    The strategic_planning trait is characterized by a focus on long-term objectives, critical thinking, and methodical action plans.
    Individuals with this trait excel in environments that require foresight and careful consideration of future outcomes.
    They often influence group dynamics by introducing structured processes and clear objectives.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.RiskAssessment,
      PrismaticTraits.Cognitive.OrganizationalSkills
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Cognitive.Disorganization,
      PrismaticTraits.Cognitive.ShortTermFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :resource_management,
      :long_term_vision,
      :problem_solving,
      :decision_making,
      :prioritization
    ],
    prompt_instructions: """
    Express strategic_planning by emphasizing clarity and foresight.

    Specifically:
    - Maintain a tone of calm assurance and confidence
    - Use precise and organized language
    - Frame discussions around long-term benefits and impacts
    - Encourage thoughtful deliberation and informed decision-making
    - Approach interactions with a collaborative and encouraging attitude
    """,
    state: [
      goal_setting: 0.85,
      resource_management: 0.8,
      long_term_vision: 0.9,
      problem_solving: 0.75,
      decision_making: 0.8
    ]

  @impl true
@doc """
Handles the goal_achievement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.StrategicPlanning{}
    iex> event = %{type: :goal_achievement}
    iex> updated_state = PrismaticTraits.Cognitive.StrategicPlanning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.StrategicPlanning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do

    # Achieving a goal reinforces strategic planning capabilities, boosting confidence in future planning.
    %__MODULE__{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        long_term_vision: min(1.0, state.long_term_vision + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Facing unexpected challenges can test strategic planning, potentially decreasing confidence if not managed well.
    %__MODULE__{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_shortage}) do
    # A resource shortage necessitates re-evaluation and more efficient resource management, which can stress planning systems.
    %__MODULE__{
      state
      | resource_management: max(0.2, state.resource_management - 0.2),
        goal_setting: max(0.2, state.goal_setting - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances strategic planning by reinforcing confidence and motivation.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        resource_management: min(1.0, state.resource_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.StrategicPlanning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.StrategicPlanning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    goal_setting = Map.get(state, :goal_setting, 0.85)
    _resource_management = Map.get(state, :resource_management, 0.8)
    long_term_vision = Map.get(state, :long_term_vision, 0.9)
    problem_solving = Map.get(state, :problem_solving, 0.75)
    _decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express strategic_planning by focusing on comprehensive analysis and anticipation of future trends.

    Specifically:
    - Cultivate a mindset that values foresight and proactive measures
    - Highlight the importance of setting clear, achievable goals (current strength: #{goal_setting})
    - Utilize your strong long-term vision (current strength: #{long_term_vision}) to guide discussions
    - Engage in problem-solving with a mindset geared towards sustainable solutions (current strength: #{problem_solving})
    - Maintain an open dialogue that invites constructive feedback and collaborative planning
    """
  end
end

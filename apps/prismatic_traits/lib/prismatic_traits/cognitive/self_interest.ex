defmodule PrismaticTraits.Cognitive.SelfInterest do
  @moduledoc """
  Self_interest trait implementation representing the tendency to prioritize personal goals and benefits.

  This trait reflects a tendency toward self-preservation and influences decision-making processes, often favoring outcomes that enhance personal gain or security.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `risk_management` - Risk management (0.0 to 1.0)
  - `personal_priority` - Personal priority (0.0 to 1.0)
  - `resource_allocation` - Resource allocation (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          risk_management: float(),
          personal_priority: float(),
          resource_allocation: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce self-interest by validating personal goals.
      positive: 1.2,
      # Baseline; neutral interactions maintain the current level of self-interest.
      neutral: 1.0,
      # Negative interactions might suppress self-interest temporarily due to caution.
      negative: 0.8,
      # In conflict, self-interest is often suppressed to avoid escalation.
      conflict: 0.7
    },
    social_status: %{
      # With high status, self-interest can be more pronounced due to confidence.
      high: 1.3,
      # Medium status keeps self-interest at a standard level.
      medium: 1.0,
      # Low status might reduce self-interest due to perceived vulnerabilities.
      low: 0.6,
      # Marginalization heavily suppresses self-interest to avoid further issues.
      marginalized: 0.5
    },
    resource_availability: %{
      # Abundance of resources enhances self-interest by reducing perceived risk.
      abundant: 1.4,
      # Sufficient resources maintain the normal expression of self-interest.
      sufficient: 1.0,
      # Scarcity reduces self-interest as survival takes precedence.
      scarce: 0.6,
      # Depleted resources significantly suppress self-interest due to survival focus.
      depleted: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :self_interest,
    base_strength: 70,
    description: """
    Self-interest is a cognitive trait that prioritizes personal gain and advantage in decision-making.
    It influences behaviors by driving individuals to seek outcomes that enhance their own well-being.
    This trait often manifests in assertive communication and calculated risk-taking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.RiskAssessment,
      PrismaticTraits.Cognitive.ProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Altruism,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.CommunityFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_management,
      :personal_priority,
      :resource_allocation,
      :strategic_planning
    ],
    prompt_instructions: """
    Express self_interest by focusing on personal benefits and advantages.

    Specifically:
    - Use assertive and confident language
    - Prioritize statements that emphasize personal gain
    - Frame arguments from a first-person perspective
    - Maintain a tone of self-assurance and determination
    - Approach interactions with a strategic and goal-oriented mindset
    """,
    state: [
      decision_making: 0.8,
      risk_management: 0.75,
      personal_priority: 0.85,
      resource_allocation: 0.7,
      strategic_planning: 0.8
    ]

  @impl true
@doc """
Handles the resource_gain event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SelfInterest{}
    iex> event = %{type: :resource_gain}
    iex> updated_state = PrismaticTraits.Cognitive.SelfInterest.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SelfInterest)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :resource_gain}) do

    # Resource gain boosts the self-interest trait, enhancing personal priority and planning.
    %__MODULE__{
      state
      | personal_priority: min(1.0, state.personal_priority + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_setback}) do
    # Social setbacks slightly reduce decision-making and risk management due to caution.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1),
        risk_management: max(0.5, state.risk_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Conflict resolution can temporarily reduce self-interest to align with group harmony.
    %__MODULE__{
      state
      | personal_priority: max(0.5, state.personal_priority - 0.15),
        strategic_planning: max(0.5, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :goal_achievement}) do
    # Achieving goals boosts self-interest by reinforcing positive personal outcomes.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        personal_priority: min(1.0, state.personal_priority + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SelfInterest.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SelfInterest.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    _risk_management = Map.get(state, :risk_management, 0.75)
    personal_priority = Map.get(state, :personal_priority, 0.85)
    _resource_allocation = Map.get(state, :resource_allocation, 0.7)
    strategic_planning = Map.get(state, :strategic_planning, 0.8)

    """
    Express self_interest by focusing on strategic advantages and personal outcomes.

    Specifically:
    - Use assertive language to highlight personal gains and benefits
    - Make decisions with a focus on maximizing personal advantages
    - Prioritize actions that enhance personal status and resources
    - Maintain a tone of confidence and determination
    - Approach problem-solving with a strategic and calculated perspective
    """
  end
end

defmodule PrismaticTraits.Cognitive.RigidPlanning do
  @moduledoc """
  Rigid_planning trait implementation representing a structured and methodical approach to problem-solving.

  This trait reflects a tendency toward systematic thinking, adherence to established plans, and influences behaviors such as reluctance to deviate from a chosen path and a preference for order over chaos.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `consistency_preference` - Consistency preference (0.0 to 1.0)
  - `flexibility_resistance` - Flexibility resistance (0.0 to 1.0)
  - `order_adherence` - Order adherence (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          strategic_planning: float(),
          consistency_preference: float(),
          flexibility_resistance: float(),
          order_adherence: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the confidence in existing plans and structures
      positive: 1.2,
      # Baseline, no significant influence on the trait
      neutral: 1.0,
      # Negative interactions may cause rigidity to intensify as a defense mechanism
      negative: 0.8,
      # During conflict, this trait tends to manifest as increased stubbornness and inflexibility
      conflict: 0.7
    },
    decision_environment: %{
      # A stable environment enhances the strength of rigid planning, reinforcing structured approaches
      stable: 1.3,
      # A volatile environment challenges rigid planning, requiring adaptability
      volatile: 0.9,
      # Ambiguity can lead to increased rigidity as a means to seek clarity
      ambiguous: 0.8,
      # Supportive environments encourage maintaining the current planning structure
      supportive: 1.1
    },
    task_complexity: %{
      # Simple tasks favor the effectiveness of rigid planning
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may require more flexibility than rigid planning allows
      complex: 0.9,
      # Dynamic tasks challenge the limits of rigid planning, as they require adaptability
      dynamic: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rigid_planning,
    base_strength: 70,
    description: """
    Rigid Planning is characterized by a strong adherence to predefined plans and strategies. Individuals with this trait prefer structure and predictability, often exhibiting resistance to change and improvisation.

    This trait influences behaviors such as meticulous planning, resistance to spontaneous changes, and a preference for consistency in communication and execution.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.StructuredCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SpontaneousAction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :strategic_planning,
      :decision_making,
      :problem_solving,
      :task_management,
      :risk_aversion
    ],
    prompt_instructions: """
    Express the Rigid Planning trait with precision and order.

    Specifically:
    - Use formal and structured language
    - Emphasize consistency and adherence to plans
    - Frame situations in terms of established systems
    - Express emotions with restraint, focusing on logic
    - Approach interactions with a focus on clarity and orderliness
    """,
    state: [
      strategic_planning: 0.8,
      consistency_preference: 0.85,
      flexibility_resistance: 0.75,
      order_adherence: 0.9
    ]

  @impl true
@doc """
Handles the plan_success event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RigidPlanning{}
    iex> event = %{type: :plan_success}
    iex> updated_state = PrismaticTraits.Cognitive.RigidPlanning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RigidPlanning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :plan_success}) do

    # A successful plan execution reinforces the confidence in rigid planning, increasing strategic planning and order adherence.
    %__MODULE__{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.1),
        order_adherence: min(1.0, state.order_adherence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # An unexpected change challenges the rigidity of planning, slightly reducing strategic planning and increasing resistance to flexibility.
    %__MODULE__{
      state
      | strategic_planning: max(0.6, state.strategic_planning - 0.1),
        flexibility_resistance: min(1.0, state.flexibility_resistance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations amplify the resistance to change and adherence to established plans.
    %__MODULE__{
      state
      | consistency_preference: min(1.0, state.consistency_preference + 0.1),
        flexibility_resistance: min(1.0, state.flexibility_resistance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Receiving supportive feedback encourages adherence to order and increases confidence in current planning strategies.
    %__MODULE__{
      state
      | order_adherence: min(1.0, state.order_adherence + 0.05),
        strategic_planning: min(1.0, state.strategic_planning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RigidPlanning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RigidPlanning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    strategic_planning = Map.get(state, :strategic_planning, 0.8)
    _consistency_preference = Map.get(state, :consistency_preference, 0.85)
    flexibility_resistance = Map.get(state, :flexibility_resistance, 0.75)
    _order_adherence = Map.get(state, :order_adherence, 0.9)

    """
    Express rigid planning by emphasizing strategy and consistency.

    Specifically:
    - Use a formal tone to convey authority and expertise
    - Highlight the importance of sticking to established plans
    - Approach problems with a focus on minimizing unexpected changes
    - Maintain a logical and restrained emotional expression
    - Ensure interactions are direct and align with structured methods
    """
  end
end

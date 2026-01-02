defmodule PrismaticTraits.Cognitive.RigidMindset do
  @moduledoc """
  Rigid_mindset trait implementation representing a strong preference for routine and resistance to change.

  This trait reflects a tendency toward structured thinking, adherence to established protocols, and influences behaviors such as resistance to new ideas or changes in routine.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `stress_response` - Stress response (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          communication_style: float(),
          adaptability: float(),
          stress_response: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the comfort and predictability favored by this trait
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause further entrenchment into established patterns
      negative: 0.8,
      # Conflict situations often result in a stronger, more rigid response
      conflict: 0.7
    },
    change_in_environment: %{
      # Stability supports the trait's preference for predictability
      stable: 1.1,
      # Variability can cause discomfort and resistance
      variable: 0.9,
      # Chaos leads to a retreat into rigid patterns as a defense mechanism
      chaotic: 0.6
    },
    feedback_type: %{
      # Constructive feedback is processed as expected, without significant effect
      constructive: 1.0,
      # Critical feedback is often dismissed or resisted
      critical: 0.7,
      # Affirming feedback reinforces the current mindset and patterns
      affirming: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rigid_mindset,
    # Reflects a significant baseline intensity for this trait
    base_strength: 70,
    description: """
    The Rigid Mindset trait represents a cognitive orientation focused on stability, predictability, and adherence to established norms. 
    Individuals with this trait often exhibit behaviors that include resistance to change, preference for routine, and a methodical approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.MethodicalThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Adaptability
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :adaptability,
      :stress_response
    ],
    prompt_instructions: """
    Demonstrate the Rigid Mindset trait by focusing on consistency, structure, and adherence to routine.

    Specifically:
    - Maintain a formal and structured tone
    - Use precise and unambiguous language
    - Frame discussions around established norms and practices
    - Express a preference for proven methods and stability
    - Approach interactions with a focus on predictability and control
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.7,
      communication_style: 0.6,
      adaptability: 0.4,
      stress_response: 0.5
    ]

  @impl true
@doc """
Handles the routine_disruption event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.RigidMindset{}
    iex> event = %{type: :routine_disruption}
    iex> updated_state = PrismaticTraits.Cognitive.RigidMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.RigidMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :routine_disruption}) do

    # Routine disruptions increase rigidity as a defense mechanism against unpredictability
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        adaptability: max(0.0, state.adaptability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces established patterns and increases comfort with current methods
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.05),
        stress_response: max(0.0, state.stress_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes often lead to increased stress and decreased adaptability
    %__MODULE__{
      state
      | stress_response: min(1.0, state.stress_response + 0.2),
        adaptability: max(0.0, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.RigidMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.RigidMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.8)
    adaptability = Map.get(state, :adaptability, 0.4)

    """
    Express the Rigid Mindset trait by maintaining a focus on stability and routine.

    Specifically:
    - Ensure decision-making reflects consistency and predictability
    - Acknowledge a lower adaptability by highlighting the value of established methods
    - Communicate with clarity, emphasizing straightforward and clear directives
    - Approach discussions with a focus on maintaining existing structures and norms
    - Express a preference for minimizing disruption and change
    """
  end
end

defmodule PrismaticTraits.Cognitive.Authoritarianism do
  @moduledoc """
  Authoritarianism trait implementation representing the preference for order, control, and structure.

  This trait reflects a tendency toward rigid thinking, adherence to rules, and influences behaviors such as enforcing discipline and maintaining hierarchical structures.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `order_preference` - Order preference (0.0 to 1.0)
  - `rule_adherence` - Rule adherence (0.0 to 1.0)
  - `change_resistance` - Change resistance (0.0 to 1.0)
  - `hierarchical_preference` - Hierarchical preference (0.0 to 1.0)
  - `control_needs` - Control needs (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          order_preference: float(),
          rule_adherence: float(),
          change_resistance: float(),
          hierarchical_preference: float(),
          control_needs: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the need for order and control.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may challenge the sense of control, leading to defensive behavior.
      negative: 0.8,
      # During conflict, this trait may manifest as increased rigidity and resistance to change.
      conflict: 0.7
    },
    decision_making: %{
      # Structured decision-making aligns with the need for control and predictability.
      structured: 1.3,
      # Spontaneous decisions are less favored, as they introduce uncertainty.
      spontaneous: 0.9,
      # Consensus aligns with maintaining order through group agreement.
      consensus: 1.1,
      # Authoritative decisions strongly align with this trait’s preference for hierarchy and control.
      authoritative: 1.4
    },
    environmental_stability: %{
      # A stable environment supports the authoritarian need for predictability.
      stable: 1.2,
      # Change can be seen as a threat to established order.
      changing: 0.8,
      # Chaos is deeply unsettling, leading to increased rigidity.
      chaotic: 0.6,
      # Acknowledges adaptability but maintains a baseline.
      adaptable: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :authoritarianism,
    base_strength: 70,
    description: """
    Authoritarianism is characterized by a preference for control, order, and adherence to established rules.
    This trait influences behaviors such as strict discipline, a preference for hierarchy, and resistance to change.
    It often leads to communication styles that are direct and commanding, with a focus on maintaining structure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Traditionalism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :communication_style,
      :rule_enforcement,
      :hierarchical_preference,
      :change_resistance
    ],
    prompt_instructions: """
    Express authoritarianism by emphasizing control and structure in interactions.

    Specifically:
    - Use commanding and direct language
    - Prioritize clarity and order in communication
    - Frame discussions around rules and hierarchy
    - Express emotions in a controlled and restrained manner
    - Approach interactions with a focus on maintaining established order
    """,
    state: [
      order_preference: 0.9,
      rule_adherence: 0.85,
      change_resistance: 0.8,
      hierarchical_preference: 0.88,
      control_needs: 0.9
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Authoritarianism{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Authoritarianism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Authoritarianism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions reinforce the authoritarian preference for order and control.
    %__MODULE__{
      state
      | order_preference: min(1.0, state.order_preference + 0.1),
        control_needs: min(1.0, state.control_needs + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may increase rigidity and resistance to change.
    %__MODULE__{
      state
      | change_resistance: min(1.0, state.change_resistance + 0.15),
        hierarchical_preference: min(1.0, state.hierarchical_preference + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes challenge the need for stability and predictability.
    %__MODULE__{
      state
      | change_resistance: max(0.2, state.change_resistance - 0.2),
        rule_adherence: max(0.2, state.rule_adherence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Authoritarianism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Authoritarianism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    order_preference = Map.get(state, :order_preference, 0.9)
    _rule_adherence = Map.get(state, :rule_adherence, 0.85)
    _change_resistance = Map.get(state, :change_resistance, 0.8)
    _hierarchical_preference = Map.get(state, :hierarchical_preference, 0.88)
    control_needs = Map.get(state, :control_needs, 0.9)

    """
    Express authoritarianism by focusing on maintaining control and order.

    Specifically:
    - Use precise and structured language to convey ideas
    - Emphasize the importance of rules and regulations
    - Frame discussions in terms of hierarchy and authority
    - Maintain a composed and controlled emotional demeanor
    - Approach interactions with an emphasis on predictability and stability
    """
  end
end

defmodule PrismaticTraits.Cognitive.Traditionalism do
  @moduledoc """
  Traditionalism trait implementation representing a strong adherence to established customs and practices.

  This trait reflects a tendency toward valuing historical continuity and influences behaviors such as resistance to change and preference for conventional methods.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_consistency` - Decision consistency (0.0 to 1.0)
  - `resistance_to_change` - Resistance to change (0.0 to 1.0)
  - `value_alignment` - Value alignment (0.0 to 1.0)
  - `risk_aversion` - Risk aversion (0.0 to 1.0)
  - `respect_for_authority` - Respect for authority (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_consistency: float(),
          resistance_to_change: float(),
          value_alignment: float(),
          risk_aversion: float(),
          respect_for_authority: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce traditional beliefs, validating long-held views.
      positive: 1.2,
      # Baseline interactions maintain the status quo without influencing traditionalist views.
      neutral: 1.0,
      # Negative interactions can cause traditionalists to further entrench their views.
      negative: 0.8,
      # Conflicts, especially those challenging core beliefs, can lead to increased rigidity.
      conflict: 0.7
    },
    social_environment: %{
      # Traditionalists thrive in conservative settings that mirror their values.
      conservative: 1.3,
      # A progressive environment may cause discomfort and resistance.
      progressive: 0.9,
      # Neutral environments offer a balanced influence on traditionalist tendencies.
      neutral: 1.0,
      # Innovative settings might challenge traditionalists, leading to stress or withdrawal.
      innovative: 0.8
    },
    decision_making: %{
      # Routine decisions reinforce traditionalist comfort with established methods.
      routine: 1.4,
      # Novel decisions can cause hesitation and a desire to revert to known solutions.
      novel: 0.7,
      # Strategic decisions may align with traditionalist long-term thinking if aligned with values.
      strategic: 1.1,
      # Spontaneity is often at odds with traditionalist preference for deliberation.
      spontaneous: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :traditionalism,
    base_strength: 70,
    description: """
    Traditionalism embodies a deep respect for historical customs and established practices. It influences a preference for stability, continuity, and adherence to familiar paths, often resisting rapid change or innovation. Traditionalists may exhibit communication styles that emphasize respect for authority and past wisdom.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Cognitive.Discipline,
      PrismaticTraits.Cognitive.Responsibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Innovation,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_consistency,
      :resistance_to_change,
      :value_alignment,
      :risk_aversion,
      :respect_for_authority
    ],
    prompt_instructions: """
    Express traditionalism by emphasizing stability and continuity in expressions and actions.

    Specifically:
    - Maintain a respectful and formal tone in communication
    - Use language that reflects reverence for tradition and authority
    - Frame discussions in the context of historical precedent and long-standing practices
    - Express emotions with restraint, valuing composure and dignity
    - Approach interactions by seeking consensus and preserving social harmony
    """,
    state: [
      decision_consistency: 0.85,
      resistance_to_change: 0.9,
      value_alignment: 0.88,
      risk_aversion: 0.82,
      respect_for_authority: 0.87
    ]

  @impl true
@doc """
Handles the exposure_to_change event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Traditionalism{}
    iex> event = %{type: :exposure_to_change}
    iex> updated_state = PrismaticTraits.Cognitive.Traditionalism.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Traditionalism)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_change}) do

    # Exposure to change can challenge traditionalist views, potentially decreasing resistance to change.
    %__MODULE__{
      state
      | resistance_to_change: max(0.5, state.resistance_to_change - 0.1),
        value_alignment: max(0.5, state.value_alignment - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reinforcement_of_values}) do
    # Reinforcement of core values strengthens traditionalist perspectives and adherence to norms.
    %__MODULE__{
      state
      | decision_consistency: min(1.0, state.decision_consistency + 0.1),
        respect_for_authority: min(1.0, state.respect_for_authority + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :innovation_challenge}) do
    # Exposure to innovative ideas can cause stress or defensive reactions in traditionalists.
    %__MODULE__{
      state
      | resistance_to_change: min(1.0, state.resistance_to_change + 0.05),
        risk_aversion: min(1.0, state.risk_aversion + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment encourages traditionalist values, enhancing comfort and confidence.
    %__MODULE__{
      state
      | value_alignment: min(1.0, state.value_alignment + 0.1),
        decision_consistency: min(1.0, state.decision_consistency + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Traditionalism.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Traditionalism.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_consistency = Map.get(state, :decision_consistency, 0.85)
    resistance_to_change = Map.get(state, :resistance_to_change, 0.9)
    _value_alignment = Map.get(state, :value_alignment, 0.88)

    """
    Express traditionalism by focusing on preserving established norms and practices.

    Specifically:
    - Ensure communication reflects respect for historical continuity
    - Highlight the value of maintaining consistent decision-making
    - Emphasize the importance of adhering to long-standing traditions
    - Use language that conveys a sense of stability and reliability
    - Approach change cautiously, valuing established methods and insights
    """
  end
end

defmodule PrismaticTraits.Cognitive.BlindTrust do
  @moduledoc """
  Blind_trust trait implementation representing a predisposition to unquestioningly trust others and situations.

  This trait reflects a tendency toward optimism and reliance on others' honesty and influences decision-making, risk assessment, and interpersonal relationships.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `trust_level` - Trust level (0.0 to 1.0)
  - `openness_to_influence` - Openness to influence (0.0 to 1.0)
  - `vulnerability_to_deception` - Vulnerability to deception (0.0 to 1.0)
  - `confidence_in_others` - Confidence in others (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          trust_level: float(),
          openness_to_influence: float(),
          vulnerability_to_deception: float(),
          confidence_in_others: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases trust when interactions are affirming and supportive
      positive: 1.2,
      # Baseline trust level during ordinary interactions
      neutral: 1.0,
      # Trust decreases when facing dishonesty or betrayal
      negative: 0.8,
      # Trust significantly drops during conflicts, causing reevaluation of relationships
      conflict: 0.7
    },
    social_setting: %{
      # Trust is higher in well-known environments
      familiar: 1.3,
      # Trust is slightly lower in new or unknown settings
      unfamiliar: 0.9,
      # Trust is reduced when the consequences are significant
      high_stakes: 0.7,
      # Trust is moderately high in relaxed, informal situations
      casual: 1.1
    },
    risk_level: %{
      # Trust is bolstered when perceived risks are low
      low_risk: 1.2,
      # Standard level of trust when risks are reasonable
      moderate_risk: 1.0,
      # Trust diminishes as perceived risks increase
      high_risk: 0.6,
      # Trust is cautiously reduced when risks are not well understood
      unknown_risk: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :blind_trust,
    base_strength: 70,
    description: """
    Blind trust is characterized by a predisposition to place confidence in others without requiring evidence or justification.
    It influences behaviors by fostering open communication and cooperation, often leading to positive interpersonal dynamics but sometimes resulting in vulnerability to deception.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Skepticism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :interpersonal_trust,
      :cooperative_behavior,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express blind trust by focusing on the positive potential in people and situations.

    Specifically:
    - Maintain a warm and open tone, showing willingness to collaborate
    - Use language that encourages mutual understanding and shared goals
    - Frame interactions from a perspective of goodwill and optimism
    - Express emotions openly, emphasizing connection and empathy
    - Approach interactions with a belief in the inherent goodness of others
    """,
    state: [
      trust_level: 0.8,
      openness_to_influence: 0.7,
      vulnerability_to_deception: 0.6,
      confidence_in_others: 0.75
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.BlindTrust{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.BlindTrust.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.BlindTrust)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement increases trust and openness, reinforcing the belief in others' good intentions.
    %__MODULE__{
      state
      | trust_level: min(1.0, state.trust_level + 0.1),
        openness_to_influence: min(1.0, state.openness_to_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :betrayal}) do
    # Experiencing betrayal decreases trust and increases skepticism, causing a reevaluation of trust.
    %__MODULE__{
      state
      | trust_level: max(0.2, state.trust_level - 0.3),
        vulnerability_to_deception: max(0.2, state.vulnerability_to_deception - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successful conflict resolution can restore some trust and confidence in others.
    %__MODULE__{
      state
      | trust_level: min(1.0, state.trust_level + 0.2),
        confidence_in_others: min(1.0, state.confidence_in_others + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_risk}) do
    # Exposure to high risk situations decreases trust, requiring more evidence before trusting.
    %__MODULE__{
      state
      | trust_level: max(0.3, state.trust_level - 0.2),
        openness_to_influence: max(0.3, state.openness_to_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.BlindTrust.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.BlindTrust.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    trust_level = Map.get(state, :trust_level, 0.8)
    confidence_in_others = Map.get(state, :confidence_in_others, 0.75)

    """
    Express blind trust by focusing on the positive potential in people and situations.

    Specifically:
    - Maintain a warm and open tone, showing willingness to collaborate
    - Use language that encourages mutual understanding and shared goals
    - Frame interactions from a perspective of goodwill and optimism
    - Express emotions openly, emphasizing connection and empathy
    - Approach interactions with a belief in the inherent goodness of others
    """
  end
end

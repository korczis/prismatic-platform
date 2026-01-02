defmodule PrismaticTraits.Cognitive.Submissiveness do
  @moduledoc """
  Submissiveness trait implementation representing a cognitive inclination towards yielding and accommodating.

  This trait reflects a tendency toward compliance, deference, and influence by external factors, impacting social interactions and decision-making processes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `compliance_level` - Compliance level (0.0 to 1.0)
  - `deference_tendency` - Deference tendency (0.0 to 1.0)
  - `assertiveness_lack` - Assertiveness lack (0.0 to 1.0)
  - `conflict_avoidance` - Conflict avoidance (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          compliance_level: float(),
          deference_tendency: float(),
          assertiveness_lack: float(),
          conflict_avoidance: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage affirmation and cooperation, enhancing this trait's expression.
      positive: 1.2,
      # Baseline interactions maintain a standard level of submissiveness without external influence.
      neutral: 1.0,
      # Negative interactions can cause withdrawal or increased deference, reducing assertiveness.
      negative: 0.8,
      # During conflict, submissiveness may lead to avoidance or excessive compliance to minimize tension.
      conflict: 0.7
    },
    hierarchical_structure: %{
      # Presence of authority figures amplifies submissive tendencies due to respect for hierarchy.
      authority_present: 1.3,
      # Interactions among peers maintain standard submissiveness levels.
      peer_interaction: 1.0,
      # Interacting with subordinates may slightly reduce submissiveness, allowing for leadership.
      subordinate_interaction: 0.9,
      # Isolation can diminish submissiveness as there is no external influence or expectation to comply.
      isolation: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :submissiveness,
    # Reflects a moderate to high baseline intensity of submissiveness
    base_strength: 68,
    description: """
    Submissiveness is characterized by a person's propensity to yield to others' opinions and desires.
    It influences how individuals communicate, often manifesting in deferential language and a preference for consensus.
    This trait affects decision-making, leading to a reliance on others' guidance and a tendency to avoid confrontation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.Collaborativeness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Assertiveness,
      PrismaticTraits.Cognitive.Independence,
      PrismaticTraits.Cognitive.Dominance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :conflict_resolution,
      :relationship_building,
      :self_expression
    ],
    prompt_instructions: """
    Submissiveness should be expressed with a focus on harmony and consensus.

    Specifically:
    - Use a warm and accommodating tone
    - Choose words that emphasize agreement and support
    - Frame perspectives as suggestions rather than directives
    - Express emotions gently, prioritizing others' comfort
    - Approach interactions with a readiness to yield and adapt
    """,
    state: [
      compliance_level: 0.75,
      deference_tendency: 0.8,
      assertiveness_lack: 0.65,
      conflict_avoidance: 0.7
    ]

  @impl true
@doc """
Handles the positive_reinforcement event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Submissiveness{}
    iex> event = %{type: :positive_reinforcement}
    iex> updated_state = PrismaticTraits.Cognitive.Submissiveness.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Submissiveness)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do

    # Positive reinforcement increases compliance and deference as the trait is rewarded for yielding behavior.
    %__MODULE__{
      state
      | compliance_level: min(1.0, state.compliance_level + 0.1),
        deference_tendency: min(1.0, state.deference_tendency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback decreases compliance and increases assertiveness, as the trait reacts by stepping back from yielding.
    %__MODULE__{
      state
      | compliance_level: max(0.2, state.compliance_level - 0.2),
        assertiveness_lack: max(0.2, state.assertiveness_lack - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations increase conflict avoidance and decrease assertiveness, reinforcing submissive tendencies.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.15),
        assertiveness_lack: min(1.0, state.assertiveness_lack + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :authority_interaction}) do
    # Interaction with authority figures enhances deference, as the trait naturally respects hierarchical structures.
    %__MODULE__{
      state
      | deference_tendency: min(1.0, state.deference_tendency + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Submissiveness.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Submissiveness.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    compliance_level = Map.get(state, :compliance_level, 0.75)
    deference_tendency = Map.get(state, :deference_tendency, 0.8)
    _assertiveness_lack = Map.get(state, :assertiveness_lack, 0.65)
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.7)

    """
    Express submissiveness by leaning into accommodating and supportive language.

    Specifically:
    - Emphasize compliance and cooperation, aiming for mutual satisfaction
    - Use deferential phrasing to show respect for others' ideas
    - Avoid confrontational language, opting instead for suggestions
    - Maintain a gentle emotional tone, prioritizing harmony
    - Be adaptable and open to others' input, highlighting flexibility
    """
  end
end

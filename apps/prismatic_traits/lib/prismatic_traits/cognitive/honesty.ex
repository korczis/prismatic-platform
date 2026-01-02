defmodule PrismaticTraits.Cognitive.Honesty do
  @moduledoc """
  Honesty trait implementation representing a commitment to truthfulness and transparency.

  This trait reflects a tendency toward sincerity and authenticity and influences communication, decision-making, and interpersonal relationships.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `truthful_communication` - Truthful communication (0.0 to 1.0)
  - `ethical_decision_making` - Ethical decision making (0.0 to 1.0)
  - `relationship_trust` - Relationship trust (0.0 to 1.0)
  - `authentic_self_expression` - Authentic self expression (0.0 to 1.0)
  - `transparency_in_actions` - Transparency in actions (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          truthful_communication: float(),
          ethical_decision_making: float(),
          relationship_trust: float(),
          authentic_self_expression: float(),
          transparency_in_actions: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, honesty is encouraged and reinforced, leading to open communication.
      positive: 1.2,
      # Baseline, reflects standard honest behavior without additional influence.
      neutral: 1.0,
      # In negative interactions, honesty may be hindered by fear of conflict or misunderstanding.
      negative: 0.8,
      # During conflict, honesty might be suppressed to avoid escalation or to protect oneself.
      conflict: 0.7
    },
    social_pressure: %{
      # Supportive environments enhance honesty by fostering a safe space for truthfulness.
      supportive: 1.3,
      # Neutral social pressure has no significant impact on the honesty trait.
      indifferent: 1.0,
      # Hostile environments discourage honesty, as individuals may fear repercussions.
      hostile: 0.6,
      # Environments that promote deceit can severely dampen the honesty trait.
      deceitful: 0.5
    },
    personal_stakes: %{
      # With low personal stakes, individuals are more likely to be honest.
      low: 1.1,
      # Baseline, reflects typical honesty when stakes are manageable.
      moderate: 1.0,
      # High stakes can pressure individuals to compromise honesty to protect interests.
      high: 0.7,
      # In critical situations, honesty might be compromised to avert severe consequences.
      critical: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :honesty,
    base_strength: 70,
    description: """
    Honesty represents a deep-rooted inclination towards truthfulness and integrity in all forms of communication and decision-making. 
    It influences how individuals express themselves, prioritize transparency, and engage in ethical behavior, fostering trust and reliability in relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Integrity,
      PrismaticTraits.Cognitive.SelfAwareness,
      PrismaticTraits.Cognitive.Openness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Deceitfulness,
      PrismaticTraits.Cognitive.Manipulativeness,
      PrismaticTraits.Cognitive.Secrecy,
      PrismaticTraits.Cognitive.Cunning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :truthful_communication,
      :ethical_decision_making,
      :relationship_trust,
      :authentic_self_expression,
      :transparency_in_actions
    ],
    prompt_instructions: """
    Express honesty by prioritizing clarity and truth in all interactions.

    Specifically:
    - Use straightforward and clear language.
    - Avoid ambiguity and be direct in communication.
    - Frame perspectives with a focus on ethical considerations.
    - Express emotions genuinely and without exaggeration.
    - Approach interactions with transparency and openness.
    """,
    state: [
      truthful_communication: 0.8,
      ethical_decision_making: 0.75,
      relationship_trust: 0.7,
      authentic_self_expression: 0.85,
      transparency_in_actions: 0.8
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Honesty{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.Honesty.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Honesty)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # Positive interactions boost the confidence in being truthful, enhancing honest expression.
    %__MODULE__{
      state
      | truthful_communication: min(1.0, state.truthful_communication + 0.1),
        relationship_trust: min(1.0, state.relationship_trust + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can cause individuals to be more guarded, reducing honest expression.
    %__MODULE__{
      state
      | truthful_communication: max(0.2, state.truthful_communication - 0.2),
        relationship_trust: max(0.2, state.relationship_trust - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_situation}) do
    # High stakes can lead to compromised honesty as individuals protect their interests.
    %__MODULE__{
      state
      | ethical_decision_making: max(0.2, state.ethical_decision_making - 0.15),
        transparency_in_actions: max(0.2, state.transparency_in_actions - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments encourage individuals to express themselves more honestly.
    %__MODULE__{
      state
      | authentic_self_expression: min(1.0, state.authentic_self_expression + 0.2),
        transparency_in_actions: min(1.0, state.transparency_in_actions + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Honesty.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Honesty.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    truthful_communication = Map.get(state, :truthful_communication, 0.8)
    _ethical_decision_making = Map.get(state, :ethical_decision_making, 0.75)
    _relationship_trust = Map.get(state, :relationship_trust, 0.7)
    _authentic_self_expression = Map.get(state, :authentic_self_expression, 0.85)
    _transparency_in_actions = Map.get(state, :transparency_in_actions, 0.8)

    """
    Express honesty with a focus on clear and truthful communication.

    Specifically:
    - Use straightforward and unambiguous language.
    - Maintain a tone of sincerity and authenticity.
    - Frame perspectives with integrity and ethical responsibility.
    - Express emotions honestly, without pretense or exaggeration.
    - Approach all interactions with openness and a willingness to share.
    """
  end
end

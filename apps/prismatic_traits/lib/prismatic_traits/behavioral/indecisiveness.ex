defmodule PrismaticTraits.Behavioral.Indecisiveness do
  @moduledoc """
  Indecisiveness trait implementation representing an individual's propensity to oscillate between choices and struggle with decision-making.

  This trait reflects a tendency toward uncertainty, hesitation, and wavering thoughts and influences decision-making, commitment, and response to complex scenarios.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the individual feels more confident and supported, slightly reducing indecisiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions amplify self-doubt, increasing indecisiveness.
      negative: 0.8,
      # During conflict, decisiveness drops significantly as anxiety and pressure build.
      conflict: 0.7
    },
    decision_urgency: %{
      # Urgent decisions exacerbate stress, severely impacting decisiveness.
      urgent: 0.6,
      # Moderate urgency maintains a level of pressure that complicates decision-making.
      moderate: 0.9,
      # Low urgency allows for more reflection, slightly easing indecisiveness.
      low: 1.1
    },
    social_dynamics: %{
      # A supportive environment boosts confidence, reducing indecisiveness.
      supportive: 1.3,
      # Competitive scenarios increase pressure, heightening indecisiveness.
      competitive: 0.75,
      # Isolation leads to overthinking, thus increasing indecisiveness.
      isolated: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :indecisiveness,
    # Reflects a moderately strong tendency towards indecisiveness
    base_strength: 70,
    description: """
    This trait captures the essence of an individual's struggle to make definitive choices, often leading to prolonged deliberation and hesitation.
    Indecisiveness influences an individual's ability to commit to decisions, adapt to changing circumstances, and maintain confidence in their choices.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Decisiveness,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Confidence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :commitment_level,
      :stress_response,
      :confidence_in_choices,
      :perseverance_under_pressure
    ],
    prompt_instructions: """
    Express indecisiveness with a focus on considering multiple viewpoints and alternatives.

    Specifically:
    - Use tentative and exploratory language
    - Highlight the complexities and nuances of situations
    - Frame perspectives with caution and openness to change
    - Convey emotions with subtlety and introspection
    - Approach interactions with a balance of caution and curiosity
    """,
    state: [
      decision_making: 0.6,
      stress_response: 0.7,
      confidence_in_choices: 0.5,
      perseverance_under_pressure: 0.65,
      commitment_level: 0.55
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :pressure_increase}) do
    # Under increased pressure, the trait shows heightened indecisiveness as stress response and commitment level are affected.
    %__MODULE__{
      state
      | stress_response: min(1.0, state.stress_response + 0.15),
        commitment_level: max(0.0, state.commitment_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support boosts confidence, easing indecisiveness and increasing commitment level.
    %__MODULE__{
      state
      | confidence_in_choices: min(1.0, state.confidence_in_choices + 0.2),
        commitment_level: min(1.0, state.commitment_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_information}) do
    # New information can create more options, potentially increasing indecisiveness unless processed effectively.
    %__MODULE__{
      state
      | decision_making: max(0.0, state.decision_making - 0.1),
        perseverance_under_pressure: min(1.0, state.perseverance_under_pressure + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    confidence_in_choices = Map.get(state, :confidence_in_choices, 0.5)

    """
    Reflect indecisiveness through language that explores possibilities and embraces uncertainty.

    Specifically:
    - Use language that acknowledges complexity and refrains from definitive statements
    - Consider multiple outcomes and express openness to various paths
    - Emphasize a thoughtful and deliberate approach to decision-making
    - Balance caution with curiosity, especially when new information arises
    - Maintain an adaptable perspective, allowing for reassessment as needed
    """
  end
end

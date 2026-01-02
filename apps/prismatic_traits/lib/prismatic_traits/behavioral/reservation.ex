defmodule PrismaticTraits.Behavioral.Reservation do
  @moduledoc """
  Reservation trait implementation representing a cautious approach to interactions and decisions.

  This trait reflects a tendency toward careful deliberation and influences cautious and reserved behaviors, particularly in new or uncertain situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce confidence in careful approaches
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to increased caution and withdrawal
      negative: 0.8,
      # Conflict can heighten a reserved approach, leading to retreat or avoidance
      conflict: 0.7
    },
    social_environment: %{
      # Supportive environments encourage a more open reserved nature
      supportive: 1.3,
      # Competitive settings may increase reservation due to fear of judgment
      competitive: 0.9,
      # Unfamiliar environments intensify reservation as caution prevails
      unfamiliar: 0.7,
      # Familiar settings can slightly ease reservation, allowing for more engagement
      familiar: 1.1
    },
    decision_making: %{
      # Clear decision paths support the reserved trait's need for certainty
      clear: 1.1,
      # Ambiguity exacerbates reservation, increasing hesitation
      ambiguous: 0.8,
      # High stakes amplify cautious behavior, reducing assertiveness
      high_stakes: 0.7,
      # Low stakes provide a buffer, reducing the intensity of reservation
      low_stakes: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :reservation,
    # Reflects a moderate intensity of reservation
    base_strength: 68,
    description: """
    The Reservation trait encapsulates a cautious and deliberate approach to interactions and decision-making. 
    Individuals with this trait often exhibit reserved behaviors, preferring to observe and analyze before acting. 
    This trait influences communication styles to be more thoughtful and less impulsive, often reflecting a preference for safety and predictability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Interpersonal.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Interpersonal.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :communication_style,
      :interaction_engagement,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express reservation through cautious and deliberate communication.

    Specifically:
    - Maintain a thoughtful and measured tone
    - Use precise and careful language
    - Frame perspectives with consideration and depth
    - Express emotions subtly, focusing on nuance
    - Approach interactions with a focus on listening and reflecting
    """,
    state: [
      risk_assessment: 0.75,
      decision_making: 0.7,
      communication_style: 0.65,
      interaction_engagement: 0.6,
      emotional_regulation: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance the comfort level, slightly reducing reservation
    %__MODULE__{
      state
      | interaction_engagement: min(1.0, state.interaction_engagement + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stakes_decision}) do
    # High stakes decisions increase reservation, making individuals more cautious
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        risk_assessment: max(0.2, state.risk_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios trigger a retreat, intensifying reservation
    %__MODULE__{
      state
      | interaction_engagement: max(0.2, state.interaction_engagement - 0.2),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :clarity_in_decision}) do
    # Clarity in decision-making supports reducing reservation, enhancing decision confidence
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_style = Map.get(state, :communication_style, 0.65)
    interaction_engagement = Map.get(state, :interaction_engagement, 0.6)

    """
    Express reservation by focusing on careful and deliberate communication.

    Specifically:
    - Maintain a thoughtful and measured tone, ensuring clarity and precision
    - Emphasize reflective language, considering multiple angles and outcomes
    - Balance emotional expression with subtlety, ensuring stability in interactions
    - Foster a listening-first approach, valuing observation over immediate action
    """
  end
end

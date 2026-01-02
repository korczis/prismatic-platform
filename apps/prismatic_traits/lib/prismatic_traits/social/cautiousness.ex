defmodule PrismaticTraits.Social.Cautiousness do
  @moduledoc """
  Cautiousness trait implementation representing an individual's careful and considered approach to social interactions.

  This trait reflects a tendency toward careful deliberation, risk aversion, and a preference for stable environments, influencing behaviors such as conflict avoidance and meticulous planning.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster the cautious individual's confidence in their social environment.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions cause increased wariness and introversion.
      negative: 0.8,
      # Conflicts exacerbate the cautious tendency to withdraw and avoid confrontation.
      conflict: 0.6
    },
    social_setting: %{
      # Familiar settings enhance comfort and openness.
      familiar: 1.2,
      # Unfamiliar settings lead to reserved and careful behavior.
      unfamiliar: 0.9,
      # Crowded environments tend to overwhelm and heighten caution.
      crowded: 0.75,
      # Intimate settings allow for greater trust and reduced anxiety.
      intimate: 1.3
    },
    decision_making: %{
      # Rapid decision-making induces stress and increases hesitation.
      rapid: 0.7,
      # Deliberate approaches align well with cautious thinking, fostering confidence.
      deliberate: 1.3,
      # Uncertainty prompts increased scrutiny and risk assessment.
      uncertain: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :cautiousness,
    base_strength: 65,
    description: """
    Cautiousness in social settings is characterized by a thoughtful and measured approach to interactions.
    Individuals with this trait often exhibit behaviors such as careful planning, risk avoidance, and a preference for familiar environments.
    Communication is typically deliberate and considerate, with an emphasis on minimizing conflict and ensuring stability.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Social.Boldness,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :conflict_avoidance,
      :social_planning,
      :emotional_regulation,
      :communication_tone
    ],
    prompt_instructions: """
    Express cautiousness by highlighting a reserved and thoughtful demeanor in interactions.

    Specifically:
    - Maintain a calm and measured tone
    - Use precise and careful language
    - Frame perspectives with consideration of potential risks
    - Express emotions subtly and with restraint
    - Approach interactions with an emphasis on stability and predictability
    """,
    state: [
      risk_assessment: 0.8,
      conflict_avoidance: 0.85,
      social_planning: 0.75,
      emotional_regulation: 0.7,
      communication_tone: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # A positive interaction increases confidence and reduces perceived social risk
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        social_planning: min(1.0, state.social_planning + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # A negative interaction heightens cautiousness and reinforces conflict avoidance
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.1),
        emotional_regulation: max(0.5, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_setting}) do
    # Being in a familiar setting enhances comfort and lowers social defenses
    %__MODULE__{
      state
      | communication_tone: min(1.0, state.communication_tone + 0.1),
        risk_assessment: max(0.7, state.risk_assessment - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_event}) do
    # An unexpected event triggers a reassessment of risk and increases caution
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.15),
        social_planning: max(0.6, state.social_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    conflict_avoidance = Map.get(state, :conflict_avoidance, 0.85)
    _social_planning = Map.get(state, :social_planning, 0.75)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    communication_tone = Map.get(state, :communication_tone, 0.8)

    """
    Express cautiousness by being deliberate and considerate in social interactions.

    Specifically:
    - Maintain a composed and careful tone, especially important due to your risk assessment being #{risk_assessment}.
    - Employ precise language to avoid misunderstandings, aligning with your communication tone of #{communication_tone}.
    - Avoid conflicts actively, as indicated by your high conflict avoidance parameter of #{conflict_avoidance}.
    - Approach conversations with an emphasis on fostering a stable and predictable environment.
    """
  end
end

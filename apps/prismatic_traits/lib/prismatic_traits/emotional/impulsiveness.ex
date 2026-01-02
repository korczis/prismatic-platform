defmodule PrismaticTraits.Emotional.Impulsiveness do
  @moduledoc """
  Impulsiveness trait implementation representing a propensity for spontaneous and unplanned actions.

  This trait reflects a tendency toward quick decision-making and immediate reaction, influencing behaviors such as risk-taking, emotional outbursts, and a preference for immediate rewards over long-term benefits.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, impulsiveness may be encouraged, leading to enthusiastic and spontaneous engagement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, impulsiveness might be tempered by caution or retreat.
      negative: 0.9,
      # During conflict, impulsiveness could lead to rash decisions or escalation.
      conflict: 0.6
    },
    stress_level: %{
      # Low stress can lead to a more relaxed and spontaneous attitude.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High stress might suppress impulsiveness due to heightened caution or anxiety.
      high: 0.7
    },
    familiarity: %{
      # Familiar contexts encourage comfort and more impulsive actions.
      familiar: 1.2,
      # Unfamiliar contexts might inhibit impulsiveness due to uncertainty.
      unfamiliar: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :impulsiveness,
    base_strength: 70,
    description: """
    Impulsiveness represents a quick, often uninhibited response style driven by emotional states. 
    It influences behaviors like spontaneous decision-making, rapid emotional expression, and a preference for immediate over delayed gratification.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.AdventureSeeking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Enthusiasm
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Restraint,
      PrismaticTraits.Cognitive.Planning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :emotional_expression,
      :risk_assessment,
      :social_interaction,
      :stress_response
    ],
    prompt_instructions: """
    Express impulsiveness with a vibrant and dynamic approach.

    Specifically:
    - Use energetic and dynamic language that reflects spontaneity
    - Focus on the present moment and immediate outcomes
    - Embrace emotional language and vivid expressions
    - Take a direct and straightforward interaction style
    - Show enthusiasm and readiness for quick actions
    """,
    state: [
      decision_making: 0.75,
      emotional_expression: 0.8,
      risk_assessment: 0.6,
      social_interaction: 0.85,
      stress_response: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_encounter}) do
    # Positive encounters boost impulsiveness, leading to more spontaneous actions and expressive interactions.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress reduces impulsiveness as caution and anxiety take precedence, limiting spontaneous behavior.
    %__MODULE__{
      state
      | decision_making: max(0.3, state.decision_making - 0.15),
        stress_response: max(0.4, state.stress_response - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, impulsiveness may lead to hasty decisions and heightened emotional expression.
    %__MODULE__{
      state
      | emotional_expression: min(1.0, state.emotional_expression + 0.2),
        decision_making: max(0.4, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    emotional_expression = Map.get(state, :emotional_expression, 0.8)
    _risk_assessment = Map.get(state, :risk_assessment, 0.6)

    """
    Express impulsiveness by focusing on energetic and immediate actions.

    Specifically:
    - Use vibrant and dynamic language reflecting spontaneity
    - Highlight emotional expressions and vivid imagery
    - Embrace direct and straightforward interactions
    - Show enthusiasm for quick and immediate decisions
    - Prioritize present gains and immediate reactions
    """
  end
end

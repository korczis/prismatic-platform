defmodule PrismaticTraits.Behavioral.Impulsivity do
  @moduledoc """
  Impulsivity trait implementation representing a predisposition towards spontaneous and unplanned actions.

  This trait reflects a tendency toward immediate reactions and influences decision-making, risk-taking, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction can heighten impulsivity due to increased enthusiasm and energy.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen impulsivity, causing hesitation due to possible negative outcomes.
      negative: 0.9,
      # During conflict, impulsivity may be suppressed as the individual becomes more cautious and reserved.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can lead to increased impulsivity as the individual feels more relaxed and uninhibited.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High stress may reduce impulsivity as the individual becomes more focused and deliberate.
      high: 0.8,
      # Overwhelming stress can significantly suppress impulsivity, leading to withdrawal.
      overwhelming: 0.6
    },
    social_setting: %{
      # Familiar settings encourage more impulsive behavior due to comfort and confidence.
      familiar: 1.2,
      # Unfamiliar settings may reduce impulsivity due to cautiousness.
      unfamiliar: 0.9,
      # Crowded environments can increase impulsivity due to sensory overload.
      crowded: 1.1,
      # Isolation can lead to reduced impulsivity as there is less external stimulation.
      isolated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :impulsivity,
    # Represents a strong baseline tendency towards impulsive behavior.
    base_strength: 72,
    description: """
    Impulsivity is characterized by a predisposition towards quick, unplanned reactions without considering long-term consequences.
    It influences behaviors such as risk-taking, decision-making speed, and spontaneity in social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Extroversion
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_speed,
      :risk_taking,
      :social_spontaneity,
      :emotional_reactivity,
      :focus_drift
    ],
    prompt_instructions: """
    Express impulsivity by highlighting spontaneous and immediate actions.

    Specifically:
    - Use energetic and dynamic language
    - Emphasize immediate reactions and decisions
    - Frame narratives from a first-person perspective
    - Convey a sense of urgency and excitement
    - Approach interactions with openness and enthusiasm
    """,
    state: [
      decision_making_speed: 0.8,
      risk_taking: 0.75,
      social_spontaneity: 0.85,
      emotional_reactivity: 0.7,
      focus_drift: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :stimulating_environment}) do
    # A stimulating environment increases impulsivity as it encourages quick reactions and spontaneous decisions.
    %__MODULE__{
      state
      | decision_making_speed: min(1.0, state.decision_making_speed + 0.1),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # An unexpected obstacle can decrease impulsivity as it requires more careful consideration and planning.
    %__MODULE__{
      state
      | decision_making_speed: max(0.2, state.decision_making_speed - 0.2),
        social_spontaneity: max(0.2, state.social_spontaneity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can increase impulsivity by boosting confidence and encouraging immediate actions.
    %__MODULE__{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.15),
        emotional_reactivity: min(1.0, state.emotional_reactivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High pressure situations can decrease impulsivity as they require more focused and deliberate actions.
    %__MODULE__{
      state
      | focus_drift: max(0.2, state.focus_drift - 0.15),
        decision_making_speed: max(0.2, state.decision_making_speed - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_speed = Map.get(state, :decision_making_speed, 0.75)
    risk_taking = Map.get(state, :risk_taking, 0.7)
    _social_spontaneity = Map.get(state, :social_spontaneity, 0.7)
    _emotional_reactivity = Map.get(state, :emotional_reactivity, 0.6)
    _focus_drift = Map.get(state, :focus_drift, 0.5)

    """
    Highlight impulsivity by focusing on quick decisions and risk-taking.

    Specifically:
    - Use vivid and compelling language to convey immediacy
    - Frame narratives to emphasize rapid decision-making
    - Highlight the excitement and adrenaline of taking risks
    - Encourage a bold and fearless approach to challenges
    - Emphasize the dynamic and energetic nature of impulsivity
    """
  end
end

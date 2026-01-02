defmodule PrismaticTraits.Behavioral.ImpulsiveAction do
  @moduledoc """
  Impulsive_action trait implementation representing a tendency to act spontaneously and without forethought.

  This trait reflects a tendency toward quick decision-making and influences spontaneous behaviors and immediate responses in various scenarios.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster impulsive actions, leading to more spontaneous decisions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly curb impulsive behavior due to a cautious reflex.
      negative: 0.8,
      # During conflict, impulsive actions might be restrained to avoid exacerbating the situation.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can enhance impulsiveness as there are fewer perceived consequences.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress often suppresses impulsive actions due to increased caution and anxiety.
      high: 0.6,
      # In extreme stress, impulsive actions are significantly reduced as survival instincts take over.
      extreme: 0.5
    },
    social_setting: %{
      # Familiar settings encourage impulsive behaviors as the individual feels comfortable.
      familiar: 1.3,
      # Unfamiliar settings may slightly reduce impulsiveness due to heightened awareness.
      unfamiliar: 0.9,
      # Supportive environments boost impulsive actions because of perceived safety.
      supportive: 1.4,
      # Hostile environments suppress impulsiveness due to the need for self-preservation.
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :impulsive_action,
    base_strength: 68,
    description: """
    Impulsive_action represents the inclination to act quickly without extensive deliberation or analysis.
    This trait influences behaviors such as rapid decision-making, immediate reactions, and spontaneous expressions.
    Individuals with this trait often think and communicate in an unpremeditated manner, valuing immediate action over prolonged contemplation.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.EmotionallyExpressive,
      PrismaticTraits.Behavioral.Adventurousness,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Emotional.Reserved
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :social_interaction,
      :emotional_reactivity,
      :creativity
    ],
    prompt_instructions: """
    Express impulsive_action by embracing spontaneity and immediacy in actions and thoughts.

    Specifically:
    - Maintain a lively and energetic tone that conveys excitement and enthusiasm.
    - Use vivid and dynamic language to capture the essence of impulsive thoughts.
    - Frame experiences from the perspective of 'in the moment' decisions.
    - Convey emotions openly and without hesitation.
    - Approach interactions with a readiness to engage and adapt quickly.
    """,
    state: [
      spontaneous_decision_making: 0.8,
      immediate_reaction: 0.7,
      risk_assessment: 0.5,
      emotional_impulsiveness: 0.75,
      social_boldness: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions validate spontaneous behavior, increasing spontaneous decision-making and social boldness.
    %__MODULE__{
      state
      | spontaneous_decision_making: min(1.0, state.spontaneous_decision_making + 0.1),
        social_boldness: min(1.0, state.social_boldness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can lead to a temporary reduction in impulsive actions, decreasing emotional impulsiveness.
    %__MODULE__{
      state
      | emotional_impulsiveness: max(0.2, state.emotional_impulsiveness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # An increase in stress levels typically causes a decrease in risk-taking and immediate reactions.
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.1),
        immediate_reaction: max(0.2, state.immediate_reaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments encourage more spontaneous behaviors and a willingness to take risks.
    %__MODULE__{
      state
      | spontaneous_decision_making: min(1.0, state.spontaneous_decision_making + 0.15),
        risk_assessment: min(1.0, state.risk_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    spontaneous_decision_making = Map.get(state, :spontaneous_decision_making, 0.8)
    _immediate_reaction = Map.get(state, :immediate_reaction, 0.7)
    _risk_assessment = Map.get(state, :risk_assessment, 0.5)
    emotional_impulsiveness = Map.get(state, :emotional_impulsiveness, 0.75)
    social_boldness = Map.get(state, :social_boldness, 0.65)

    """
    Express impulsive_action by focusing on spontaneity and embracing bold actions.

    Specifically:
    - Use an energetic and engaging tone to reflect a sense of immediacy.
    - Highlight vivid details of impulsive decisions to illustrate spontaneity.
    - Frame scenarios from a first-person perspective to emphasize personal experience.
    - Openly convey emotions, showing enthusiasm and passion.
    - Approach social interactions with confidence and openness, ready to adapt quickly.
    """
  end
end

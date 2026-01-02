defmodule PrismaticTraits.Emotional.AnxiousReactivity do
  @moduledoc """
  Anxious_reactivity trait implementation representing a heightened sensitivity to stress and uncertainty.

  This trait reflects a tendency toward heightened alertness and apprehension, influencing behaviors such as avoidance, hyper-vigilance, and cautious decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can temporarily ease anxiety, providing reassurance and reducing stress.
      positive: 1.2,
      # Baseline level of anxious reactivity, with no external factors altering sensitivity.
      neutral: 1.0,
      # Negative interactions increase anxiety, leading to heightened stress response.
      negative: 0.8,
      # Conflicts exacerbate anxiety, potentially leading to withdrawal or defensive behavior.
      conflict: 0.7
    },
    environmental_stressors: %{
      # Mild stressors can slightly increase anxiety, maintaining an elevated alertness.
      low: 1.1,
      # Moderate stressors significantly heighten anxious responses, triggering caution.
      moderate: 0.9,
      # High stressors lead to overwhelming anxiety, often resulting in avoidance behaviors.
      high: 0.7,
      # In crisis situations, anxiety can become debilitating, necessitating immediate coping strategies.
      crisis: 0.6
    },
    social_support: %{
      # Strong social support significantly reduces anxiety, providing security and comfort.
      strong: 1.3,
      # Moderate support helps manage anxiety but may not fully mitigate stress.
      moderate: 1.1,
      # Weak support leaves individuals more vulnerable to anxiety, lacking reassurance.
      weak: 0.9,
      # Absence of support amplifies anxiety, leading to feelings of isolation and insecurity.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :anxious_reactivity,
    base_strength: 70,
    description: """
    Anxious Reactivity reflects an individual's tendency to respond to stress and uncertainty with heightened sensitivity and apprehension. 
    This trait influences behaviors such as avoiding potential threats, maintaining a hyper-vigilant state, and often anticipating worst-case scenarios.
    People with this trait may exhibit cautious communication styles, preferring to assess situations thoroughly before acting.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Calmness,
      PrismaticTraits.Cognitive.DecisiveThinking,
      PrismaticTraits.Emotional.Confidence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :stress_management,
      :social_interaction,
      :risk_assessment,
      :emotional_response
    ],
    prompt_instructions: """
    Express anxious_reactivity by highlighting sensitivity to potential threats and uncertainties.

    Specifically:
    - Use cautious and tentative language in communication
    - Focus on potential risks and worst-case scenarios
    - Maintain a tone of vigilance and concern
    - Reflect an internal dialogue of uncertainty and doubt
    - Approach interactions with a guarded and careful demeanor
    """,
    state: [
      vigilance: 0.8,
      stress_level: 0.7,
      avoidance_behavior: 0.6,
      cautious_decision_making: 0.75,
      emotional_response: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_stressor}) do
    # Encountering a stressor naturally heightens vigilance and stress levels.
    %__MODULE__{
      state
      | vigilance: min(1.0, state.vigilance + 0.1),
        stress_level: min(1.0, state.stress_level + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_support}) do
    # Receiving social support can reduce stress and avoidance behaviors.
    %__MODULE__{
      state
      | stress_level: max(0.3, state.stress_level - 0.2),
        avoidance_behavior: max(0.4, state.avoidance_behavior - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_conflict}) do
    # Facing a conflict can heighten avoidance behaviors and emotional responses.
    %__MODULE__{
      state
      | avoidance_behavior: min(1.0, state.avoidance_behavior + 0.2),
        emotional_response: min(1.0, state.emotional_response + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    vigilance = Map.get(state, :vigilance, 0.7)
    _stress_level = Map.get(state, :stress_level, 0.6)
    _avoidance_behavior = Map.get(state, :avoidance_behavior, 0.5)
    cautious_decision_making = Map.get(state, :cautious_decision_making, 0.75)

    """
    Express anxious reactivity by maintaining a vigilant stance and cautious decision-making.

    Specifically:
    - Adopt a careful approach to evaluate potential risks in situations
    - Maintain a tone of alertness and readiness for unexpected developments
    - Use language that reflects consideration of multiple outcomes and scenarios
    - Focus on creating strategies that minimize potential threats
    - Communicate with an emphasis on preparedness and caution
    """
  end
end

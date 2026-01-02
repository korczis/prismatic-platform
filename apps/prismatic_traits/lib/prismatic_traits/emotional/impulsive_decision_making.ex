defmodule PrismaticTraits.Emotional.ImpulsiveDecisionMaking do
  @moduledoc """
  Impulsive_decision_making trait implementation representing a spontaneous and reactive decision-making style driven by emotions.

  This trait reflects a tendency toward quick, emotion-driven choices and influences behaviors such as risk-taking, emotional reactivity, and a preference for immediate gratification.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage spontaneous actions and reinforce the impulsive nature.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen impulsive tendencies but may lead to emotional turmoil.
      negative: 0.8,
      # Conflicts may trigger defensive impulsivity, resulting in rash decisions.
      conflict: 0.7
    },
    stress_level: %{
      # High stress can amplify impulsivity as a coping mechanism.
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Lower stress levels tend to moderate impulsive behaviors.
      low: 0.9
    },
    time_pressure: %{
      # Urgent scenarios can greatly enhance impulsive decision-making to quickly resolve situations.
      urgent: 1.4,
      # Baseline
      moderate: 1.0,
      # Relaxed environments reduce the need for impulsive actions.
      relaxed: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :impulsive_decision_making,
    base_strength: 70,
    description: """
    Impulsive Decision Making is characterized by a readiness to act on emotions and instincts without thorough deliberation. Individuals with this trait are often quick to respond to stimuli, valuing immediate outcomes over long-term considerations. This trait influences behaviors such as taking risks, responding swiftly to changes in environment, and expressing emotions openly.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Intuition,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.SelfControl,
      PrismaticTraits.Behavioral.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_taking,
      :emotional_responsiveness,
      :decision_speed,
      :spontaneity
    ],
    prompt_instructions: """
    Express impulsive decision-making through dynamic and energetic language. Use vivid and emotive word choices that convey urgency and excitement. Frame situations from a first-person perspective, emphasizing immediacy and personal engagement. Express emotions openly and prioritize interaction that is direct and unfiltered.
    """,
    state: [
      emotional_intensity: 0.8,
      decision_speed: 0.75,
      risk_taking: 0.7,
      spontaneity: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the impulsive decision-making tendency by reinforcing open emotional expression and quick responses.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        spontaneity: min(1.0, state.spontaneity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions might dampen impulsivity momentarily but could lead to an increased emotional response later.
    %__MODULE__{
      state
      | emotional_intensity: max(0.5, state.emotional_intensity - 0.1),
        risk_taking: max(0.6, state.risk_taking - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_scenario}) do
    # Urgent scenarios heighten the impulsive nature, pushing immediate decision-making and risk-taking.
    %__MODULE__{
      state
      | decision_speed: min(1.0, state.decision_speed + 0.15),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts may lead to a defensive impulsivity, causing a decrease in thoughtful decision-making.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.05),
        decision_speed: max(0.6, state.decision_speed - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.8)
    decision_speed = Map.get(state, :decision_speed, 0.75)

    """
    Express impulsive decision-making by embracing the flow of emotions and rapid decision-making processes.

    Specifically:
    - Use expressive and animated language to convey emotions
    - Highlight the urgency and immediacy of decisions
    - Emphasize a preference for quick outcomes and dynamic interactions
    - Allow for fluid transitions between ideas without overthinking
    - Maintain a tone that is lively and engaging, mirroring the fast-paced nature of impulsive decisions
    """
  end
end

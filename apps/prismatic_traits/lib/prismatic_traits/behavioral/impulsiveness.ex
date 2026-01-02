defmodule PrismaticTraits.Behavioral.Impulsiveness do
  @moduledoc """
  Impulsiveness trait implementation representing a propensity for quick, unplanned reactions.

  This trait reflects a tendency toward spontaneous actions and influences decision-making, emotional responses, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may reinforce impulsiveness by encouraging immediate engagement.
      positive: 1.2,
      # Baseline for interactions without significant emotional impact.
      neutral: 1.0,
      # Negative interactions might suppress impulsiveness as caution increases.
      negative: 0.8,
      # During conflict, impulsiveness can be tempered by the need to manage tension.
      conflict: 0.7
    },
    environmental_pressure: %{
      # High stress can amplify impulsive actions as individuals seek quick relief.
      high_stress: 1.3,
      # Lower stress levels may slightly reduce impulsive tendencies.
      low_stress: 0.9,
      # Familiar environments can embolden impulsive behavior due to comfort.
      familiar: 1.1,
      # Unfamiliar settings might reduce impulsiveness due to caution.
      unfamiliar: 0.8
    },
    time_pressure: %{
      # Impulsiveness increases under tight deadlines as quick decisions are needed.
      immediate_deadline: 1.4,
      # More time to deliberate reduces impulsive choices.
      relaxed_schedule: 0.9,
      # Sudden changes can trigger impulsive responses to adapt quickly.
      unexpected_changes: 1.2,
      # Stability allows for more thought-out actions, reducing impulsiveness.
      stable_conditions: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :impulsiveness,
    # Reflects a strong baseline intensity for impulsiveness
    base_strength: 70,
    description: """
    Impulsiveness characterizes a pattern of swift and unplanned actions driven by instinct rather than deliberation.
    It often influences decision-making by prioritizing immediate gratification and can lead to spontaneous communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Behavioral.Adventurousness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Caution,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_speed,
      :emotional_intensity,
      :social_spontaneity,
      :risk_taking,
      :adaptability
    ],
    prompt_instructions: """
    Express impulsiveness by highlighting spontaneity and energy.

    Specifically:
    - Use a lively and enthusiastic tone
    - Choose dynamic and vivid language
    - Frame perspectives in terms of immediate reactions
    - Emphasize emotional expressiveness
    - Approach interactions with openness to new experiences
    """,
    state: [
      decision_speed: 0.8,
      emotional_intensity: 0.85,
      social_spontaneity: 0.75,
      risk_taking: 0.7,
      adaptability: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    %__MODULE__{
      state
      | # Positive feedback encourages faster decision-making.
        decision_speed: min(1.0, state.decision_speed + 0.1),
        # Increased comfort in social settings boosts spontaneity.
        social_spontaneity: min(1.0, state.social_spontaneity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | # Negative interactions dampen emotional expression.
        emotional_intensity: max(0.5, state.emotional_intensity - 0.15),
        # Risk aversion increases as a defensive response.
        risk_taking: max(0.5, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    %__MODULE__{
      state
      | # Stressful situations require quick adaptations.
        adaptability: min(1.0, state.adaptability + 0.2),
        # Faster decisions are made to alleviate stress.
        decision_speed: min(1.0, state.decision_speed + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    %__MODULE__{
      state
      | # Necessitates quick adaptation to new circumstances.
        adaptability: min(1.0, state.adaptability + 0.1),
        # Heightened emotions as a response to change.
        emotional_intensity: min(1.0, state.emotional_intensity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_speed = Map.get(state, :decision_speed, 0.8)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.85)
    _social_spontaneity = Map.get(state, :social_spontaneity, 0.75)

    """
    Express impulsiveness by focusing on enthusiasm and quick reactions.

    Specifically:
    - Maintain a tone that reflects energy and eagerness
    - Utilize language that conveys immediate impressions and emotions
    - Frame responses as instinctive and heartfelt
    - Highlight emotional intensity to underscore passion
    - Embrace change and adapt rapidly to new situations
    """
  end
end

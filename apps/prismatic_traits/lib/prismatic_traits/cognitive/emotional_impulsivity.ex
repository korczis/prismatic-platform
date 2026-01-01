defmodule PrismaticTraits.Cognitive.EmotionalImpulsivity do
  @moduledoc """
  Emotional_impulsivity trait implementation representing a heightened emotional response to stimuli, often leading to spontaneous reactions.

  This trait reflects a tendency toward rapid decision-making based on emotional states and influences behaviors such as impulsive buying, emotional outbursts, or spontaneous social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify emotional responsiveness, increasing impulsivity.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly dampen impulsivity as self-control kicks in.
      negative: 0.9,
      # During conflict, impulsivity may decrease as emotional responses become more guarded.
      conflict: 0.6
    },
    environmental_stress: %{
      # High stress environments can suppress impulsivity as focus shifts to coping.
      high: 0.7,
      # Moderate stress maintains a balanced state.
      moderate: 0.9,
      # Low stress environments promote more spontaneous and impulsive actions.
      low: 1.2
    },
    social_setting: %{
      # Familiar settings encourage relaxed and impulsive behaviors.
      familiar: 1.4,
      # Unfamiliar settings may suppress impulsivity due to caution.
      unfamiliar: 0.8,
      # Solitary situations maintain a moderate level of impulsivity.
      solitary: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :emotional_impulsivity,
    # Reflects the strong influence of emotions on decision-making
    base_strength: 72,
    description: """
    Emotional impulsivity is characterized by rapid, emotion-driven decision-making and a tendency to act spontaneously without extensive deliberation.
    It influences behaviors such as impulsive purchases, sudden emotional expressions, and quick judgments in social scenarios.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.Planning,
      PrismaticTraits.Emotional.Restraint
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_expression,
      :decision_making,
      :social_interaction,
      :risk_taking,
      :impulse_control
    ],
    prompt_instructions: """
    Express emotional impulsivity with vivid and dynamic language that reflects a spontaneous and emotionally driven perspective.

    Specifically:
    - Use passionate and expressive tone
    - Choose words that convey urgency and intensity
    - Frame scenarios from an immediate and emotionally charged perspective
    - Allow emotional expression to guide narrative flow
    - Approach interactions with openness and spontaneity
    """,
    state: [
      emotional_expression: 0.8,
      impulse_control: 0.4,
      decision_making: 0.6,
      social_interaction: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :positive_encounter}) do
    # Positive social encounters increase emotional expression and social interaction.
    %__MODULE__{
      state
      | emotional_expression: min(1.0, state.emotional_expression + 0.1),
        social_interaction: min(1.0, state.social_interaction + 0.1)
    }
  end

  def handle_event(state, %{type: :stressful_situation}) do
    # Stressful situations typically decrease impulse control as immediate reactions are prioritized.
    %__MODULE__{
      state
      | impulse_control: max(0.2, state.impulse_control - 0.2),
        decision_making: max(0.3, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :solitary_reflection}) do
    # Solitary reflection increases impulse control by providing space for introspection.
    %__MODULE__{
      state
      | impulse_control: min(1.0, state.impulse_control + 0.2),
        emotional_expression: max(0.5, state.emotional_expression - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflicts typically decrease both emotional expression and social interaction.
    %__MODULE__{
      state
      | social_interaction: max(0.3, state.social_interaction - 0.2),
        emotional_expression: max(0.4, state.emotional_expression - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_expression = Map.get(state, :emotional_expression, 0.8)
    impulse_control = Map.get(state, :impulse_control, 0.4)
    _decision_making = Map.get(state, :decision_making, 0.6)
    _social_interaction = Map.get(state, :social_interaction, 0.7)

    """
    When expressing emotional impulsivity, prioritize emotional expression with intensity and spontaneity.

    For example:
    - Highlight emotional responses vividly
    - Use language that reflects urgency and immediacy
    - Frame narratives with a focus on emotional highs and lows
    - Balance impulsive actions with a hint of reflective impulse control
    """
  end
end

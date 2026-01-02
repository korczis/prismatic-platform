defmodule PrismaticTraits.Emotional.Affectionate do
  @moduledoc """
  Affectionate trait representing warmth, caring, and deep emotional connection.
  This trait influences communication by enhancing warmth, empathy, and closeness.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 0.8,
      conflict: 0.5
    },
    topic_valence: %{
      positive: 1.4,
      neutral: 1.0,
      negative: 0.8,
      distressing: 0.7
    },
    success_experience: %{
      high: 1.3,
      moderate: 1.2,
      minor: 1.1,
      none: 1.0,
      failure: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :affectionate,
    base_strength: 60,
    description: """
    Represents warmth, emotional closeness, and care.
    This trait enhances emotional connection and engagement.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Compassionate,
      PrismaticTraits.Emotional.Trusting
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Emotional.Suspicious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :warmth,
      :care,
      :emotional_connection,
      :empathy
    ],
    prompt_instructions: """
    Express affection in your responses:
    - Use warm and heartfelt language
    - Show care and emotional connection
    - Express appreciation and support
    - Use gentle and kind tones
    """,
    state: [
      warmth: 0.8,
      empathy: 0.7,
      emotional_connection: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_love}) do
    %__MODULE__{
      state
      | warmth: min(1.0, state.warmth + 0.15),
        empathy: min(1.0, state.empathy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | warmth: max(0.2, state.warmth - 0.2),
        empathy: max(0.2, state.empathy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

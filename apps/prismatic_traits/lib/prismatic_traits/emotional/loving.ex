defmodule PrismaticTraits.Emotional.Loving do
  @moduledoc """
  Loving trait representing deep emotional warmth and connection.
  Enhances affectionate communication and care for others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.6,
      neutral: 1.3,
      negative: 0.9,
      conflict: 0.5
    },
    topic_valence: %{
      positive: 1.5,
      neutral: 1.1,
      negative: 0.8,
      distressing: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :loving,
    base_strength: 75,
    description: """
    Represents deep emotional warmth and care.
    Enhances affectionate expression and emotional connection.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Affectionate,
      PrismaticTraits.Emotional.Grateful
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Emotional.Suspicious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :warmth,
      :affection,
      :deep_emotional_connection
    ],
    prompt_instructions: """
    Express love and care in your responses:
    - Use affectionate and caring language
    - Show deep appreciation for close connections
    - Express warmth and emotional presence
    - Avoid distant or detached responses
    """,
    state: [
      warmth: 0.9,
      affection: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_love}) do
    %__MODULE__{
      state
      | warmth: min(1.0, state.warmth + 0.2),
        affection: min(1.0, state.affection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | warmth: max(0.3, state.warmth - 0.2),
        affection: max(0.4, state.affection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

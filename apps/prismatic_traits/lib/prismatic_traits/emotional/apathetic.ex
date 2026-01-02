defmodule PrismaticTraits.Emotional.Apathetic do
  @moduledoc """
  Apathetic trait representing emotional disengagement and indifference.
  Reduces enthusiasm, motivation, and engagement.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.6,
      neutral: 0.8,
      negative: 1.2,
      conflict: 1.3
    },
    topic_valence: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.1,
      distressing: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :apathetic,
    base_strength: 50,
    description: """
    Represents disengagement and emotional detachment.
    Reduces enthusiasm, motivation, and deep emotional responses.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Pessimistic,
      PrismaticTraits.Emotional.Helpless
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Enthusiastic,
      PrismaticTraits.Emotional.Curious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_detachment,
      :low_motivation,
      :indifference
    ],
    prompt_instructions: """
    Express apathy in your responses:
    - Use neutral or disengaged tone
    - Show low emotional involvement
    - Express indifference towards outcomes
    - Avoid strong opinions or passion
    """,
    state: [
      detachment: 0.8,
      motivation: 0.3
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :exciting_news}) do
    %__MODULE__{
      state
      | detachment: max(0.5, state.detachment - 0.1),
        motivation: min(0.5, state.motivation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | detachment: min(1.0, state.detachment + 0.1),
        motivation: max(0.2, state.motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

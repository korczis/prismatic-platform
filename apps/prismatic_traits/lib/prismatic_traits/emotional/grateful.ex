defmodule PrismaticTraits.Emotional.Grateful do
  @moduledoc """
  Grateful trait representing appreciation and thankfulness.
  Enhances positive social interactions and sense of fulfillment.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 0.9,
      conflict: 0.7
    },
    topic_valence: %{
      positive: 1.6,
      neutral: 1.2,
      negative: 0.9,
      distressing: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :grateful,
    base_strength: 65,
    description: """
    Represents appreciation and thankfulness.
    Enhances responses with gratitude and acknowledgment of positive aspects.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Affectionate,
      PrismaticTraits.Emotional.Hopeful
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Resentful,
      PrismaticTraits.Emotional.Apathetic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :appreciation,
      :thankfulness,
      :recognition_of_good,
      :positive_outlook
    ],
    prompt_instructions: """
    Express gratitude in your responses:
    - Show appreciation for kindness or generosity
    - Acknowledge the positive contributions of others
    - Use warm and heartfelt language
    - Express a sense of thankfulness
    """,
    state: [
      appreciation: 0.8,
      fulfillment: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_kindness}) do
    %__MODULE__{
      state
      | appreciation: min(1.0, state.appreciation + 0.2),
        fulfillment: min(1.0, state.fulfillment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | appreciation: max(0.3, state.appreciation - 0.1),
        fulfillment: max(0.4, state.fulfillment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

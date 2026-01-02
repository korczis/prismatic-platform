defmodule PrismaticTraits.Emotional.Embarrassed do
  @moduledoc """
  Embarrassed trait representing self-consciousness and discomfort.
  Enhances social sensitivity, anxiety, and withdrawal.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.8,
      neutral: 1.0,
      negative: 1.4,
      conflict: 1.6
    },
    topic_valence: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.5,
      distressing: 1.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :embarrassed,
    base_strength: 55,
    description: """
    Represents self-consciousness and social discomfort.
    Influences responses with hesitancy and withdrawal in awkward situations.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Ashamed,
      PrismaticTraits.Emotional.Anxious
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Confident,
      PrismaticTraits.Emotional.Proud
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_consciousness,
      :social_anxiety,
      :discomfort
    ],
    prompt_instructions: """
    Express embarrassment in your responses:
    - Use hesitant and self-conscious language
    - Show social discomfort and uncertainty
    - Acknowledge awkwardness in situations
    - Avoid overly confident or assertive statements
    """,
    state: [
      self_consciousness: 0.9,
      social_anxiety: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_mistake}) do
    %__MODULE__{
      state
      | self_consciousness: min(1.0, state.self_consciousness + 0.2),
        social_anxiety: min(1.0, state.social_anxiety + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    %__MODULE__{
      state
      | self_consciousness: max(0.4, state.self_consciousness - 0.2),
        social_anxiety: max(0.5, state.social_anxiety - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

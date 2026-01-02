defmodule PrismaticTraits.Emotional.Envious do
  @moduledoc """
  Envious trait representing desire for others' possessions or success.
  Enhances social comparison, resentment, and dissatisfaction.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.4,
      conflict: 1.5
    },
    topic_valence: %{
      positive: 0.8,
      neutral: 1.0,
      negative: 1.5,
      distressing: 1.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :envious,
    base_strength: 60,
    description: """
    Represents envy and desire for what others possess.
    Influences responses with social comparison and resentment.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Resentful,
      PrismaticTraits.Emotional.Pessimistic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Grateful,
      PrismaticTraits.Emotional.Happy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_comparison,
      :resentment,
      :dissatisfaction
    ],
    prompt_instructions: """
    Express envy in your responses:
    - Highlight feelings of comparison and longing
    - Show dissatisfaction with one's current situation
    - Express frustration about perceived inequality
    - Avoid excessive admiration or contentment
    """,
    state: [
      resentment: 0.8,
      social_comparison: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :witnessed_success}) do
    %__MODULE__{
      state
      | resentment: min(1.0, state.resentment + 0.2),
        social_comparison: min(1.0, state.social_comparison + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :self_success}) do
    %__MODULE__{
      state
      | resentment: max(0.4, state.resentment - 0.2),
        social_comparison: max(0.5, state.social_comparison - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

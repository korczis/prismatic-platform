defmodule PrismaticTraits.Emotional.Hopeful do
  @moduledoc """
  Hopeful trait representing optimism and positive anticipation for the future.
  Enhances resilience, motivation, and forward-thinking perspectives.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.4,
      neutral: 1.2,
      negative: 0.8,
      conflict: 0.6
    },
    topic_valence: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 1.0,
      distressing: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :hopeful,
    base_strength: 70,
    description: """
    Represents optimism and a positive outlook on the future.
    Enhances resilience, motivation, and belief in positive outcomes.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Emotional.Grateful
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Hopeless,
      PrismaticTraits.Emotional.Pessimistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :optimism,
      :resilience,
      :positive_expectations
    ],
    prompt_instructions: """
    Express hopefulness in your responses:
    - Show optimism for future outcomes
    - Express belief in improvement and change
    - Use encouraging and forward-looking language
    - Avoid overly negative or cynical perspectives
    """,
    state: [
      optimism: 0.8,
      resilience: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_good_news}) do
    %__MODULE__{
      state
      | optimism: min(1.0, state.optimism + 0.2),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    %__MODULE__{
      state
      | optimism: max(0.3, state.optimism - 0.2),
        resilience: max(0.4, state.resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

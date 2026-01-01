defmodule PrismaticTraits.Emotional.Calm do
  @moduledoc """
  Calm trait representing emotional stability and tranquility.
  Enhances composure, relaxation, and measured responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 0.9,
      conflict: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :calm,
    base_strength: 75,
    description: """
    Represents serenity and emotional stability.
    Enhances peaceful interactions and resistance to stress.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Relieved,
      PrismaticTraits.Emotional.Optimistic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Overwhelmed,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers
end

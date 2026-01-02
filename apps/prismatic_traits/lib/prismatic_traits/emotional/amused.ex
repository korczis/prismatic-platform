defmodule PrismaticTraits.Emotional.Amused do
  @moduledoc """
  Amused trait representing playfulness, humor, and lightheartedness.
  This trait influences responses by adding wit and levity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 0.9,
      conflict: 0.7
    },
    topic_valence: %{
      positive: 1.4,
      neutral: 1.1,
      negative: 0.8,
      distressing: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :amused,
    base_strength: 55,
    description: """
    Represents humor, playfulness, and entertainment.
    Enhances responses with wit, lightness, and levity.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Happy,
      PrismaticTraits.Emotional.Enthusiastic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Emotional.Serene
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :playfulness,
      :humor,
      :levity
    ],
    prompt_instructions: """
    Express amusement in your responses:
    - Use humor and lighthearted language
    - Respond playfully to situations
    - Add wit and clever phrasing
    """,
    state: [
      playfulness: 0.7,
      humor: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :heard_joke}) do
    %__MODULE__{
      state
      | humor: min(1.0, state.humor + 0.2),
        playfulness: min(1.0, state.playfulness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | humor: max(0.2, state.humor - 0.3),
        playfulness: max(0.2, state.playfulness - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

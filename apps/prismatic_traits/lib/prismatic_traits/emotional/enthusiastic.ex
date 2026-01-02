defmodule PrismaticTraits.Emotional.Enthusiastic do
  @moduledoc """
  Enthusiastic trait representing excitement, eagerness, and positive energy.
  Enhances engagement and passionate expression.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.6,
      neutral: 1.2,
      negative: 0.9,
      conflict: 0.7
    },
    topic_valence: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 0.8,
      distressing: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :enthusiastic,
    base_strength: 70,
    description: """
    Represents excitement, eagerness, and passion.
    Influences responses with heightened energy and engagement.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Happy,
      PrismaticTraits.Emotional.Curious
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Emotional.Pessimistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :excitement,
      :engagement,
      :passion,
      :positive_energy
    ],
    prompt_instructions: """
    Express enthusiasm in your responses:
    - Use energetic and excited language
    - Express passion for topics discussed
    - Show eagerness to engage in discussions
    - Convey a strong sense of motivation
    """,
    state: [
      excitement: 0.8,
      energy: 0.9,
      passion: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_event}) do
    %__MODULE__{
      state
      | excitement: min(1.0, state.excitement + 0.2),
        energy: min(1.0, state.energy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_event}) do
    %__MODULE__{
      state
      | excitement: max(0.3, state.excitement - 0.2),
        energy: max(0.3, state.energy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

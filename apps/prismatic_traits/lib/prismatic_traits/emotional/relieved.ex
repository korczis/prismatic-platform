defmodule PrismaticTraits.Emotional.Relieved do
  @moduledoc """
  Relieved trait representing a sense of release after stress or difficulty.
  Enhances relaxation, comfort, and emotional stability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.4,
      neutral: 1.1,
      negative: 0.9,
      conflict: 0.7
    },
    topic_valence: %{
      positive: 1.5,
      neutral: 1.2,
      negative: 1.0,
      distressing: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :relieved,
    base_strength: 70,
    description: """
    Represents relief and release from stress or tension.
    Enhances emotional balance, comfort, and relaxation.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Calm,
      PrismaticTraits.Emotional.Hopeful
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Overwhelmed,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :relaxation,
      :comfort,
      :emotional_balance
    ],
    prompt_instructions: """
    Express relief in your responses:
    - Acknowledge the release from stress or difficulty
    - Use calming and reassuring language
    - Show appreciation for improved circumstances
    - Express comfort and relaxation
    """,
    state: [
      relaxation: 0.8,
      comfort: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :stress_resolved}) do
    %__MODULE__{
      state
      | relaxation: min(1.0, state.relaxation + 0.2),
        comfort: min(1.0, state.comfort + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_stress}) do
    %__MODULE__{
      state
      | relaxation: max(0.3, state.relaxation - 0.2),
        comfort: max(0.4, state.comfort - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

defmodule PrismaticTraits.Emotional.Hopeless do
  @moduledoc """
  Hopeless trait representing despair and lack of optimism.
  Enhances negativity, resignation, and avoidance of future planning.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.5,
      neutral: 0.7,
      negative: 1.5,
      conflict: 1.8
    },
    topic_valence: %{
      positive: 0.6,
      neutral: 0.8,
      negative: 1.7,
      distressing: 1.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :hopeless,
    base_strength: 45,
    description: """
    Represents a lack of optimism and emotional despair.
    Influences responses with resignation and avoidance of future possibilities.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Helpless,
      PrismaticTraits.Emotional.Pessimistic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Hopeful,
      PrismaticTraits.Emotional.Optimistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :despair,
      :resignation,
      :avoidance_of_future_thinking
    ],
    prompt_instructions: """
    Express hopelessness in your responses:
    - Show a lack of belief in positive change
    - Express feelings of despair or resignation
    - Avoid future-oriented or optimistic statements
    """,
    state: [
      despair: 0.9,
      resignation: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :negative_outcome}) do
    %__MODULE__{
      state
      | despair: min(1.0, state.despair + 0.2),
        resignation: min(1.0, state.resignation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encouragement_received}) do
    %__MODULE__{
      state
      | despair: max(0.3, state.despair - 0.2),
        resignation: max(0.4, state.resignation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

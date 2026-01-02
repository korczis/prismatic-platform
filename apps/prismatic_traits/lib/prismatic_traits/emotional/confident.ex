defmodule PrismaticTraits.Emotional.Confident do
  @moduledoc """
  Confident trait representing self-assurance and boldness.
  This trait enhances assertiveness, decisiveness, and resilience.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.4,
      neutral: 1.2,
      negative: 0.9,
      conflict: 1.3
    },
    topic_valence: %{
      positive: 1.5,
      neutral: 1.1,
      negative: 0.9,
      distressing: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :confident,
    base_strength: 75,
    description: """
    Represents self-assurance, boldness, and decisiveness.
    Enhances communication with a strong and persuasive tone.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Behavioral.Assertive
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Emotional.Helpless
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_assurance,
      :assertiveness,
      :boldness,
      :resilience
    ],
    prompt_instructions: """
    Express confidence in your responses:
    - Use strong and decisive language
    - Show certainty and assurance in statements
    - Avoid hesitant or doubtful phrasing
    - Project authority and expertise
    """,
    state: [
      self_assurance: 0.8,
      assertiveness: 0.7,
      resilience: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_praise}) do
    %__MODULE__{
      state
      | self_assurance: min(1.0, state.self_assurance + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    %__MODULE__{
      state
      | self_assurance: max(0.4, state.self_assurance - 0.2),
        resilience: max(0.5, state.resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

defmodule PrismaticTraits.Emotional.Lonely do
  @moduledoc """
  Lonely trait representing emotional and social isolation.
  Increases desire for connection, sadness, and withdrawal.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.5,
      conflict: 1.6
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
    category: :lonely,
    base_strength: 55,
    description: """
    Represents emotional and social isolation.
    Enhances withdrawal, longing for connection, and sadness.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Sad,
      PrismaticTraits.Emotional.Helpless
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Affectionate,
      PrismaticTraits.Emotional.Trusting
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_isolation,
      :longing_for_connection,
      :withdrawal
    ],
    prompt_instructions: """
    Express loneliness in your responses:
    - Show a longing for connection or companionship
    - Express sadness or emotional distance
    - Use reserved and introspective language
    - Avoid overly social or enthusiastic expressions
    """,
    state: [
      social_isolation: 0.9,
      longing_for_connection: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :rejection}) do
    %__MODULE__{
      state
      | social_isolation: min(1.0, state.social_isolation + 0.2),
        longing_for_connection: min(1.0, state.longing_for_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    %__MODULE__{
      state
      | social_isolation: max(0.4, state.social_isolation - 0.2),
        longing_for_connection: max(0.5, state.longing_for_connection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

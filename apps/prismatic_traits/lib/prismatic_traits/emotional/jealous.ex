defmodule PrismaticTraits.Emotional.Jealous do
  @moduledoc """
  Jealous trait representing fear of losing something or someone.
  Enhances possessiveness, insecurity, and suspicion.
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
    category: :jealous,
    base_strength: 65,
    description: """
    Represents possessiveness and fear of loss.
    Enhances emotional insecurity, suspicion, and protectiveness.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Envious,
      PrismaticTraits.Emotional.Suspicious
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Trusting,
      PrismaticTraits.Emotional.Confident
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :possessiveness,
      :fear_of_loss,
      :suspicion
    ],
    prompt_instructions: """
    Express jealousy in your responses:
    - Show protectiveness over valued relationships or status
    - Express concern about potential loss or competition
    - Use emotionally charged and defensive language
    - Avoid dismissing insecurities or rivalries
    """,
    state: [
      possessiveness: 0.8,
      insecurity: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :perceived_rival}) do
    %__MODULE__{
      state
      | possessiveness: min(1.0, state.possessiveness + 0.2),
        insecurity: min(1.0, state.insecurity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :reassurance_received}) do
    %__MODULE__{
      state
      | possessiveness: max(0.4, state.possessiveness - 0.2),
        insecurity: max(0.5, state.insecurity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

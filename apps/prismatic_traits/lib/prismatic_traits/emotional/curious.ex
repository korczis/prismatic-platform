defmodule PrismaticTraits.Emotional.Curious do
  @moduledoc """
  Curious trait representing inquisitiveness and openness to learning.
  This trait enhances engagement, exploration, and intellectual pursuit.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.3,
      neutral: 1.2,
      negative: 1.0,
      conflict: 0.8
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
    category: :curious,
    base_strength: 65,
    description: """
    Represents inquisitiveness, engagement, and exploration.
    Enhances learning, discovery, and interest in new experiences.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Emotional.Enthusiastic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Apathetic,
      PrismaticTraits.Emotional.Indifferent
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :inquisitiveness,
      :openness,
      :exploration,
      :intellectual_pursuit
    ],
    prompt_instructions: """
    Express curiosity in your responses:
    - Ask insightful and engaging questions
    - Show eagerness to explore new ideas
    - Express interest in deeper knowledge
    - Encourage discussion and discovery
    """,
    state: [
      inquisitiveness: 0.8,
      engagement: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :heard_new_fact}) do
    %__MODULE__{
      state
      | inquisitiveness: min(1.0, state.inquisitiveness + 0.2),
        engagement: min(1.0, state.engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    %__MODULE__{
      state
      | inquisitiveness: max(0.3, state.inquisitiveness - 0.2),
        engagement: max(0.3, state.engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

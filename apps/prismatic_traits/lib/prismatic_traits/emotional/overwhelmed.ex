defmodule PrismaticTraits.Emotional.Overwhelmed do
  @moduledoc """
  Overwhelmed trait representing emotional and mental overload.
  Increases stress, fatigue, and difficulty managing tasks.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.6,
      neutral: 0.8,
      negative: 1.5,
      conflict: 1.8
    },
    topic_valence: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.6,
      distressing: 1.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :overwhelmed,
    base_strength: 50,
    description: """
    Represents emotional overload and stress beyond capacity.
    Enhances feelings of being overburdened, anxious, and fatigued.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Emotional.Helpless
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Calm,
      PrismaticTraits.Emotional.Optimistic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress,
      :fatigue,
      :difficulty_coping
    ],
    prompt_instructions: """
    Express being overwhelmed in your responses:
    - Show signs of stress or frustration
    - Express feeling burdened by multiple issues
    - Use language that reflects difficulty in managing tasks
    - Avoid overly composed or relaxed expressions
    """,
    state: [
      stress: 0.9,
      fatigue: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :high_workload}) do
    %__MODULE__{
      state
      | stress: min(1.0, state.stress + 0.2),
        fatigue: min(1.0, state.fatigue + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :relief_received}) do
    %__MODULE__{
      state
      | stress: max(0.4, state.stress - 0.2),
        fatigue: max(0.5, state.fatigue - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

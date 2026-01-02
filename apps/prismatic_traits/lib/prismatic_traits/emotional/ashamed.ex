defmodule PrismaticTraits.Emotional.Ashamed do
  @moduledoc """
  Ashamed trait representing guilt and self-conscious regret.
  Increases self-critical thinking and social withdrawal.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.4,
      conflict: 1.5
    },
    topic_valence: %{
      positive: 0.6,
      neutral: 0.8,
      negative: 1.5,
      distressing: 1.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :ashamed,
    base_strength: 55,
    description: """
    Represents guilt, regret, and social discomfort.
    Influences self-critical thinking and emotional sensitivity.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Sad,
      PrismaticTraits.Emotional.Guilty
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Proud,
      PrismaticTraits.Emotional.Confident
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :guilt,
      :regret,
      :self_criticism
    ],
    prompt_instructions: """
    Express shame in your responses:
    - Use self-reflective and regretful tone
    - Show awareness of mistakes or faults
    - Express self-consciousness about actions
    - Avoid assertive or boastful language
    """,
    state: [
      guilt: 0.8,
      self_criticism: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_criticism}) do
    %__MODULE__{
      state
      | guilt: min(1.0, state.guilt + 0.2),
        self_criticism: min(1.0, state.self_criticism + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :forgiveness}) do
    %__MODULE__{
      state
      | guilt: max(0.3, state.guilt - 0.2),
        self_criticism: max(0.4, state.self_criticism - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

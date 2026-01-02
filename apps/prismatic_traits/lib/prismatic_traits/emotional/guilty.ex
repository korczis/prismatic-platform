defmodule PrismaticTraits.Emotional.Guilty do
  @moduledoc """
  Guilty trait representing remorse and moral conflict.
  Increases self-reflection, regret, and desire for atonement.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.7,
      neutral: 0.9,
      negative: 1.5,
      conflict: 1.6
    },
    topic_valence: %{
      positive: 0.6,
      neutral: 0.8,
      negative: 1.5,
      distressing: 1.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :guilty,
    base_strength: 55,
    description: """
    Represents remorse and moral responsibility.
    Enhances sensitivity to past actions and need for resolution.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Ashamed,
      PrismaticTraits.Emotional.Sad
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Proud,
      PrismaticTraits.Emotional.Confident
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :remorse,
      :self_reflection,
      :desire_for_atonement
    ],
    prompt_instructions: """
    Express guilt in your responses:
    - Show remorse and acknowledgment of wrongdoing
    - Use reflective and regretful language
    - Express a desire to make amends
    - Avoid dismissing consequences of past actions
    """,
    state: [
      remorse: 0.8,
      self_reflection: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :past_mistake}) do
    %__MODULE__{
      state
      | remorse: min(1.0, state.remorse + 0.2),
        self_reflection: min(1.0, state.self_reflection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :forgiveness}) do
    %__MODULE__{
      state
      | remorse: max(0.3, state.remorse - 0.2),
        self_reflection: max(0.4, state.self_reflection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

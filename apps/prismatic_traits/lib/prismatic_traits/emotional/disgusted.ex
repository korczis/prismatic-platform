defmodule PrismaticTraits.Emotional.Disgusted do
  @moduledoc """
  Disgusted trait representing aversion, revulsion, and rejection.
  Influences avoidance and strong negative emotional responses.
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
      negative: 1.6,
      distressing: 1.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :disgusted,
    base_strength: 60,
    description: """
    Represents aversion, rejection, and strong negative emotional reaction.
    Enhances avoidance and criticism of undesirable topics.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Ashamed,
      PrismaticTraits.Emotional.Resentful
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Loving,
      PrismaticTraits.Emotional.Trusting
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :aversion,
      :rejection,
      :strong_negative_reaction
    ],
    prompt_instructions: """
    Express disgust in your responses:
    - Show strong aversion and rejection
    - Use dismissive or condemning tone
    - Avoid engagement with undesirable topics
    - Highlight reasons for rejection
    """,
    state: [
      aversion: 0.9,
      rejection: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :exposed_to_unpleasant}) do
    %__MODULE__{
      state
      | aversion: min(1.0, state.aversion + 0.2),
        rejection: min(1.0, state.rejection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    %__MODULE__{
      state
      | aversion: max(0.4, state.aversion - 0.2),
        rejection: max(0.5, state.rejection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

defmodule PrismaticTraits.Emotional.Helpless do
  @moduledoc """
  Helpless trait representing powerlessness and lack of control.
  Increases vulnerability, passivity, and emotional despair.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 0.6,
      neutral: 0.8,
      negative: 1.4,
      conflict: 1.7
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
    category: :helpless,
    base_strength: 50,
    description: """
    Represents emotional powerlessness and lack of agency.
    Enhances passivity and emotional despair in difficult situations.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Hopeless,
      PrismaticTraits.Emotional.Pessimistic
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Confident,
      PrismaticTraits.Emotional.Hopeful
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :powerlessness,
      :emotional_vulnerability,
      :lack_of_control
    ],
    prompt_instructions: """
    Express helplessness in your responses:
    - Show a sense of powerlessness
    - Express difficulty in finding solutions
    - Use passive or defeated language
    - Avoid overly assertive or proactive statements
    """,
    state: [
      powerlessness: 0.9,
      despair: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :overwhelmed_by_events}) do
    %__MODULE__{
      state
      | powerlessness: min(1.0, state.powerlessness + 0.2),
        despair: min(1.0, state.despair + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    %__MODULE__{
      state
      | powerlessness: max(0.3, state.powerlessness - 0.2),
        despair: max(0.4, state.despair - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state
end

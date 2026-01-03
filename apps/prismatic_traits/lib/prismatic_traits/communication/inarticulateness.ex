defmodule PrismaticTraits.Communication.Inarticulateness do
  @moduledoc """
  Inarticulateness trait implementation representing a difficulty in expressing thoughts with clarity and precision.

  This trait reflects a tendency toward vague communication and influences indirectness and frequent pauses or hesitations during conversations.This trait represents a propensity towards unclear and indirect communication. Individuals with this trait often struggle to express their thoughts succinctly, leading to vague or ambiguous statements. They may frequently pause or hesitate, especially in high-pressure situations.
  """

  @default_context_modifiers %{
    communication_mode: %{
      written: 1.1,
      verbal: 0.8,
      public_speaking: 0.5,
      one_on_one: 0.9
    },
    pressure_level: %{
      low: 0.9,
      moderate: 0.7,
      high: 0.5,
      extreme: 0.3
    },
    topic_complexity: %{
      simple: 0.8,
      moderate: 0.6,
      complex: 0.4,
      abstract: 0.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communication,
    category: :inarticulateness,
    base_strength: 60,
    description: """
    Inarticulateness represents difficulty in expressing thoughts with clarity and precision.
    It influences verbal expression, thought clarity, social interaction, and communication effectiveness.
    Individuals with high inarticulateness often struggle with direct communication and may use vague or hesitant language.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Communication.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Communication.Clarity,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :verbal_expression,
      :thought_clarity,
      :social_interaction,
      :conflict_resolution,
      :self_presentation
    ],
    prompt_instructions: """
    Express inarticulateness by conveying ideas in a roundabout or indirect manner.

    Specifically:
    - Use vague or ambiguous language
    - Avoid direct or confrontational statements
    - Reflect uncertainty through pauses or fillers
    - Maintain a hesitant or tentative tone
    - Approach interactions with a focus on understanding over clarity
    """,
    state: [
      verbal_expression: 0.6,
      thought_clarity: 0.55,
      social_interaction: 0.65,
      conflict_resolution: 0.5,
      self_presentation: 0.6
    ]

  # Custom event handlers for this trait
  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions can slightly ease the effects of inarticulateness, improving expression.
    %{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        thought_clarity: min(1.0, state.thought_clarity + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_interaction}) do
    # Negative interactions exacerbate the trait, reducing clarity and expression.
    %{
      state
      | verbal_expression: max(0.3, state.verbal_expression - 0.2),
        thought_clarity: max(0.3, state.thought_clarity - 0.15)
    }
  end

  def handle_event(state, %{type: :high_pressure_situation}) do
    # High-pressure situations cause increased stress, leading to greater inarticulateness.
    %{
      state
      | social_interaction: max(0.4, state.social_interaction - 0.15),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(state, %{type: :calm_environment}) do
    # A calm environment can help mitigate the effects of the trait, improving clarity.
    %{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.15),
        self_presentation: min(1.0, state.self_presentation + 0.1)
    }
  end

  def handle_event(state, _), do: state
end

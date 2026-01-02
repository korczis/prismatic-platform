defmodule PrismaticTraits.Communication.Inarticulateness do
  @moduledoc """
  Inarticulateness trait implementation representing a difficulty in expressing thoughts with clarity and precision.

  This trait reflects a tendency toward vague communication and influences indirectness and frequent pauses or hesitations during conversations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction may slightly ease communication difficulties, allowing for more fluid expression.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, this trait's effects are exacerbated, making communication more challenging.
      negative: 0.7,
      # During conflict, inarticulateness becomes more pronounced as stress affects verbal clarity.
      conflict: 0.6
    },
    familiarity_level: %{
      # With familiar individuals, the baseline remains as comfort levels balance the trait's effects.
      close: 1.0,
      # Slightly more inarticulateness due to moderate familiarity.
      acquaintances: 0.9,
      # Increased difficulty in communication due to unfamiliarity.
      strangers: 0.8,
      # High stress and pressure can further hinder clear articulation.
      authority_figure: 0.7
    },
    emotional_state: %{
      # Baseline expression when calm and collected.
      calm: 1.0,
      # Anxiety significantly increases verbal hesitance and reduces articulation.
      anxious: 0.6,
      # Excitement can lead to scattered thoughts, reducing clarity.
      excited: 0.9,
      # Frustration compounds the difficulty in expressing thoughts clearly.
      frustrated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communication,
    category: :inarticulateness,
    # Reflects a moderate to high baseline intensity of communication challenges.
    base_strength: 70,
    description: """
    This trait represents a propensity towards unclear and indirect communication. Individuals with this trait often struggle to express their thoughts succinctly, leading to vague or ambiguous statements. They may frequently pause or hesitate, especially in high-pressure situations.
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

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly ease the effects of inarticulateness, improving expression.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        thought_clarity: min(1.0, state.thought_clarity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions exacerbate the trait, reducing clarity and expression.
    %__MODULE__{
      state
      | verbal_expression: max(0.3, state.verbal_expression - 0.2),
        thought_clarity: max(0.3, state.thought_clarity - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High-pressure situations cause increased stress, leading to greater inarticulateness.
    %__MODULE__{
      state
      | social_interaction: max(0.4, state.social_interaction - 0.15),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment can help mitigate the effects of the trait, improving clarity.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.15),
        self_presentation: min(1.0, state.self_presentation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    verbal_expression = Map.get(state, :verbal_expression, 0.6)
    thought_clarity = Map.get(state, :thought_clarity, 0.55)

    """
    Express inarticulateness by focusing on vague and indirect communication.

    Specifically:
    - Use language that reflects uncertainty and hesitation
    - Allow pauses and fillers to punctuate speech
    - Frame thoughts with a focus on the broad picture rather than specifics
    - Adapt tone to reflect a tentative and non-confrontational approach
    - Prioritize understanding and empathy in interactions
    """
  end
end

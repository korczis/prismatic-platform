defmodule PrismaticTraits.Communicative.Direct do
  @moduledoc """
  Direct trait implementation representing a straightforward and assertive communication style.

  This trait reflects a tendency toward clarity and transparency and influences how individuals convey their thoughts and intentions, often eschewing subtlety for directness.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances the trait, fostering clear and assertive communication.
      positive: 1.3,
      # Baseline condition where the trait is expressed in a balanced manner.
      neutral: 1.0,
      # Under negativity, the trait may still persist, but with slightly reduced intensity.
      negative: 0.9,
      # During conflict, the trait becomes more pronounced as it attempts to resolve issues swiftly.
      conflict: 0.75
    },
    environment: %{
      # A supportive environment amplifies the trait, encouraging more direct expression.
      supportive: 1.4,
      # In a hostile environment, the trait may be slightly inhibited, though generally resilient.
      hostile: 0.8,
      # Ambiguity can slightly dampen the trait, though it strives to cut through uncertainty.
      ambiguous: 0.9,
      # A formal setting encourages a clear-cut expression of thoughts.
      formal: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :direct,
    base_strength: 70,
    description: """
    The Direct trait embodies a communication style characterized by clarity, precision, and assertiveness. 
    Individuals with this trait often prefer to convey their thoughts and intentions without ambiguity, 
    leading to straightforward and transparent interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Social.Assertive,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Abstract,
      PrismaticTraits.Social.Diplomatic,
      PrismaticTraits.Emotional.Sensitive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :clarity_of_expression,
      :decisiveness,
      :problem_solving,
      :conflict_resolution,
      :assertiveness,
      :goal_orientation
    ],
    prompt_instructions: """
    Express the Direct trait by being clear and concise in communication.

    Specifically:
    - Use straightforward language and avoid unnecessary embellishments.
    - Maintain a confident and assertive tone.
    - Frame statements with clarity, focusing on facts and direct implications.
    - Express emotions with control, avoiding excessive sentimentality.
    - Approach interactions with a goal-oriented mindset, aiming for resolution.
    """,
    state: [
      clarity_of_expression: 0.85,
      decisiveness: 0.8,
      assertiveness: 0.9,
      conflict_resolution: 0.75,
      goal_orientation: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait, enhancing clarity and assertiveness.
    %__MODULE__{
      state
      | clarity_of_expression: min(1.0, state.clarity_of_expression + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Criticism can slightly diminish the trait's expression, though it remains largely resilient.
    %__MODULE__{
      state
      | clarity_of_expression: max(0.7, state.clarity_of_expression - 0.1),
        assertiveness: max(0.7, state.assertiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # During conflict, the trait attempts to resolve issues promptly, enhancing decisiveness.
    %__MODULE__{
      state
      | decisiveness: min(1.0, state.decisiveness + 0.15),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    clarity_of_expression = Map.get(state, :clarity_of_expression, 0.85)
    assertiveness = Map.get(state, :assertiveness, 0.9)

    """
    Express direct communication by being unambiguous and precise.

    For example:
    - Ensure clarity by articulating thoughts with precision, avoiding vagueness.
    - Demonstrate assertiveness, confidently stating opinions and positions.
    - Focus on factual information, utilizing straightforward and literal language.
    - Maintain control over emotional expression, opting for rationality over emotional appeals.
    - Approach interactions with an aim for achieving concrete outcomes and solutions.
    """
  end
end

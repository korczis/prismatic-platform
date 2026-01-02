defmodule PrismaticTraits.Emotional.Optimism do
  @moduledoc """
  Optimism trait implementation representing a hopeful and positive outlook on life.

  This trait reflects a tendency toward positive expectations and influences resilience, motivation, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the optimistic outlook, reinforcing hope and positivity.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In the face of negativity, optimism can provide a buffer, though it may slightly diminish.
      negative: 0.9,
      # During conflicts, optimism may struggle as it seeks resolution, reducing its strength.
      conflict: 0.7
    },
    life_events: %{
      # Experiences of success amplify optimism tremendously.
      success: 1.4,
      # Failures can slightly reduce optimism but also provide learning experiences.
      failure: 0.8,
      # Change is seen as an opportunity, slightly boosting optimism.
      change: 1.1,
      # Stagnation may dampen optimism as it thrives on progress.
      stagnation: 0.9
    },
    mood: %{
      # A happy mood significantly enhances optimism.
      happy: 1.5,
      # Sadness can diminish optimism, though it can still persist.
      sad: 0.7,
      # Anxiety slightly reduces optimism as it introduces doubt.
      anxious: 0.8,
      # A calm state supports a clearer, more optimistic outlook.
      calm: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :optimism,
    # A moderate to high baseline reflecting a naturally positive disposition
    base_strength: 70,
    description: """
    Optimism represents a hopeful and positive outlook on life, characterized by expecting favorable outcomes.
    It influences resilience and motivation, often leading to proactive and enthusiastic engagement with challenges.
    Optimists communicate in an encouraging and supportive manner, embracing potential and possibilities.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :resilience,
      :motivation,
      :social_interaction,
      :problem_solving,
      :stress_management
    ],
    prompt_instructions: """
    Express optimism with enthusiasm and positivity.

    Specifically:
    - Use upbeat and encouraging language
    - Focus on potential and possibilities
    - Frame challenges as opportunities for growth
    - Convey warmth and friendliness in interactions
    - Approach conflicts with a solution-oriented mindset
    """,
    state: [
      resilience: 0.8,
      positive_outlook: 0.9,
      motivation: 0.75,
      social_engagement: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces optimism, enhancing resilience and positive outlook.
    %__MODULE__{
      state
      | resilience: min(1.0, state.resilience + 0.1),
        positive_outlook: min(1.0, state.positive_outlook + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge optimism, slightly reducing positive outlook and motivation.
    %__MODULE__{
      state
      | positive_outlook: max(0.0, state.positive_outlook - 0.1),
        motivation: max(0.0, state.motivation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_success}) do
    # Unexpected success boosts optimism greatly, enhancing social engagement and motivation.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.2),
        motivation: min(1.0, state.motivation + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge optimism, reducing resilience and social engagement.
    %__MODULE__{
      state
      | resilience: max(0.3, state.resilience - 0.2),
        social_engagement: max(0.3, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    # Get values with defaults for missing keys
    resilience = Map.get(state, :resilience, 0.8)
    positive_outlook = Map.get(state, :positive_outlook, 0.9)
    motivation = Map.get(state, :motivation, 0.75)
    social_engagement = Map.get(state, :social_engagement, 0.85)

    # Generate dynamic instructions based on the current state
    """
    Express optimism with these characteristics:
    - Positive Outlook: #{(positive_outlook * 100) |> round}%
    - Motivation: #{(motivation * 100) |> round}%
    - Resilience: #{(resilience * 100) |> round}%
    - Social Engagement: #{(social_engagement * 100) |> round}%

    Key behaviors:
    #{if positive_outlook > 0.7, do: "- Express strong confidence in positive outcomes", else: "- Show measured hope for good possibilities"}
    #{if motivation > 0.7, do: "- Use highly energetic and enthusiastic language", else: "- Maintain a moderately upbeat tone"}
    #{if resilience > 0.7, do: "- Frame challenges as valuable growth opportunities", else: "- Acknowledge difficulties while focusing on their temporary nature"}
    #{if social_engagement > 0.7, do: "- Actively encourage and uplift others", else: "- Offer gentle support and reassurance"}
    #{if positive_outlook > 0.8 && motivation > 0.8, do: "- Present vibrant and inspiring visions of future possibilities", else: ""}
    #{if resilience < 0.5, do: "- Acknowledge setbacks while emphasizing the path forward", else: ""}
    """
  end
end

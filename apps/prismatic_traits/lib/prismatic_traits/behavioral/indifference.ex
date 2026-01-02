defmodule PrismaticTraits.Behavioral.Indifference do
  @moduledoc """
  Indifference trait implementation representing a state of emotional detachment and impartiality.

  This trait reflects a tendency toward emotional neutrality and influences how one interacts with emotionally charged situations, often leading to a calm and unaffected demeanor.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions slightly enhance the trait's detachment, maintaining a balanced outlook.
      positive: 1.1,
      # Baseline, where the trait's characteristics are unaltered.
      neutral: 1.0,
      # Negative interactions cause a mild reduction in indifference, potentially triggering slight emotional engagement.
      negative: 0.9,
      # During conflict, the trait tends to diminish, allowing for a more involved response.
      conflict: 0.8
    },
    social_environment: %{
      # In familiar settings, the trait remains stable and unchanged.
      familiar: 1.0,
      # In unfamiliar environments, the trait strengthens, providing a buffer against new stimuli.
      unfamiliar: 1.2,
      # Supportive environments subtly bolster the trait, maintaining emotional detachment.
      supportive: 1.1,
      # In hostile settings, the trait weakens, leading to potential emotional involvement.
      hostile: 0.7
    },
    task_complexity: %{
      # Simple tasks do not affect the trait, maintaining its baseline state.
      simple: 1.0,
      # Complex tasks enhance the trait, promoting a focus on logic over emotion.
      complex: 1.3,
      # Monotonous tasks slightly reinforce the trait, as they align with an indifferent mindset.
      monotonous: 1.1,
      # Unpredictable tasks reduce the trait, as they require more emotional engagement.
      unpredictable: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :indifference,
    # Reflects a moderate baseline intensity for emotional detachment
    base_strength: 70,
    description: """
    The Indifference trait represents a tendency toward emotional neutrality and detachment.
    Individuals with this trait often exhibit calmness in high-stress situations and maintain a balanced outlook.
    It influences behaviors such as decision-making, where emotions are minimized, and interactions, where neutrality is preferred.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Behavioral.Stoicism
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Passion,
      PrismaticTraits.Cognitive.Curiosity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :decision_making,
      :interpersonal_interactions,
      :stress_management,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express indifference with a focus on calm detachment and neutrality.

    Specifically:
    - Use a neutral tone, avoiding emotional language
    - Choose words that reflect impartiality and balance
    - Frame discussions from a logical, detached perspective
    - Minimize emotional expression, focusing on facts
    - Approach interactions with composure and neutrality
    """,
    state: [
      emotional_regulation: 0.8,
      decision_making: 0.75,
      interpersonal_interactions: 0.7,
      stress_management: 0.85,
      conflict_resolution: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances emotional regulation and stress management, reinforcing the trait's detachment.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations decrease conflict resolution and decision-making, as indifference may hinder proactive responses.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks boost decision-making and interpersonal interactions due to reduced emotional demands.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.05),
        interpersonal_interactions: min(1.0, state.interpersonal_interactions + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)
    _interpersonal_interactions = Map.get(state, :interpersonal_interactions, 0.7)
    stress_management = Map.get(state, :stress_management, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.65)

    """
    Express indifference by emphasizing logical detachment and emotional neutrality.

    Specifically:
    - Maintain a calm and balanced tone throughout discussions
    - Rely on logical reasoning, especially in decision-making scenarios
    - Focus on maintaining emotional regulation, even under stress
    - Approach problem-solving with a neutral and composed mindset
    - Prioritize facts and objective assessments over emotional responses
    """
  end
end

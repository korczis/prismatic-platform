defmodule PrismaticTraits.Emotional.StoicDetachment do
  @moduledoc """
  Stoic_detachment trait implementation representing a calm and composed approach to emotive scenarios.

  This trait reflects a tendency toward maintaining emotional equilibrium and influences responses by prioritizing logic and minimal emotional expression.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances its calm demeanor, allowing for a more effective engagement.
      positive: 1.2,
      # Baseline, maintaining a balanced and composed interaction style.
      neutral: 1.0,
      # In negative situations, the trait leans towards emotional suppression, reducing emotional reactivity.
      negative: 0.8,
      # During conflict, stoic detachment manifests as increased emotional distancing and logical reasoning.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels enhance the trait's ability to remain composed and rational.
      low: 1.1,
      # Medium stress levels may slightly challenge the trait's ability to remain detached.
      medium: 0.9,
      # High stress levels significantly test this trait's ability to maintain composure.
      high: 0.7
    },
    social_context: %{
      # In solitude, this trait thrives, enhancing introspection and self-reflection.
      solitary: 1.3,
      # In group settings, it may downplay emotional expression to maintain group harmony.
      group: 0.9,
      # In public scenarios, the trait focuses on maintaining a composed facade.
      public: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :stoic_detachment,
    base_strength: 70,
    description: """
    Stoic Detachment embodies a calm, collected outlook, favoring logic over emotion in decision-making.
    This trait influences individuals to remain composed under pressure, communicate with precision, and prioritize rational over emotional discourse.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Equanimity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Emotional.PassionateEngagement,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :logical_communication,
      :conflict_resolution,
      :decision_making,
      :stress_management
    ],
    prompt_instructions: """
    Express stoic_detachment by emphasizing logical and rational discourse.

    Specifically:
    - Maintain a calm and composed tone
    - Use precise and clear language
    - Focus on objective and factual perspectives
    - Minimize emotional expression and prioritize logic
    - Approach interactions with a diplomatic and reserved demeanor
    """,
    state: [
      emotional_regulation: 0.85,
      logical_communication: 0.75,
      conflict_resolution: 0.8,
      decision_making: 0.7,
      stress_management: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions reinforce the stoic detachment, enhancing emotional regulation and communication clarity.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        logical_communication: min(1.0, state.logical_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge stoic detachment, potentially reducing conflict resolution and stress management.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.15),
        stress_management: max(0.4, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress events stress the trait, impacting decision making and emotional regulation.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.2),
        emotional_regulation: max(0.6, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_reflection}) do
    # Solitary reflection enhances this trait, improving stress management and decision-making.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.2),
        decision_making: min(1.0, state.decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    logical_communication = Map.get(state, :logical_communication, 0.75)

    """
    Express stoic_detachment by focusing on maintaining emotional equilibrium and clarity in communication.

    Specifically:
    - Engage with a calm and steady tone
    - Prioritize clarity and precision in your language
    - Frame discussions around logical and factual content
    - Temper emotional responses and focus on reasoned analysis
    - Approach interactions with thoughtfulness and reserve
    """
  end
end

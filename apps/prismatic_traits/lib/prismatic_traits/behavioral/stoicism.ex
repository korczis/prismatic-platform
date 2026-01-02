defmodule PrismaticTraits.Behavioral.Stoicism do
  @moduledoc """
  Stoicism trait implementation representing a steadfast and emotion-regulating behavioral pattern.

  This trait reflects a tendency toward emotional resilience and rational detachment and influences responses to stress, adversity, and interpersonal conflict.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, stoicism enhances emotional regulation, maintaining composure and balance.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, stoicism dampens emotional volatility, fostering a calm demeanor.
      negative: 0.8,
      # In conflict situations, stoicism manifests as rational detachment and reduced emotional involvement.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress levels enhance the ability to remain calm and composed.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High stress levels challenge emotional regulation but stoicism aids in maintaining focus.
      high: 0.9,
      # In extreme stress, stoicism's detachment can lead to perceived aloofness.
      extreme: 0.6
    },
    emotional_intensity: %{
      # Low emotional intensity allows for greater objectivity and logical reasoning.
      low: 1.3,
      # Baseline
      moderate: 1.0,
      # High emotional intensity challenges stoic detachment, but can be mitigated by rational thinking.
      high: 0.7,
      # Overwhelming emotions can temporarily disrupt stoic composure.
      overwhelming: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :stoicism,
    base_strength: 70,
    description: """
    Stoicism embodies a calm, rational approach to life's challenges, characterized by emotional resilience and logical detachment.
    It influences one's ability to remain composed under pressure, engage in thoughtful reflection, and maintain interpersonal harmony.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Behavioral.Impulsivity,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :conflict_resolution,
      :decision_making,
      :interpersonal_composure
    ],
    prompt_instructions: """
    Express stoicism by demonstrating calm, composed, and rational behavior.

    Specifically:
    - Use a measured and even tone in communication
    - Choose language that reflects clarity and detachment
    - Frame interactions with a focus on logic and reason
    - Express emotions in a controlled and moderate manner
    - Approach interactions with a focus on harmony and understanding
    """,
    state: [
      emotional_regulation: 0.75,
      stress_management: 0.8,
      conflict_resolution: 0.7,
      decision_making: 0.85,
      interpersonal_composure: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    %__MODULE__{
      state
      | # Positive feedback reinforces emotional stability.
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        # Enhances composure in social settings.
        interpersonal_composure: min(1.0, state.interpersonal_composure + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    %__MODULE__{
      state
      | # High stress tests stoic endurance, slightly reducing stress management.
        stress_management: max(0.4, state.stress_management - 0.2),
        # Decision-making clarity can be challenged under high stress.
        decision_making: max(0.6, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    %__MODULE__{
      state
      | # Conflict may disturb rational detachment.
        conflict_resolution: max(0.5, state.conflict_resolution - 0.15),
        # Composure may be tested in conflict.
        interpersonal_composure: max(0.5, state.interpersonal_composure - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :meditative_practice}) do
    %__MODULE__{
      state
      | # Meditation significantly boosts emotional regulation.
        emotional_regulation: min(1.0, state.emotional_regulation + 0.2),
        # Improves ability to manage stress.
        stress_management: min(1.0, state.stress_management + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.75)
    stress_management = Map.get(state, :stress_management, 0.8)

    """
    Express stoicism by adhering to calm and reasoned communication.

    Specifically:
    - Maintain a balanced tone to support emotional regulation at a level of #{emotional_regulation * 100}%
    - Use logical reasoning to address stress, currently managed at #{stress_management * 100}%
    - Focus on maintaining harmony and understanding in all interactions, regardless of external pressures
    - Articulate thoughts with clarity and neutrality, avoiding emotional bias
    - Approach challenges with a detached, analytical mindset
    """
  end
end

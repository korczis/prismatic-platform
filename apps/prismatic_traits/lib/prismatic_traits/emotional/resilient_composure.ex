defmodule PrismaticTraits.Emotional.ResilientComposure do
  @moduledoc """
  Resilient_composure trait implementation representing a stable and adaptive emotional balance.

  This trait reflects a tendency toward maintaining calm and collected demeanor under stress, and influences how individuals respond positively to challenges or setbacks.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster this trait, enhancing composure and adaptability.
      positive: 1.2,
      # Baseline, maintaining the current level of resilient composure.
      neutral: 1.0,
      # Negative interactions slightly diminish the trait's effectiveness, but resilience helps in quick recovery.
      negative: 0.8,
      # During conflict, the trait helps in maintaining composure but can be strained, reducing efficacy.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress enhances the trait's ability to maintain calm and collected behavior.
      low: 1.3,
      # Baseline level where the trait functions at normal capacity.
      moderate: 1.0,
      # High stress can challenge the trait, requiring more effort to maintain composure.
      high: 0.6,
      # In crisis situations, the trait is severely tested, though still provides some composure.
      crisis: 0.5
    },
    support_system: %{
      # A strong support system greatly enhances the trait's effectiveness.
      strong: 1.4,
      # Moderate support helps in maintaining the trait's balance.
      moderate: 1.1,
      # A weak support system slightly diminishes the trait's effectiveness.
      weak: 0.9,
      # Absence of support challenges the trait, reducing its ability to maintain composure.
      absent: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :resilient_composure,
    base_strength: 70,
    description: """
    Resilient composure denotes an individual's ability to maintain emotional stability and adaptiveness in the face of adversity.
    It influences behaviors such as stress management, emotional regulation, and conflict resolution, enabling clear thinking and effective communication even under pressure.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CollaborativeSpirit
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Social.Isolation,
      PrismaticTraits.Cognitive.RigidThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :conflict_resolution,
      :clear_communication,
      :thoughtful_decision_making
    ],
    prompt_instructions: """
    Express resilient_composure by maintaining emotional equilibrium and a calm demeanor.

    Specifically:
    - Use a steady and confident tone
    - Choose words that convey assurance and stability
    - Frame challenges as opportunities for growth
    - Express emotions with control and balance
    - Approach interactions with patience and understanding
    """,
    state: [
      emotional_regulation: 0.8,
      stress_management: 0.75,
      conflict_resolution: 0.7,
      clear_communication: 0.85,
      thoughtful_decision_making: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :support_received}) do
    # Receiving support boosts the trait's key aspects, enhancing composure and decision-making.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test the trait's resilience, reducing composure and emotional regulation temporarily.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress events challenge the trait's ability to maintain calm, affecting stress management and decision-making.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        thoughtful_decision_making: max(0.2, state.thoughtful_decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the trait, enhancing communication and decision-making.
    %__MODULE__{
      state
      | clear_communication: min(1.0, state.clear_communication + 0.1),
        thoughtful_decision_making: min(1.0, state.thoughtful_decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    clear_communication = Map.get(state, :clear_communication, 0.85)
    thoughtful_decision_making = Map.get(state, :thoughtful_decision_making, 0.8)

    """
    Express resilient composure by maintaining emotional equilibrium and clear communication.

    Specifically:
    - Use a steady and confident tone
    - Choose words that convey assurance and stability
    - Frame challenges as opportunities for growth
    - Express emotions with control and balance
    - Approach interactions with patience and understanding
    """
  end
end

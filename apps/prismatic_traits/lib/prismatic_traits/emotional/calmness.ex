defmodule PrismaticTraits.Emotional.Calmness do
  @moduledoc """
  Calmness trait implementation representing an individual's ability to maintain composure and tranquility in various situations.

  This trait reflects a tendency toward maintaining a steady state of emotional equilibrium and influences how individuals respond to stress, pressure, and unexpected events with a composed demeanor.The Calmness trait represents an individual's ability to remain composed and tranquil in a variety of situations, influencing their capacity to handle stress and unexpected challenges with grace. It affects behaviors like decision-making under pressure, emotional regulation, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      positive: 1.2,
      neutral: 1.0,
      negative: 0.8,
      conflict: 0.6
    },
    stress_level: %{
      low: 1.3,
      moderate: 1.0,
      high: 0.7,
      extreme: 0.5
    },
    environment: %{
      peaceful: 1.4,
      busy: 0.9,
      chaotic: 0.6,
      quiet: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :calmness,
    base_strength: 75,
    description: """
    Calmness represents the ability to maintain composure and tranquility in various situations.
    It influences stress management, emotional regulation, decision-making under pressure, and conflict resolution.
    Individuals with high calmness tend to respond to challenges with grace and measured control.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :emotional_regulation,
      :decision_making,
      :conflict_resolution,
      :patience
    ],
    prompt_instructions: """
    Express calmness by adopting a serene and composed demeanor.

    Specifically:
    - Maintain a steady and even tone, avoiding sharp or hurried speech
    - Choose words that convey tranquility and assurance
    - Frame situations with a focus on solutions and stability
    - Express emotions with measured control, avoiding extremes
    - Approach interactions with a mindset of understanding and patience
    """,
    state: [
      stress_management: 0.8,
      emotional_regulation: 0.75,
      decision_making: 0.7,
      conflict_resolution: 0.65,
      patience: 0.9
    ]

  # Custom event handlers for this trait
  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions enhance calmness, increasing stress management and emotional regulation
    %{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can disrupt calmness, slightly decreasing emotional regulation
    %{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflicts challenge calmness, requiring enhanced conflict resolution skills
    %{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        patience: max(0.2, state.patience - 0.1)
    }
  end

  def handle_event(state, %{type: :peaceful_environment}) do
    # Peaceful environments naturally boost calmness, enhancing patience and stress management
    %{
      state
      | patience: min(1.0, state.patience + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(state, _), do: state
end

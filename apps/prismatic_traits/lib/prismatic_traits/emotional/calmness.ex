defmodule PrismaticTraits.Emotional.Calmness do
  @moduledoc """
  Calmness trait implementation representing an individual's ability to maintain composure and tranquility in various situations.

  This trait reflects a tendency toward maintaining a steady state of emotional equilibrium and influences how individuals respond to stress, pressure, and unexpected events with a composed demeanor.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance calmness, reinforcing a serene state of mind.
      positive: 1.2,
      # Neutral interactions maintain the baseline of calmness without significant change.
      neutral: 1.0,
      # Negative interactions slightly disrupt calmness, requiring effort to maintain composure.
      negative: 0.8,
      # Conflicts challenge calmness, necessitating significant internal regulation to stay composed.
      conflict: 0.7
    },
    environment: %{
      # Chaotic environments heavily test calmness, demanding strong internal control.
      chaotic: 0.6,
      # Peaceful surroundings boost calmness, allowing natural expression of tranquility.
      peaceful: 1.3,
      # Unpredictable settings require heightened awareness to maintain calmness.
      unpredictable: 0.7,
      # Structured environments support calmness by providing predictability and order.
      structured: 1.1
    },
    time_pressure: %{
      # High time pressure challenges calmness, possibly leading to stress.
      high: 0.75,
      # Moderate time pressure requires balanced regulation to sustain calmness.
      moderate: 0.9,
      # Low time pressure enables ease in maintaining a calm state.
      low: 1.1,
      # Absence of time pressure greatly facilitates a calm demeanor.
      none: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :calmness,
    base_strength: 70,
    description: """
    The Calmness trait represents an individual's ability to remain composed and tranquil in a variety of situations, influencing their capacity to handle stress and unexpected challenges with grace. It affects behaviors like decision-making under pressure, emotional regulation, and conflict resolution.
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

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance calmness, increasing stress management and emotional regulation
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can disrupt calmness, slightly decreasing emotional regulation
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts challenge calmness, requiring enhanced conflict resolution skills
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        patience: max(0.2, state.patience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :peaceful_environment}) do
    # Peaceful environments naturally boost calmness, enhancing patience and stress management
    %__MODULE__{
      state
      | patience: min(1.0, state.patience + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.8)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.75)
    patience = Map.get(state, :patience, 0.9)

    """
    Express calmness by focusing on maintaining a composed and tranquil demeanor.

    Specifically:
    - Ensure your communication reflects a steady and composed tone
    - Use language that reassures and instills confidence
    - Frame discussions to highlight stability and solutions
    - Maintain emotional expressions within a balanced range
    - Interact with a focus on understanding and patience
    """
  end
end

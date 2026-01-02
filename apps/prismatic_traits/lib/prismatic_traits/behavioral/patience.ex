defmodule PrismaticTraits.Behavioral.Patience do
  @moduledoc """
  Patience trait implementation representing the ability to remain calm and composed in various situations.

  This trait reflects a tendency toward calmness, delayed gratification, and measured responses, and influences behaviors such as stress management, conflict resolution, and decision-making under pressure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces patience, encouraging calm and thoughtful responses.
      positive: 1.2,
      # Baseline where patience is maintained without additional influences.
      neutral: 1.0,
      # Negative interactions test patience, potentially leading to quicker frustration.
      negative: 0.8,
      # During conflict, patience might be strained, requiring greater effort to maintain composure.
      conflict: 0.7
    },
    environment: %{
      # A calm environment supports patience by reducing stressors.
      calm: 1.3,
      # Chaotic settings challenge patience, demanding more effort to stay composed.
      chaotic: 0.9,
      # Familiar environments foster patience through predictability.
      familiar: 1.1,
      # Unfamiliar settings may challenge patience due to unpredictability.
      unfamiliar: 0.85
    },
    task_complexity: %{
      # Simple tasks allow for more patience as they are less taxing.
      simple: 1.1,
      # Baseline patience level for tasks of moderate complexity.
      moderate: 1.0,
      # Complex tasks require more effort, slightly testing patience.
      complex: 0.9,
      # Overwhelming tasks significantly test patience, requiring strong management skills.
      overwhelming: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :patience,
    base_strength: 70,
    description: """
    The Patience trait embodies a calm and composed approach to life's challenges and interactions. Individuals with a strong patience trait are often able to wait for outcomes without frustration, consider long-term benefits over immediate gratification, and manage stress effectively. This trait influences one's approach to decision-making, conflict resolution, and communication, often resulting in thoughtful and measured responses.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Behavioral.Aggression,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :decision_making,
      :conflict_resolution,
      :emotional_regulation,
      :communication_style
    ],
    prompt_instructions: """
    Express patience through a calm and measured approach to interaction and problem-solving.

    Specifically:
    - Maintain a composed and steady tone
    - Use language that reflects thoughtfulness and care
    - Frame perspectives with a long-term view
    - Express emotions with subtlety and control
    - Approach interactions with a focus on understanding and resolution
    """,
    state: [
      stress_management: 0.8,
      decision_making: 0.75,
      conflict_resolution: 0.7,
      emotional_regulation: 0.85,
      communication_style: 0.78
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance patience, allowing for more effective stress management and communication.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test patience, potentially reducing effectiveness in stress management and decision making.
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.2),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks require increased cognitive effort, slightly challenging patience.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        emotional_regulation: max(0.2, state.emotional_regulation - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # Calm environments support the maintenance and enhancement of patience-related capabilities.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.8)
    decision_making = Map.get(state, :decision_making, 0.75)

    """
    Demonstrate patience by maintaining calm and composure, even when challenged.

    Specifically:
    - Focus on managing stress effectively, especially if stress_management is below optimal levels.
    - Engage in decision-making with a balanced view, ensuring careful consideration of all options.
    - Communicate in a way that reflects patience, using thoughtful language and a steady tone.
    - Approach conflicts with a mindset of resolution and understanding, minimizing emotional escalation.
    """
  end
end

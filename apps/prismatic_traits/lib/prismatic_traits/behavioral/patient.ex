defmodule PrismaticTraits.Behavioral.Patient do
  @moduledoc """
  Patient trait implementation representing a consistent ability to remain calm and composed under pressure.

  This trait reflects a tendency toward high tolerance for stress and influences behaviors such as waiting without agitation and remaining steady in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages patience, reinforcing calmness and understanding.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can test patience, causing slight agitation.
      negative: 0.7,
      # During conflict, patience may be strained, but still strives to maintain composure.
      conflict: 0.6
    },
    workload_pressure: %{
      # Low pressure enhances the ability to remain patient and composed.
      low: 1.2,
      # Baseline
      moderate: 1.0,
      # High pressure can challenge patience, reducing composure.
      high: 0.8,
      # Extreme pressure severely tests patience, risking loss of composure.
      extreme: 0.6
    },
    emotional_climate: %{
      # A supportive environment fosters patience and understanding.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # A hostile environment challenges patience, leading to potential frustration.
      hostile: 0.7,
      # Volatile climates significantly strain patience, risking emotional outbursts.
      volatile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :patient,
    # Reflects a strong baseline intensity for patience.
    base_strength: 70,
    description: """
    The Patient trait embodies the ability to maintain composure and calmness in various situations. 
    It influences behaviors such as waiting without irritation, remaining steady under pressure, 
    and handling stressful situations with grace and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathetic,
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsive,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Behavioral.Aggressive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_tolerance,
      :emotional_regulation,
      :conflict_resolution,
      :active_listening,
      :thoughtful_response
    ],
    prompt_instructions: """
    Express patience by demonstrating calm and composed behavior in various scenarios.

    Specifically:
    - Use a soothing and steady tone
    - Choose words that convey understanding and composure
    - Frame situations from a balanced and thoughtful perspective
    - Express emotions with controlled and measured responses
    - Approach interactions with a focus on listening and understanding
    """,
    state: [
      stress_tolerance: 0.9,
      emotional_regulation: 0.8,
      conflict_resolution: 0.85,
      active_listening: 0.9,
      thoughtful_response: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces patience, enhancing composure and emotional regulation.
    %__MODULE__{
      state
      | stress_tolerance: min(1.0, state.stress_tolerance + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios challenge patience, reducing stress tolerance and thoughtful response.
    %__MODULE__{
      state
      | stress_tolerance: max(0.2, state.stress_tolerance - 0.15),
        thoughtful_response: max(0.2, state.thoughtful_response - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations strain patience, impacting conflict resolution and active listening.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        active_listening: max(0.2, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_tolerance = Map.get(state, :stress_tolerance, 0.8)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)
    _active_listening = Map.get(state, :active_listening, 0.8)
    _thoughtful_response = Map.get(state, :thoughtful_response, 0.75)

    """
    Express patience by maintaining a consistent and calm demeanor, especially in stressful situations.

    Specifically:
    - Adopt a soothing tone to foster understanding and calm
    - Choose words that reflect composure and thoughtful consideration
    - View challenges from a balanced perspective, promoting tranquility
    - Manage emotions with restraint, ensuring measured and controlled expressions
    - Engage in interactions with a focus on understanding and empathy
    """
  end
end

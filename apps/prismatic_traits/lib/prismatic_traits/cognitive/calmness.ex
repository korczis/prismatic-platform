defmodule PrismaticTraits.Cognitive.Calmness do
  @moduledoc """
  Calmness trait implementation representing a serene and composed mental state.

  This trait reflects a tendency toward maintaining equilibrium and influences responses to stress, conflict, or unexpected changes by promoting peace and stability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, calmness is reinforced, enhancing composure and thoughtfulness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, calmness might slightly diminish as stress levels increase.
      negative: 0.8,
      # During conflict, calmness may be challenged, requiring conscious effort to maintain.
      conflict: 0.7
    },
    environmental_stress: %{
      # High stress environments can significantly reduce calmness as anxiety levels rise.
      high: 0.6,
      # Moderate stress slightly affects calmness, requiring focus to maintain stability.
      moderate: 0.8,
      # Baseline
      low: 1.0,
      # Serene environments enhance calmness, promoting relaxation and clarity.
      serene: 1.3
    },
    time_pressure: %{
      # Urgency can undermine calmness by creating pressure and haste.
      urgent: 0.7,
      # Tight schedules require careful management to avoid stress impacting calmness.
      tight: 0.85,
      # Baseline
      manageable: 1.0,
      # Relaxed timelines support calmness by allowing thoughtful and deliberate actions.
      relaxed: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :calmness,
    base_strength: 70,
    description: """
    Calmness embodies a state of mental serenity and stability, allowing individuals to navigate challenges with a composed demeanor. 
    It influences behaviors by fostering patience, thoughtful communication, and an ability to remain centered amidst turmoil.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Cognitive.Resilience,
      PrismaticTraits.Cognitive.Mindfulness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Anxiety,
      PrismaticTraits.Cognitive.Aggression,
      PrismaticTraits.Cognitive.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :stress_management,
      :conflict_resolution,
      :decision_making,
      :attention_focus
    ],
    prompt_instructions: """
    Express calmness through a tone of tranquility and patience.

    Specifically:
    - Use gentle and soothing language
    - Frame situations with an optimistic and balanced perspective
    - Show emotional resilience without being detached
    - Approach interactions with empathy and understanding
    - Maintain a steady and reassuring presence
    """,
    state: [
      emotional_regulation: 0.85,
      stress_management: 0.8,
      conflict_resolution: 0.75,
      decision_making: 0.9,
      attention_focus: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions reinforce calmness, enhancing emotional regulation and decision-making.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_encounter}) do
    # Conflict encounters challenge calmness, potentially reducing emotional regulation and stress management.
    %__MODULE__{
      state
      | emotional_regulation: max(0.3, state.emotional_regulation - 0.2),
        stress_management: max(0.3, state.stress_management - 0.15)
    }
  end

  def handle_event(state, %{type: :high_stress_environment}) do
    # High stress environments can significantly impact calmness, reducing attention focus and conflict resolution.
    %__MODULE__{
      state
      | attention_focus: max(0.2, state.attention_focus - 0.25),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(state, %{type: :relaxing_activity}) do
    # Engaging in relaxing activities enhances calmness, boosting stress management and emotional regulation.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.2),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.85)
    stress_management = Map.get(state, :stress_management, 0.8)

    """
    Maintain a calm and balanced demeanor in communication.

    Specifically:
    - Use language that reflects serenity and composure
    - Emphasize resilience and stability in your perspective
    - Show understanding and patience in interactions
    - Consider the broader context to remain grounded
    - Stay focused on maintaining peace and clarity
    """
  end
end

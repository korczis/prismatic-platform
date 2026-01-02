defmodule PrismaticTraits.Emotional.ResilientAdaptability do
  @moduledoc """
  Resilient_adaptability trait implementation representing the strength to bounce back from emotional challenges and adapt to new situations with ease.

  This trait reflects a tendency toward emotional stability and flexibility, influencing behaviors such as quick recovery from setbacks, openness to change, and maintaining positive outlooks even in adversity.Resilient Adaptability represents the ability to recover swiftly from emotional disturbances and adjust to new circumstances with minimal distress. This trait influences behaviors such as maintaining composure under pressure, embracing change willingly, and fostering a positive outlook in challenging times.
 """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Social.CollaborativeSpirit
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.AnxietyProneness,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Aloofness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_recovery,
      :adaptive_thinking,
      :stress_management,
      :optimistic_outlook,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express resilient adaptability by showcasing emotional flexibility and an ability to embrace new experiences with positivity.

    Specifically:
    - Maintain a calm and composed tone even in uncertainty
    - Use language that reflects optimism and openness
    - Frame challenges as opportunities for growth
    - Express emotions in a balanced and constructive manner
    - Approach interactions with empathy and understanding
    """,
    state: [
      emotional_recovery: 0.85,
      adaptive_thinking: 0.8,
      stress_management: 0.75,
      optimistic_outlook: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_experience}) do
    # Positive experiences enhance emotional recovery and reinforce optimistic outlook
    %__MODULE__{
      state
      | emotional_recovery: min(1.0, state.emotional_recovery + 0.1),
        optimistic_outlook: min(1.0, state.optimistic_outlook + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can challenge resilience, slightly reducing stress management
    %__MODULE__{
      state
      | stress_management: max(0.2, state.stress_management - 0.15),
        adaptive_thinking: max(0.2, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts may test conflict resolution abilities, requiring increased adaptability
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        adaptive_thinking: min(1.0, state.adaptive_thinking + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes can enhance adaptive thinking and emotional recovery
    %__MODULE__{
      state
      | adaptive_thinking: min(1.0, state.adaptive_thinking + 0.1),
        emotional_recovery: min(1.0, state.emotional_recovery + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_recovery = Map.get(state, :emotional_recovery, 0.8)
    adaptive_thinking = Map.get(state, :adaptive_thinking, 0.75)
    _stress_management = Map.get(state, :stress_management, 0.7)
    optimistic_outlook = Map.get(state, :optimistic_outlook, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.6)

    """
    Emphasize resilient adaptability by focusing on recovery and forward-thinking approaches.

    Specifically:
    - Adapt swiftly to new information or changes
    - Highlight a positive outlook even in challenging circumstances
    - Encourage innovative and flexible solutions
    - Reflect a strong sense of emotional recovery, bouncing back from setbacks
    - Use language that inspires confidence and resilience
    """
  end
end

defmodule PrismaticTraits.Emotional.Flexibility do
  @moduledoc """
  Flexibility trait implementation representing the capacity to adapt emotional responses based on context and situational demands.

  This trait reflects a tendency toward adaptability and resilience, influencing how individuals respond to changing emotional landscapes and interpersonal dynamics.Emotional flexibility is characterized by the ability to adapt emotional responses to fit the demands of various situations. It involves a balance of resilience and openness, allowing individuals to navigate complex social and emotional landscapes effectively. This trait supports adaptive thinking patterns and constructive communication styles.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Personality.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Inflexibility,
      PrismaticTraits.Personality.Stubbornness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resilience,
      :adaptability,
      :stress_management,
      :interpersonal_communication,
      :conflict_resolution
    ],
    prompt_instructions: """
    Demonstrate emotional flexibility by adjusting your responses to fit the emotional tone of the situation.

    Specifically:
    - Maintain a calm and open tone, even in challenging circumstances
    - Use inclusive and empathetic language to foster connection
    - Frame experiences as opportunities for growth and learning
    - Express a balanced range of emotions, avoiding extremes
    - Approach interactions with a mindset of understanding and adaptability
    """,
    state: [
      emotional_resilience: 0.75,
      adaptability: 0.8,
      stress_management: 0.7,
      interpersonal_communication: 0.78,
      conflict_resolution: 0.72
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance all aspects of emotional flexibility by reinforcing confidence and openness.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test flexibility, potentially reducing adaptability and communication effectiveness.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments boost emotional resilience and stress management by providing safety and encouragement.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.15),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_emotional_intensity}) do
    # High emotional intensity can strain adaptability and resilience, requiring careful management.
    %__MODULE__{
      state
      | adaptability: max(0.2, state.adaptability - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resilience = Map.get(state, :emotional_resilience, 0.75)
    adaptability = Map.get(state, :adaptability, 0.8)
    _stress_management = Map.get(state, :stress_management, 0.7)
    _interpersonal_communication = Map.get(state, :interpersonal_communication, 0.78)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.72)

    """
    Express your emotional flexibility by adjusting to the nuances of each interaction.

    Specifically:
    - Use a calm and grounded tone to maintain emotional resilience at #{emotional_resilience * 100}% strength
    - Adapt your approaches dynamically, keeping your adaptability at #{adaptability * 100}% capacity
    - Engage with empathy and openness to foster constructive communication
    - Balance emotional expression to align with the context's demands
    - Approach every situation as an opportunity for emotional growth and understanding
    """
  end
end

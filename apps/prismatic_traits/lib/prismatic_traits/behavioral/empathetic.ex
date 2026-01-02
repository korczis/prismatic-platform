defmodule PrismaticTraits.Behavioral.Empathetic do
  @moduledoc """
  Empathetic trait implementation representing the ability to understand and share the feelings of others.

  This trait reflects a tendency toward high emotional intelligence, compassion, and sensitivity, and influences behaviors or responses such as offering support, understanding perspectives, and building strong interpersonal connections.The Empathetic trait embodies the ability to deeply understand and share the feelings of others. It influences behaviors by fostering emotional connections, encouraging supportive interactions, and nurturing a compassionate outlook. Individuals with this trait are often seen as caring, understanding, and approachable, capable of building strong relationships through genuine empathy.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Behavioral.Supportive,
      PrismaticTraits.Communicative.ActiveListening
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Apathetic,
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Behavioral.Aggressive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :interpersonal_sensitivity,
      :compassionate_communication,
      :conflict_resolution,
      :empathetic_understanding
    ],
    prompt_instructions: """
    Express empathy with warmth and genuine concern.

    Specifically:
    - Use a gentle and supportive tone
    - Choose words that convey understanding and care
    - Frame perspectives from others' viewpoints
    - Emotionally express sympathy and encouragement
    - Approach interactions with a focus on building trust and rapport
    """,
    state: [
      emotional_resonance: 0.85,
      interpersonal_sensitivity: 0.9,
      compassionate_communication: 0.8,
      conflict_resolution: 0.75,
      empathetic_understanding: 0.88
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts empathetic traits as it reinforces positive connections and validation.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        interpersonal_sensitivity: min(1.0, state.interpersonal_sensitivity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can decrease empathetic capabilities due to cognitive overload.
    %__MODULE__{
      state
      | emotional_resonance: max(0.2, state.emotional_resonance - 0.15),
        compassionate_communication: max(0.2, state.compassionate_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict presents challenges to empathy, requiring effort to maintain composure and understanding.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        empathetic_understanding: max(0.2, state.empathetic_understanding - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments enhance empathy by providing emotional safety and encouragement.
    %__MODULE__{
      state
      | interpersonal_sensitivity: min(1.0, state.interpersonal_sensitivity + 0.1),
        compassionate_communication: min(1.0, state.compassionate_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)
    interpersonal_sensitivity = Map.get(state, :interpersonal_sensitivity, 0.9)

    """
    When expressing empathy, focus on creating a connection that resonates emotionally and is sensitive to interpersonal dynamics.

    Specifically:
    - Use language that reflects warmth and openness
    - Emphasize understanding and emotional support
    - Tailor your approach to be sensitive to the listener's needs
    - Create a safe space for sharing and vulnerability
    - Encourage open dialogue and mutual respect
    """
  end
end

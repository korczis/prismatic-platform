defmodule PrismaticTraits.Behavioral.Empathetic do
  @moduledoc """
  Empathetic trait implementation representing the ability to understand and share the feelings of others.

  This trait reflects a tendency toward high emotional intelligence, compassion, and sensitivity, and influences behaviors or responses such as offering support, understanding perspectives, and building strong interpersonal connections.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance empathetic connections, leading to deeper emotional bonds.
      positive: 1.2,
      # Neutral interactions maintain baseline empathy levels without significant enhancement or detriment.
      neutral: 1.0,
      # Negative interactions may challenge empathetic responses, requiring more effort to maintain understanding.
      negative: 0.8,
      # During conflict, empathetic trait may struggle, requiring conscious efforts to uphold empathy.
      conflict: 0.7
    },
    emotional_state: %{
      # A calm emotional state enhances empathetic understanding and responsiveness.
      calm: 1.3,
      # Stress can reduce the ability to empathize effectively.
      stressed: 0.9,
      # Joy enhances the empathetic trait, making it easier to connect emotionally.
      joyful: 1.4,
      # Being upset can hinder empathetic responses, making it harder to relate to others.
      upset: 0.8
    },
    social_context: %{
      # Familiar social contexts enhance empathetic connections due to established trust.
      familiar: 1.2,
      # Unfamiliar contexts may reduce empathy as one navigates new dynamics.
      unfamiliar: 0.9,
      # Supportive environments bolster empathetic exchanges.
      supportive: 1.3,
      # Competitive settings can challenge empathy, focusing more on self-interest.
      competitive: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :empathetic,
    base_strength: 75,
    description: """
    The Empathetic trait embodies the ability to deeply understand and share the feelings of others. It influences behaviors by fostering emotional connections, encouraging supportive interactions, and nurturing a compassionate outlook. Individuals with this trait are often seen as caring, understanding, and approachable, capable of building strong relationships through genuine empathy.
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

defmodule PrismaticTraits.Social.Empathy do
  @moduledoc """
  Empathy trait implementation representing the capacity to understand and share the feelings of others.

  This trait reflects a tendency toward deep emotional connection and influences compassionate responses and supportive interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances empathetic responses, encouraging open-hearted engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can slightly dampen empathetic resonance, leading to guarded responses.
      negative: 0.8,
      # In conflict, empathy may lead to seeking resolution and understanding, though it is challenged.
      conflict: 0.7
    },
    relationship_proximity: %{
      # Empathy is heightened with close relations, fostering deeper emotional bonds.
      close_relation: 1.3,
      # Baseline
      acquaintance: 1.0,
      # Empathy towards strangers is present but less intense, driven by social norms and compassion.
      stranger: 0.9,
      # Empathy is challenged with adversaries, where emotional distance might be maintained.
      adversary: 0.6
    },
    emotional_context: %{
      # Joyful contexts amplify empathy, enhancing shared happiness and celebration.
      joyful: 1.4,
      # Empathy is naturally attuned to sorrow, facilitating support and understanding.
      sorrowful: 1.1,
      # In indifferent contexts, empathy maintains a baseline presence but lacks deep engagement.
      indifferent: 0.9,
      # Hostile environments suppress empathetic expression, focusing on self-preservation.
      hostile: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :empathy,
    base_strength: 70,
    description: """
    Empathy represents the ability to perceive and resonate with the emotional states of others, promoting understanding and connection.
    It influences behaviors such as providing emotional support, active listening, and fostering harmonious relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Social.CommunicationSkills,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Personality.Kindness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Apathy,
      PrismaticTraits.Cognitive.LogicalThinking,
      PrismaticTraits.Personality.Coldness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :active_listening,
      :conflict_resolution,
      :supportive_communication,
      :interpersonal_understanding
    ],
    prompt_instructions: """
    Express empathy with warmth and understanding.

    Specifically:
    - Use compassionate and inclusive language
    - Adopt a perspective that prioritizes emotional connection
    - Express emotions openly and respond to others' feelings
    - Approach interactions with a supportive and nurturing attitude
    """,
    state: [
      emotional_resonance: 0.8,
      active_listening: 0.9,
      conflict_resolution: 0.7,
      supportive_communication: 0.85,
      interpersonal_understanding: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathy, boosting emotional resonance and supportive communication.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        supportive_communication: min(1.0, state.supportive_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge empathy, slightly reducing emotional resonance and conflict resolution abilities.
    %__MODULE__{
      state
      | emotional_resonance: max(0.5, state.emotional_resonance - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # During conflict, empathy focuses on resolution, though it may be strained, affecting interpersonal understanding.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.05),
        interpersonal_understanding: max(0.6, state.interpersonal_understanding - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :joyful_gathering}) do
    # Joyful gatherings enhance empathy, boosting emotional resonance and active listening.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.15),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    active_listening = Map.get(state, :active_listening, 0.9)
    conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express empathy by connecting deeply with others' emotions.

    Specifically:
    - Focus on understanding and resonating with others' feelings, especially when emotional_resonance is high
    - Engage in active listening to ensure others feel heard and valued
    - Approach conflicts with a mindset aimed at resolution and understanding
    - Use language that is warm, supportive, and emotionally expressive
    """
  end
end

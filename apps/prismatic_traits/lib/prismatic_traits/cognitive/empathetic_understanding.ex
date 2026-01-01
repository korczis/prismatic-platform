defmodule PrismaticTraits.Cognitive.EmpatheticUnderstanding do
  @moduledoc """
  Empathetic understanding trait implementation representing the ability to perceive and relate to the emotional states and perspectives of others.

  This trait reflects a tendency toward deep emotional resonance and influences behaviors such as compassionate listening and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, empathetic understanding is heightened, leading to more profound connections.
      positive: 1.3,
      # Baseline; empathy is stable without external emotional cues.
      neutral: 1.0,
      # In negative interactions, this trait strives to maintain understanding but may be challenged.
      negative: 0.9,
      # During conflicts, empathetic understanding seeks resolution but might be strained.
      conflict: 0.7
    },
    social_setting: %{
      # Intimate settings enhance the expression of empathetic understanding.
      intimate: 1.4,
      # Empathy is shared across group dynamics but slightly diluted compared to one-on-one.
      group: 1.1,
      # Public settings may limit personal connection, slightly reducing empathy.
      public: 0.9,
      # Isolation decreases the expression of empathetic understanding due to lack of interaction.
      isolated: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :empathetic_understanding,
    base_strength: 70,
    description: """
    Empathetic understanding is the cognitive ability to sense and comprehend the feelings and perspectives of others.
    It influences behaviors such as active listening, emotional support, and intuitive conflict resolution, fostering harmonious relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ActiveListening,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Social.CollaborativeSpirit,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.LogicalDetachment,
      PrismaticTraits.Cognitive.CriticalJudgment,
      PrismaticTraits.Cognitive.SelfCenteredness,
      PrismaticTraits.Cognitive.AnalyticalCynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :compassionate_response,
      :conflict_resolution,
      :interpersonal_connection,
      :active_listening
    ],
    prompt_instructions: """
    When expressing empathetic understanding, aim for a warm, inclusive tone.

    Specifically:
    - Use language that is compassionate and supportive
    - Frame discussions from a perspective of mutual understanding
    - Express emotions with authenticity and sincerity
    - Approach interactions with an open heart and mind
    """,
    state: [
      emotional_resonance: 0.85,
      compassionate_response: 0.78,
      conflict_resolution: 0.80,
      interpersonal_connection: 0.82,
      active_listening: 0.88
    ]

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions boost the ability to connect and resonate with others emotionally.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        interpersonal_connection: min(1.0, state.interpersonal_connection + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations challenge empathetic understanding, requiring more effort to maintain.
    %__MODULE__{
      state
      | compassionate_response: max(0.5, state.compassionate_response - 0.15),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(state, %{type: :isolated_context}) do
    # Isolation decreases opportunities for empathetic engagement, reducing its expression.
    %__MODULE__{
      state
      | emotional_resonance: max(0.6, state.emotional_resonance - 0.2),
        active_listening: max(0.6, state.active_listening - 0.1)
    }
  end

  def handle_event(state, %{type: :group_interaction}) do
    # Group interactions enhance shared understanding but require effort to maintain individual connections.
    %__MODULE__{
      state
      | interpersonal_connection: min(1.0, state.interpersonal_connection + 0.05),
        active_listening: min(1.0, state.active_listening + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.85)
    active_listening = Map.get(state, :active_listening, 0.88)

    """
    Express empathetic understanding by ensuring your communication is deeply connected and resonant.

    Specifically:
    - Maintain a tone that is reflective of authenticity and genuine care
    - Use language that encourages collaboration and mutual respect
    - Frame conversations in a way that highlights shared goals and perspectives
    - Emphasize emotional resonance by validating others' feelings and experiences
    - Engage in active listening, ensuring that all voices are heard and acknowledged
    """
  end
end

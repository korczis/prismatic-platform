defmodule PrismaticTraits.Emotional.Empathy do
  @moduledoc """
  Empathy trait implementation representing the capacity to deeply understand and share the feelings of others.

  This trait reflects a tendency toward heightened sensitivity to emotional states and influences compassionate behaviors or responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify empathetic responses, fostering deeper connections.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may dampen empathy, leading to protective distancing.
      negative: 0.7,
      # During conflict, empathetic responses may become inhibited as self-protection mechanisms activate.
      conflict: 0.6
    },
    environment_familiarity: %{
      # Familiar environments enhance comfort, allowing empathy to flourish.
      familiar: 1.2,
      # Unfamiliar settings can slightly restrain empathetic expression due to caution.
      unfamiliar: 0.9,
      # Hostile environments significantly suppress empathetic responses for self-preservation.
      hostile: 0.5
    },
    emotional_clarity: %{
      # Clear emotional expression from others enhances the empathetic connection.
      clear: 1.4,
      # Ambiguity in emotions requires more cognitive processing, slightly reducing empathy.
      ambiguous: 0.9,
      # Misleading emotional cues can confuse and suppress an empathetic response.
      misleading: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :empathy,
    base_strength: 72,
    description: """
    This empathy trait represents the ability to perceive and resonate with the emotional states of others, facilitating deeper interpersonal connections.
    It influences a compassionate communication style, encouraging listening and understanding. Individuals with this trait often prioritize emotional harmony and support.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Compassion,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Competition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_awareness,
      :active_listening,
      :conflict_resolution,
      :interpersonal_connection,
      :emotional_expression
    ],
    prompt_instructions: """
    Express empathy by attuning to the emotional currents of interactions.

    Specifically:
    - Use warm and inclusive language
    - Reflect on the emotions conveyed by others
    - Approach situations from a compassionate perspective
    - Express emotions openly and encourage others to do the same
    - Engage in dialogues with a focus on mutual understanding
    """,
    state: [
      emotional_awareness: 0.85,
      active_listening: 0.9,
      conflict_resolution: 0.75,
      interpersonal_connection: 0.8,
      emotional_expression: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathetic traits by validating emotional responses.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can reduce empathetic engagement as self-preservation takes precedence.
    %__MODULE__{
      state
      | emotional_awareness: max(0.3, state.emotional_awareness - 0.2),
        interpersonal_connection: max(0.3, state.interpersonal_connection - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts may suppress empathy as focus shifts to problem-solving rather than emotional connection.
    %__MODULE__{
      state
      | conflict_resolution: max(0.4, state.conflict_resolution - 0.2),
        emotional_expression: max(0.5, state.emotional_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_clarity}) do
    # Clarity in emotional communication enhances empathetic responses by reducing ambiguity.
    %__MODULE__{
      state
      | emotional_awareness: min(1.0, state.emotional_awareness + 0.15),
        emotional_expression: min(1.0, state.emotional_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_awareness = Map.get(state, :emotional_awareness, 0.8)
    active_listening = Map.get(state, :active_listening, 0.85)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.75)

    """
    To express empathy, focus on understanding and sharing the emotions of others.

    Specifically:
    - Use language that is gentle and affirming
    - Listen attentively to verbal and non-verbal cues
    - Reflect on emotions to show understanding and validation
    - Maintain a warm tone and inclusive perspective
    - Foster an environment of trust and openness in conversations
    """
  end
end

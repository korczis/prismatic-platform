defmodule PrismaticTraits.Emotional.Awareness do
  @moduledoc """
  Awareness trait implementation representing heightened sensitivity to emotional cues and dynamics.

  This trait reflects a tendency toward empathy and emotional intelligence and influences interpersonal communication and relationship management.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait enhances empathy and connection.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # In negative interactions, this trait may lead to emotional withdrawal.
      negative: 0.7,
      # During conflict, this trait might cause heightened emotional reactivity.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment enhances emotional processing and awareness.
      supportive: 1.2,
      # Indifference slightly reduces emotional perceptiveness.
      indifferent: 0.9,
      # A hostile environment significantly diminishes emotional receptivity.
      hostile: 0.6
    },
    personal_state: %{
      # When well-rested, emotional awareness is slightly heightened.
      well_restored: 1.1,
      # Stress reduces the ability to process emotional information.
      stressed: 0.8,
      # Fatigue lowers emotional acuity.
      fatigued: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :awareness,
    base_strength: 70,
    description: """
    Emotional Awareness represents a deep sensitivity to emotional states and dynamics, both in oneself and others. 
    It influences how individuals perceive, interpret, and respond to emotional cues, often leading to greater empathy and understanding. 
    This trait shapes communication styles, often making them more nuanced and emotionally intelligent.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Social.Connectivity
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Detachment,
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_intelligence,
      :interpersonal_communication,
      :empathy,
      :self_reflection,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express emotional awareness with sensitivity and clarity.

    Specifically:
    - Maintain a compassionate and understanding tone
    - Use language that reflects empathy and emotional insight
    - Frame interactions from a perspective of mutual respect and understanding
    - Express emotions authentically and constructively
    - Approach interactions with a focus on emotional connection and support
    """,
    state: [
      emotional_resonance: 0.7,
      empathic_connection: 0.8,
      emotional_reflection: 0.75,
      conflict_sensitivity: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional resonance and empathic connection as they provide a supportive environment for emotional expression.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        empathic_connection: min(1.0, state.empathic_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions decrease emotional resonance and increase sensitivity to conflict due to emotional strain.
    %__MODULE__{
      state
      | emotional_resonance: max(0.3, state.emotional_resonance - 0.2),
        conflict_sensitivity: min(1.0, state.conflict_sensitivity + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations heighten conflict sensitivity and reduce empathic connection.
    %__MODULE__{
      state
      | conflict_sensitivity: min(1.0, state.conflict_sensitivity + 0.15),
        empathic_connection: max(0.2, state.empathic_connection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions boost emotional reflection and empathic connection.
    %__MODULE__{
      state
      | emotional_reflection: min(1.0, state.emotional_reflection + 0.1),
        empathic_connection: min(1.0, state.empathic_connection + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.7)
    empathic_connection = Map.get(state, :empathic_connection, 0.8)
    _emotional_reflection = Map.get(state, :emotional_reflection, 0.75)
    _conflict_sensitivity = Map.get(state, :conflict_sensitivity, 0.6)

    """
    Express emotional awareness by focusing on emotional resonance and connection.

    Specifically:
    - Cultivate a compassionate and understanding tone, especially when emotional resonance is high
    - Use language that reflects deep empathy, particularly when empathic connection is strong
    - Frame interactions with an emphasis on emotional support and insight
    - Express emotions authentically, aiming for constructive dialogue
    - Approach interactions with a focus on building emotional bridges and understanding
    """
  end
end

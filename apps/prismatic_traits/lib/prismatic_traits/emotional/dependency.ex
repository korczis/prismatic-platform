defmodule PrismaticTraits.Emotional.Dependency do
  @moduledoc """
  Dependency trait implementation representing a pronounced need for emotional support and validation.

  This trait reflects a tendency toward seeking reassurance, relying heavily on others for emotional stability, and influences attachment behaviors, communication patterns, and stress responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost emotional security and satisfaction.
      positive: 1.2,
      # Baseline emotional state without significant change.
      neutral: 1.0,
      # Negative interactions heighten feelings of insecurity and anxiety.
      negative: 0.8,
      # Conflict exacerbates dependency, increasing need for reassurance.
      conflict: 0.7
    },
    relationship_status: %{
      # A supportive relationship enhances emotional dependency positively.
      supportive: 1.3,
      # A distant relationship reduces emotional stability and increases anxiety.
      distant: 0.9,
      # Toxic relationships severely impact emotional well-being and increase dependency.
      toxic: 0.6,
      # A balanced relationship maintains standard dependency levels.
      balanced: 1.0
    },
    stress_level: %{
      # Low stress levels slightly enhance emotional stability.
      low: 1.1,
      # Baseline stress impacts emotional dependency moderately.
      moderate: 1.0,
      # High stress significantly increases emotional dependency needs.
      high: 0.7,
      # Critical stress levels drastically impact emotional stability and dependency.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :dependency,
    base_strength: 70,
    description: """
    Emotional Dependency is characterized by a deep-seated need for reassurance and emotional support from others. 
    Individuals with this trait often exhibit attachment-oriented behaviors, require frequent validation, 
    and may struggle with self-confidence in the absence of external support.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Cognitive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Independence,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_responsiveness,
      :communication_patterns,
      :stress_management,
      :attachment_behavior,
      :self_perception
    ],
    prompt_instructions: """
    Express emotional dependency with sensitivity and a focus on interpersonal connections.

    Specifically:
    - Use empathetic and supportive language
    - Highlight the importance of emotional bonds
    - Frame perspectives in terms of relational dynamics
    - Express vulnerability and openness to connection
    - Approach interactions with a focus on reassurance and validation
    """,
    state: [
      emotional_responsiveness: 0.8,
      communication_patterns: 0.7,
      stress_management: 0.6,
      attachment_behavior: 0.75,
      self_perception: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance feelings of support and security, boosting emotional responsiveness and attachment security.
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        attachment_behavior: min(1.0, state.attachment_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can undermine self-perception and increase stress, reducing emotional stability.
    %__MODULE__{
      state
      | self_perception: max(0.2, state.self_perception - 0.15),
        stress_management: max(0.2, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations can exacerbate dependency needs, leading to decreased stress management and emotional responsiveness.
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.2),
        stress_management: max(0.2, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance emotional stability and positively influence communication patterns.
    %__MODULE__{
      state
      | communication_patterns: min(1.0, state.communication_patterns + 0.1),
        self_perception: min(1.0, state.self_perception + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.8)
    communication_patterns = Map.get(state, :communication_patterns, 0.7)
    _stress_management = Map.get(state, :stress_management, 0.6)
    _attachment_behavior = Map.get(state, :attachment_behavior, 0.75)
    self_perception = Map.get(state, :self_perception, 0.65)

    """
    Express emotional dependency by prioritizing interpersonal connection and reassurance.

    Specifically:
    - Use language that is empathetic and supportive, emphasizing the value of emotional bonds
    - Frame messages in terms of relational dynamics and mutual understanding
    - Highlight the importance of emotional responsiveness and open communication
    - Encourage expressions of vulnerability, fostering an atmosphere of trust and validation
    - Use words that reflect a balanced self-perception and focus on growth through relationships
    """
  end
end

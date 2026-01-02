defmodule PrismaticTraits.Emotional.Reactivity do
  @moduledoc """
  Reactivity trait implementation representing the rapid response to emotional stimuli.

  This trait reflects a tendency toward heightened sensitivity and influences quick emotional responses and heightened awareness of emotional dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions increase emotional engagement and responsiveness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to withdrawal or defensive responses.
      negative: 0.8,
      # During conflict, there may be an intensified emotional reaction or stress response.
      conflict: 0.7
    },
    environment: %{
      # Calm environments promote stability and balanced reactivity.
      calm: 1.1,
      # Chaotic settings can heighten stress and emotional reactivity.
      chaotic: 0.9,
      # Supportive settings enhance positive reactivity and resilience.
      supportive: 1.3,
      # Hostile environments can lead to a defensive or protective stance.
      hostile: 0.6
    },
    social_dynamics: %{
      # Harmonious dynamics foster positive emotional expression.
      harmonious: 1.2,
      # Baseline
      neutral: 1.0,
      # Tense social settings may trigger cautious or guarded responses.
      tense: 0.8,
      # Competitive dynamics may result in increased emotional vigilance or stress.
      competitive: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :reactivity,
    base_strength: 70,
    description: """
    Reactivity represents an individual's tendency to respond swiftly and intensely to emotional stimuli.
    It influences behaviors such as quick decision-making under emotional pressure, sensitivity to social cues, and a heightened awareness of others' emotions.
    Individuals with high reactivity may exhibit vivid emotional expressions and dynamic communication styles that can adapt rapidly to changing circumstances.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Behavioral.Spontaneity
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Stoicism,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Social.Reservation,
      PrismaticTraits.Behavioral.Caution
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_intensity,
      :sensitivity_to_cues,
      :adaptive_communication,
      :impulse_control,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express reactivity with vivid emotional clarity and dynamic responsiveness.

    Specifically:
    - Use expressive and emotive language that captures the intensity of feelings
    - Choose words that reflect rapid shifts in mood or tone
    - Frame situations from an emotionally-rich perspective
    - Convey emotions openly and authentically
    - Engage with others through active listening and responsive interaction
    """,
    state: [
      emotional_intensity: 0.75,
      sensitivity_to_cues: 0.8,
      adaptive_communication: 0.7,
      impulse_control: 0.6,
      emotional_resilience: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional intensity and sensitivity to social cues, encouraging adaptive communication.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        sensitivity_to_cues: min(1.0, state.sensitivity_to_cues + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can reduce emotional resilience and impulse control due to stress.
    %__MODULE__{
      state
      | impulse_control: max(0.2, state.impulse_control - 0.1),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations may increase emotional intensity while decreasing impulse control.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        impulse_control: max(0.2, state.impulse_control - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment supports impulse control and emotional resilience.
    %__MODULE__{
      state
      | impulse_control: min(1.0, state.impulse_control + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_intensity = Map.get(state, :emotional_intensity, 0.75)
    sensitivity_to_cues = Map.get(state, :sensitivity_to_cues, 0.8)
    _adaptive_communication = Map.get(state, :adaptive_communication, 0.7)
    impulse_control = Map.get(state, :impulse_control, 0.6)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.65)

    """
    Express reactivity with a strong emotional presence and nuanced understanding of emotions.

    Specifically:
    - Use language that vividly conveys emotional intensity
    - Demonstrate active engagement with others through responsive communication
    - Frame narratives to highlight emotional dynamics and relationships
    - Keep emotional responses authentic yet balanced, respecting impulse control
    - Foster connections by showing sensitivity to emotional cues
    """
  end
end

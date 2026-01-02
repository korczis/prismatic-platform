defmodule PrismaticTraits.Emotional.Empathic do
  @moduledoc """
  Empathic trait implementation representing a heightened ability to deeply understand and share the feelings of others.

  This trait reflects a tendency toward intense emotional connection and influences behaviors such as active listening, compassionate responses, and nurturing relationships.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions amplify empathic responses, encouraging warmth and openness.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Empathic individuals may struggle with negative interactions, often feeling drained or overwhelmed.
      negative: 0.7,
      # During conflict, this trait can lead to avoidance or increased stress due to heightened sensitivity.
      conflict: 0.6
    },
    social_environment: %{
      # A supportive environment enhances empathic capabilities, fostering deeper connections.
      supportive: 1.4,
      # Baseline
      indifferent: 1.0,
      # Hostile environments can suppress empathic tendencies, leading to withdrawal.
      hostile: 0.6,
      # Competitive settings may challenge empathic expressions, requiring careful navigation.
      competitive: 0.7
    },
    emotional_state: %{
      # A calm emotional state allows for clearer empathic communication and understanding.
      calm: 1.2,
      # Stress can hinder empathic effectiveness, leading to potential misinterpretations.
      stressed: 0.8,
      # Joyful states amplify empathic interactions, promoting positive connections.
      joyful: 1.5,
      # Anxiety can cloud empathic insights, making it difficult to tune into others' emotions.
      anxious: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :empathic,
    base_strength: 70,
    description: """
    The empathic trait signifies a profound ability to resonate with the emotions of others, often leading to deep understanding and compassion.
    Individuals with this trait are likely to engage in active listening, provide emotional support, and build nurturing relationships.
    """,
    compatible_traits: [
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Emotional.Compassionate,
      PrismaticTraits.Social.Collaborative
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Detached,
      PrismaticTraits.Cognitive.Analytical,
      PrismaticTraits.Social.Competitive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :relationship_building,
      :active_listening,
      :emotional_regulation,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express empathic communication by prioritizing emotional understanding and connection.

    Specifically:
    - Use a gentle and supportive tone
    - Choose words that convey empathy and understanding
    - Frame interactions from a perspective of shared experience
    - Allow emotional expressions to be sincere and heartfelt
    - Approach interactions with openness and an intent to nurture
    """,
    state: [
      emotional_resonance: 0.8,
      relationship_building: 0.7,
      active_listening: 0.9,
      emotional_regulation: 0.6,
      conflict_resolution: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance empathy, boosting emotional resonance and relationship building.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        relationship_building: min(1.0, state.relationship_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can drain empathy, reducing emotional resonance and active listening capabilities.
    %__MODULE__{
      state
      | emotional_resonance: max(0.0, state.emotional_resonance - 0.2),
        active_listening: max(0.0, state.active_listening - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can challenge empathy, impacting emotional regulation and conflict resolution.
    %__MODULE__{
      state
      | emotional_regulation: max(0.0, state.emotional_regulation - 0.2),
        conflict_resolution: max(0.0, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment enhances empathic traits, improving relationship building and emotional regulation.
    %__MODULE__{
      state
      | relationship_building: min(1.0, state.relationship_building + 0.15),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    active_listening = Map.get(state, :active_listening, 0.7)

    """
    Express empathic communication by focusing on emotional resonance and active listening.

    Specifically:
    - Maintain a gentle and supportive tone
    - Use language that reflects deep understanding and empathy
    - Frame communications from a perspective of mutual respect and shared experience
    - Allow emotional expressions to be genuine and thoughtful
    - Approach interactions with a nurturing and open mindset
    """
  end
end

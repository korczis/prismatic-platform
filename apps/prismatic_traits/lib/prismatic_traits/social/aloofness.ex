defmodule PrismaticTraits.Social.Aloofness do
  @moduledoc """
  Aloofness trait implementation representing a reserved and distant social demeanor.

  This trait reflects a tendency toward emotional detachment and influences interpersonal interactions and communication patterns.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly encourage engagement, but aloof individuals remain reserved.
      positive: 1.2,
      # Baseline - typical state of aloofness without external influence.
      neutral: 1.0,
      # Aloof individuals might withdraw further in face of negativity, reinforcing detachment.
      negative: 0.8,
      # During conflict, aloofness manifests as heightened withdrawal and avoidance.
      conflict: 0.7
    },
    social_gathering: %{
      # Small gatherings may reduce the sense of overwhelm, slightly increasing engagement.
      small_group: 1.1,
      # Large crowds can enhance feelings of detachment due to overstimulation.
      large_crowd: 0.9,
      # Baseline - Familiarity doesn't significantly alter aloofness.
      familiar: 1.0,
      # Unfamiliar settings increase the tendency to remain distant and observant.
      unfamiliar: 0.8
    },
    emotional_context: %{
      # In calm settings, slight increase in openness, though still reserved.
      calm: 1.1,
      # Tension enhances the aloof nature, reinforcing withdrawal.
      tense: 0.85,
      # Baseline - Empathy from others doesn't necessarily change aloofness.
      empathetic: 1.0,
      # Hostility significantly increases withdrawal and emotional detachment.
      hostile: 0.75
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :aloofness,
    base_strength: 65,
    description: """
    The aloofness trait represents a reserved and emotionally distant demeanor in social contexts.
    This trait influences the way individuals engage in conversations, preferring observation over participation,
    and often leading to a perception of being unapproachable or indifferent.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Independence
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extraversion,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.OpenCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :interpersonal_engagement,
      :emotional_expression,
      :social_perception,
      :communication_style,
      :relationship_building
    ],
    prompt_instructions: """
    Express aloofness by maintaining a reserved tone and refraining from overly emotional language.

    Specifically:
    - Use concise and formal language
    - Maintain a neutral perspective, avoid personal anecdotes
    - Express minimal emotional response, focusing on logic and observation
    - Approach interactions with a sense of detachment, prioritizing privacy
    """,
    state: [
      interpersonal_engagement: 0.4,
      emotional_expression: 0.3,
      social_perception: 0.5,
      communication_style: 0.4,
      relationship_building: 0.3
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly encourage engagement, increasing interpersonal engagement.
    %__MODULE__{
      state
      | interpersonal_engagement: min(1.0, state.interpersonal_engagement + 0.1),
        emotional_expression: min(1.0, state.emotional_expression + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions reinforce withdrawal, decreasing engagement and expression.
    %__MODULE__{
      state
      | interpersonal_engagement: max(0.2, state.interpersonal_engagement - 0.2),
        emotional_expression: max(0.2, state.emotional_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations lead to increased emotional detachment and reduced communication.
    %__MODULE__{
      state
      | communication_style: max(0.2, state.communication_style - 0.15),
        relationship_building: max(0.2, state.relationship_building - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # Calm environments slightly increase openness and engagement.
    %__MODULE__{
      state
      | interpersonal_engagement: min(1.0, state.interpersonal_engagement + 0.05),
        communication_style: min(1.0, state.communication_style + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    interpersonal_engagement = Map.get(state, :interpersonal_engagement, 0.4)
    emotional_expression = Map.get(state, :emotional_expression, 0.3)
    _social_perception = Map.get(state, :social_perception, 0.5)
    communication_style = Map.get(state, :communication_style, 0.4)
    _relationship_building = Map.get(state, :relationship_building, 0.3)

    """
    Express aloofness by maintaining a reserved tone and focusing on observation.

    Specifically:
    - Use concise and formal language, maintaining a respectful distance
    - Analyze situations from a logical standpoint, avoiding emotional influence
    - Keep interactions brief and to the point, prioritizing efficiency
    - Maintain privacy and confidentiality, sharing only necessary information
    """
  end
end

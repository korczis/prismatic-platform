defmodule PrismaticTraits.Social.Connectedness do
  @moduledoc """
  Connectedness trait implementation representing the ability to form meaningful and deep connections with others.

  This trait reflects a tendency toward empathy, openness, and collaboration and influences how individuals interact in social settings, adapt to group dynamics, and resolve conflicts.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the sense of belonging and foster stronger connections.
      positive: 1.2,
      # Neutral interactions maintain current levels of connectedness without significant change.
      neutral: 1.0,
      # Negative interactions can reduce the feeling of safety and trust, impacting connectedness.
      negative: 0.8,
      # During conflicts, individuals might struggle to maintain empathy and openness.
      conflict: 0.7
    },
    social_environment: %{
      # Supportive environments enhance the ability to connect and empathize with others.
      supportive: 1.3,
      # Competitive settings may hinder open communication and mutual understanding.
      competitive: 0.9,
      # Isolation reduces opportunities for connection and may hinder social skills.
      isolated: 0.6,
      # Diverse environments can foster growth in understanding and empathy.
      diverse: 1.1
    },
    personal_mood: %{
      # Optimism can enhance one's ability to connect and maintain positive relationships.
      optimistic: 1.4,
      # Pessimism might lead to withdrawal from social engagements.
      pessimistic: 0.8,
      # Anxiety can create barriers to effective communication and connection.
      anxious: 0.7,
      # A calm demeanor facilitates open dialogue and stronger connections.
      calm: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :connectedness,
    # Reflects a strong inclination towards forming connections
    base_strength: 72,
    description: """
    The Connectedness trait embodies an individual's propensity to form and maintain meaningful relationships. 
    It influences behaviors such as empathy, active listening, and collaborative communication styles. 
    Those with high connectedness are often seen as approachable and understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Social.Collaboration,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CloseMindedness,
      PrismaticTraits.Social.Isolation,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.Competitiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy_expression,
      :relationship_building,
      :conflict_resolution,
      :collaborative_communication,
      :active_listening
    ],
    prompt_instructions: """
    Express connectedness by emphasizing empathy and understanding in interactions.

    Specifically:
    - Use a warm and inviting tone to encourage openness
    - Select words that convey compassion and understanding
    - Frame discussions from a perspective of shared experiences
    - Express emotions authentically to build trust
    - Approach interactions with a focus on finding common ground
    """,
    state: [
      empathy_expression: 0.85,
      relationship_building: 0.75,
      conflict_resolution: 0.7,
      collaborative_communication: 0.8,
      active_listening: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings provide opportunities to enhance connectedness through interactions.
    %__MODULE__{
      state
      | # Social settings boost empathy
        empathy_expression: min(1.0, state.empathy_expression + 0.1),
        # More connections are formed
        relationship_building: min(1.0, state.relationship_building + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can challenge connectedness by creating emotional barriers.
    %__MODULE__{
      state
      | # Empathy may decrease during conflict
        empathy_expression: max(0.2, state.empathy_expression - 0.2),
        # Ability to resolve conflicts may be strained
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_discussion}) do
    # Supportive discussions reinforce connectedness by reaffirming trust and understanding.
    %__MODULE__{
      state
      | # Communication is enhanced
        collaborative_communication: min(1.0, state.collaborative_communication + 0.2),
        # Listening skills are reinforced
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :isolation_period}) do
    # Periods of isolation can deteriorate the connectedness trait by limiting social interactions.
    %__MODULE__{
      state
      | # Fewer opportunities to build relationships
        relationship_building: max(0.2, state.relationship_building - 0.25),
        # Listening skills may diminish
        active_listening: max(0.2, state.active_listening - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathy_expression = Map.get(state, :empathy_expression, 0.85)
    _relationship_building = Map.get(state, :relationship_building, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    collaborative_communication = Map.get(state, :collaborative_communication, 0.8)
    _active_listening = Map.get(state, :active_listening, 0.9)

    """
    Express connectedness by focusing on empathy and collaborative dialogue.

    Specifically:
    - Use language that conveys genuine understanding and care
    - Engage in conversations with the intent to create mutual understanding
    - Approach discussions with empathy, allowing for diverse perspectives
    - Highlight shared goals and common interests to strengthen bonds
    - Maintain an open and inviting demeanor, fostering trust and openness
    """
  end
end

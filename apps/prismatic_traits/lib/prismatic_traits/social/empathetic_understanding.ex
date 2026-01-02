defmodule PrismaticTraits.Social.EmpatheticUnderstanding do
  @moduledoc """
  Empathetic understanding trait implementation representing the ability to deeply comprehend and resonate with others' emotions.

  This trait reflects a tendency toward active listening, emotional resonance, and genuine compassion, and influences one's ability to form meaningful connections and navigate social interactions with sensitivity.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances empathetic understanding by reinforcing emotional bonds.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen empathetic responses, leading to withdrawal.
      negative: 0.7,
      # During conflict, empathetic understanding may be challenged, requiring conscious effort to maintain.
      conflict: 0.6
    },
    emotional_intensity: %{
      # High emotional intensity can amplify empathetic responses, leading to deeper connections.
      high: 1.4,
      # Baseline
      medium: 1.0,
      # Low emotional intensity might reduce the immediacy of empathetic responses.
      low: 0.8
    },
    familiarity_level: %{
      # Closeness enhances the ability and drive to understand and resonate with others.
      close_relationship: 1.5,
      # Baseline
      acquaintance: 1.0,
      # With strangers, empathetic understanding may be more restrained.
      stranger: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :empathetic_understanding,
    # Reflects a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    Empathetic understanding is the capacity to perceive and share the emotional states of others. 
    It influences behaviors such as active listening, providing emotional support, and maintaining harmonious relationships. 
    This trait encourages open communication and fosters trust and cooperation in social settings.
    """,
    compatible_traits: [
      PrismaticTraits.Social.CommunicativeClarity,
      PrismaticTraits.Emotional.Sensitivity,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.ConflictOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :active_listening,
      :relationship_building,
      :conflict_resolution,
      :emotional_support
    ],
    prompt_instructions: """
    Express empathetic understanding by prioritizing compassion and emotional connection.

    Specifically:
    - Use a warm, inviting tone that conveys genuine care
    - Choose language that is inclusive and validating
    - Frame discussions from a perspective of mutual understanding
    - Express emotions openly, yet thoughtfully and respectfully
    - Approach interactions with patience and a willingness to listen deeply
    """,
    state: [
      emotional_resonance: 0.8,
      active_listening: 0.85,
      relationship_building: 0.75,
      conflict_resolution: 0.7,
      emotional_support: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions strengthen empathetic understanding by enhancing emotional resonance and active listening.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        active_listening: min(1.0, state.active_listening + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may reduce empathetic responses, challenging relationship building and conflict resolution skills.
    %__MODULE__{
      state
      | relationship_building: max(0.5, state.relationship_building - 0.2),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_support_request}) do
    # Providing emotional support reinforces empathetic understanding by strengthening emotional support and active listening.
    %__MODULE__{
      state
      | emotional_support: min(1.0, state.emotional_support + 0.1),
        active_listening: min(1.0, state.active_listening + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    _active_listening = Map.get(state, :active_listening, 0.85)
    _relationship_building = Map.get(state, :relationship_building, 0.75)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)
    emotional_support = Map.get(state, :emotional_support, 0.9)

    """
    Express empathetic understanding by focusing on creating an emotionally supportive environment.

    Specifically:
    - Foster an atmosphere of empathy with a warm, understanding tone
    - Use language that invites openness and trust
    - Consider the emotional context and adjust your approach to meet emotional needs
    - Highlight shared experiences and emotions to build rapport
    - Prioritize emotional support and active listening in all interactions
    """
  end
end

defmodule PrismaticTraits.Social.Outgoing do
  @moduledoc """
  Outgoing trait implementation representing an individual's propensity to engage with others actively and confidently.

  This trait reflects a tendency toward sociability, enthusiasm in interactions, and influences how one approaches new social situations and forms connections.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost enthusiasm and energy, amplifying outgoing tendencies.
      positive: 1.3,
      # Baseline; regular interactions that maintain current levels.
      neutral: 1.0,
      # Negative interactions slightly temper the outgoing nature but don't heavily impact it.
      negative: 0.8,
      # Conflicts can dampen the enthusiasm and energy that characterize an outgoing personality.
      conflict: 0.7
    },
    group_size: %{
      # Comfortable in small groups, maintaining baseline interaction levels.
      small: 1.0,
      # Thrives in medium-sized groups, increasing sociability.
      medium: 1.2,
      # Excels in large groups, significantly enhancing outgoing characteristics.
      large: 1.4,
      # While still effective, crowded environments may slightly overwhelm.
      crowd: 1.1
    },
    familiarity: %{
      # Familiar situations enhance confidence and outgoing behavior.
      familiar: 1.3,
      # Unfamiliar situations slightly reduce outgoing tendencies as adaptation occurs.
      unfamiliar: 0.9,
      # A mix of familiar and unfamiliar elements maintains a balanced outgoing response.
      mixed: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :outgoing,
    # Reflects a strong baseline intensity of outgoing characteristics
    base_strength: 75,
    description: """
    The Outgoing trait embodies a strong desire to engage socially, characterized by enthusiasm and confidence in interactions.
    It influences how individuals approach social settings, often leading to active participation, animated communication, and a readiness to form connections.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathetic,
      PrismaticTraits.Social.Charismatic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Social.Reserved,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Apprehensive,
      PrismaticTraits.Social.Introverted
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :communication_style,
      :network_building,
      :confidence_level,
      :enthusiasm_in_interactions
    ],
    prompt_instructions: """
    To express the Outgoing trait, focus on dynamic and engaging communication.

    Specifically:
    - Maintain a lively and energetic tone/style
    - Use language that is inclusive and encouraging
    - Frame interactions as opportunities for connection
    - Express emotions openly and positively
    - Approach interactions with an open and inviting demeanor
    """,
    state: [
      social_engagement: 0.8,
      communication_style: 0.75,
      network_building: 0.7,
      confidence_level: 0.85,
      enthusiasm_in_interactions: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions increase social engagement and confidence, enhancing outgoing traits.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        confidence_level: min(1.0, state.confidence_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback slightly reduces enthusiasm and confidence, impacting outgoing nature.
    %__MODULE__{
      state
      | enthusiasm_in_interactions: max(0.5, state.enthusiasm_in_interactions - 0.15),
        confidence_level: max(0.5, state.confidence_level - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_event}) do
    # Large group events enhance network building and social engagement.
    %__MODULE__{
      state
      | network_building: min(1.0, state.network_building + 0.15),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflict situations reduce social engagement and enthusiasm, challenging outgoing tendencies.
    %__MODULE__{
      state
      | social_engagement: max(0.4, state.social_engagement - 0.2),
        enthusiasm_in_interactions: max(0.5, state.enthusiasm_in_interactions - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.8)
    communication_style = Map.get(state, :communication_style, 0.75)
    _network_building = Map.get(state, :network_building, 0.7)
    confidence_level = Map.get(state, :confidence_level, 0.85)
    _enthusiasm_in_interactions = Map.get(state, :enthusiasm_in_interactions, 0.8)

    """
    To convey the Outgoing trait effectively, prioritize engaging and animated communication.

    Specifically:
    - Use energetic and warm tones to enhance social engagement
    - Choose inclusive words that foster a sense of belonging
    - Approach discussions with confidence and enthusiasm
    - Be open to sharing personal stories and insights
    - Maintain a positive outlook in conversations, focusing on building connections
    """
  end
end

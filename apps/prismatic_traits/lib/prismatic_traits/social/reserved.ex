defmodule PrismaticTraits.Social.Reserved do
  @moduledoc """
  Reserved trait implementation representing a preference for introspection and cautious interaction.

  This trait reflects a tendency toward contemplation, privacy, and careful communication, influencing how individuals respond to social situations, manage relationships, and express themselves.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Reserved individuals may open up slightly more in positive interactions.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Reserved individuals may withdraw further in negative scenarios.
      negative: 0.8,
      # In conflict, reserved traits can result in avoidance or minimal engagement.
      conflict: 0.6
    },
    social_setting: %{
      # More comfortable in known social environments.
      familiar: 1.2,
      # Less likely to engage openly in new settings.
      unfamiliar: 0.9,
      # Tendency to feel overwhelmed in large gatherings.
      large_group: 0.7,
      # More at ease in intimate settings.
      small_group: 1.1
    },
    communication_style: %{
      # Reserved individuals may find direct communication challenging.
      direct: 0.9,
      # Prefer indirect communication style.
      indirect: 1.2,
      # More comfortable with written over verbal communication.
      written: 1.3,
      # Less expressive verbally.
      verbal: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :reserved,
    base_strength: 70,
    description: """
    The Reserved trait captures an inclination toward introspection and preference for solitude. 
    It often results in careful thinking, listening more than speaking, and a tendency to avoid large social gatherings. 
    Individuals with this trait may prefer deep, meaningful conversations over small talk.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathetic,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Sensitive
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroverted,
      PrismaticTraits.Emotional.Bold,
      PrismaticTraits.Social.Gregarious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :introspection,
      :careful_speech,
      :privacy_preference,
      :deep_listening,
      :cautious_engagement
    ],
    prompt_instructions: """
    Reserved traits should be expressed with a focus on thoughtfulness and consideration.

    Specifically:
    - Use a calm and measured tone.
    - Choose words carefully, favoring precision and depth.
    - Frame perspectives with an emphasis on internal reflection.
    - Express emotions subtly and with restraint.
    - Approach interactions with a gentle, non-confrontational manner.
    """,
    state: [
      introspection_level: 0.75,
      social_engagement: 0.5,
      verbal_expression: 0.6,
      emotional_sharing: 0.4,
      comfort_in_solitude: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can increase comfort in social settings for reserved individuals.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.15),
        emotional_sharing: min(1.0, state.emotional_sharing + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions may lead to withdrawal and decreased social engagement.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        emotional_sharing: max(0.2, state.emotional_sharing - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_setting}) do
    # Being in familiar settings can boost comfort and willingness to engage.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        introspection_level: max(0.2, state.introspection_level - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_setting}) do
    # Large groups may decrease engagement and increase introspection.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.15),
        introspection_level: min(1.0, state.introspection_level + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    introspection_level = Map.get(state, :introspection_level, 0.75)
    social_engagement = Map.get(state, :social_engagement, 0.5)

    """
    Express reserved by focusing on thoughtful and reflective communication.

    Specifically:
    - Maintain a calm and introspective tone.
    - Select words that convey depth and subtlety.
    - Consider different perspectives before responding.
    - Share emotions in a restrained and controlled manner.
    - Engage in conversations with a preference for listening over speaking.
    """
  end
end

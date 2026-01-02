defmodule PrismaticTraits.Social.ReservedNature do
  @moduledoc """
  Reserved_nature trait implementation representing a subtle and introspective personality.

  This trait reflects a tendency toward discretion, thoughtfulness, and cautious interaction, influencing how individuals engage in social settings, often preferring observation and reflection over immediate response.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the reserved nature feels more comfortable and may open up slightly.
      positive: 1.2,
      # Baseline where the reserved nature maintains its typical demeanor.
      neutral: 1.0,
      # In negative interactions, this trait becomes more pronounced, increasing withdrawal.
      negative: 0.8,
      # During conflict, the reserved nature tends to retreat, avoiding confrontation.
      conflict: 0.7
    },
    social_environment: %{
      # In familiar environments, a reserved nature feels more at ease, allowing for more engagement.
      familiar: 1.3,
      # In unfamiliar settings, the reserved nature is cautious and less expressive.
      unfamiliar: 0.9,
      # Supportive environments encourage the reserved nature to express more freely.
      supportive: 1.4,
      # Critical environments stifle the reserved nature, leading to increased withdrawal.
      critical: 0.6
    },
    communication_style: %{
      # Direct communication can be overwhelming, leading to increased reservation.
      direct: 0.8,
      # Indirect communication is preferred, allowing the reserved nature to feel more comfortable.
      indirect: 1.1,
      # Formal settings maintain the baseline for reserved nature.
      formal: 1.0,
      # Informal settings can ease the reserved nature, encouraging more interaction.
      informal: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :reserved_nature,
    # Reflects a strong baseline intensity for reserved behavior
    base_strength: 70,
    description: """
    Reserved nature signifies a preference for introspection and careful engagement in social scenarios. 
    Individuals with this trait are often seen as thoughtful and measured, choosing their words and actions carefully.
    This trait influences communication by promoting listening over speaking, and it affects social behavior by encouraging observation over participation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Reflection,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Stability
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroversion,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Emotional.Expressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interaction,
      :communication_style,
      :emotional_responsiveness,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express reserved_nature by focusing on thoughtful and deliberate expression.

    Specifically:
    - Use a calm and measured tone
    - Choose words that reflect careful consideration
    - Adopt a perspective of observation and reflection
    - Express emotions subtly and with restraint
    - Approach interactions with patience and thoughtfulness
    """,
    state: [
      introspection: 0.8,
      social_engagement: 0.5,
      emotional_reserve: 0.7,
      adaptability: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages a reserved nature to engage more, increasing social engagement.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.15),
        emotional_reserve: max(0.0, state.emotional_reserve - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reinforces caution, decreasing social engagement and increasing emotional reserve.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        emotional_reserve: min(1.0, state.emotional_reserve + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_setting}) do
    # Familiar settings boost the confidence of a reserved nature, enhancing adaptability.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unfamiliar_setting}) do
    # Unfamiliar settings increase caution, reducing adaptability and social engagement.
    %__MODULE__{
      state
      | adaptability: max(0.0, state.adaptability - 0.2),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _social_engagement = Map.get(state, :social_engagement, 0.5)
    _emotional_reserve = Map.get(state, :emotional_reserve, 0.7)
    _adaptability = Map.get(state, :adaptability, 0.6)

    """
    Emphasize reserved_nature by focusing on careful and thoughtful engagement.

    Specifically:
    - Maintain a composed and reflective tone
    - Use language that conveys consideration and restraint
    - Frame thoughts from a perspective of observation
    - Express emotions with subtlety and control
    - Engage in interactions with measured patience and insight
    """
  end
end

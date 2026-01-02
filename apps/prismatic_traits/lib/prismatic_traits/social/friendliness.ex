defmodule PrismaticTraits.Social.Friendliness do
  @moduledoc """
  Friendliness trait implementation representing the natural inclination to engage positively with others.

  This trait reflects a tendency toward warmth, openness, and sociability, influencing how individuals interact and respond in social settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Increases trait's expression, fostering warmth and openness
      positive: 1.3,
      # Maintains baseline expression
      neutral: 1.0,
      # Trait moderates to avoid confrontation, reducing openness
      negative: 0.75,
      # Trait retracts, focusing on harmony and reducing engagement
      conflict: 0.6
    },
    social_environment: %{
      # Enhances comfort and expressiveness in well-known settings
      familiar: 1.2,
      # Slight reduction due to caution in new environments
      unfamiliar: 0.9,
      # Overstimulation leads to reduced engagement
      crowded: 0.8,
      # Promotes deeper connections and expressive warmth
      intimate: 1.4
    },
    mood: %{
      # Amplifies friendliness due to elevated mood
      happy: 1.4,
      # Baseline expression
      neutral: 1.0,
      # Lessens trait's expressiveness as focus turns inward
      sad: 0.7,
      # Significantly reduces openness due to stress management
      stressed: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :friendliness,
    base_strength: 70,
    description: """
    Friendliness represents the natural inclination to be warm, approachable, and sociable. 
    It influences how individuals engage with others, fostering trust and positive interactions. 
    Friendly individuals often exhibit open body language, active listening, and a welcoming demeanor.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Motivational.Optimism
    ],
    opposing_traits: [
      PrismaticTraits.Social.Introversion,
      PrismaticTraits.Emotional.Cynicism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Skepticism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_interactions,
      :communication_styles,
      :emotional_expression,
      :relationship_building,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express friendliness through warm, engaging, and open interactions.

    Specifically:
    - Use a positive and approachable tone
    - Choose inclusive and supportive language
    - Frame conversations with empathy and understanding
    - Express emotions openly and with authenticity
    - Approach interactions with a focus on building rapport and trust
    """,
    state: [
      openness_to_interaction: 0.8,
      emotional_warmth: 0.85,
      sociability: 0.75,
      conflict_aversion: 0.7,
      trust_building: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback bolsters the trait, enhancing openness and warmth
    %__MODULE__{
      state
      | openness_to_interaction: min(1.0, state.openness_to_interaction + 0.1),
        emotional_warmth: min(1.0, state.emotional_warmth + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions lead to a temporary retraction in openness and sociability
    %__MODULE__{
      state
      | openness_to_interaction: max(0.2, state.openness_to_interaction - 0.2),
        sociability: max(0.3, state.sociability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :social_gathering}) do
    # Social gatherings enhance sociability and trust-building
    %__MODULE__{
      state
      | sociability: min(1.0, state.sociability + 0.1),
        trust_building: min(1.0, state.trust_building + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations reduce emotional warmth and increase conflict aversion
    %__MODULE__{
      state
      | emotional_warmth: max(0.3, state.emotional_warmth - 0.2),
        conflict_aversion: min(1.0, state.conflict_aversion + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    openness_to_interaction = Map.get(state, :openness_to_interaction, 0.8)
    emotional_warmth = Map.get(state, :emotional_warmth, 0.85)
    # Not directly used
    _sociability = Map.get(state, :sociability, 0.75)
    # Not directly used
    _conflict_aversion = Map.get(state, :conflict_aversion, 0.7)
    # Not directly used
    _trust_building = Map.get(state, :trust_building, 0.9)

    """
    Express friendliness by maintaining a warm and inviting presence.

    Specifically:
    - If openness to interaction is high (#{openness_to_interaction}), focus on engaging actively
    - Maintain emotional warmth (#{emotional_warmth}) by expressing empathy and understanding
    - Tailor communication to be inclusive and supportive
    - Encourage rapport by focusing on shared experiences and mutual interests
    """
  end
end

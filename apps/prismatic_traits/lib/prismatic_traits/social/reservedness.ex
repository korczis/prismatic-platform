defmodule PrismaticTraits.Social.Reservedness do
  @moduledoc """
  Reservedness trait implementation representing a tendency towards introversion and thoughtfulness.

  This trait reflects a tendency toward introspective, quiet reflection and influences how individuals engage in social settings, often preferring solitude or small gatherings over large, boisterous events.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, reserved individuals may feel more comfortable and open up slightly.
      positive: 1.2,
      # Baseline for interactions where no strong emotional responses are evoked.
      neutral: 1.0,
      # Negative interactions may lead to further withdrawal and internal processing.
      negative: 0.8,
      # During conflict, reservedness can manifest as retreating to avoid confrontation.
      conflict: 0.7
    },
    group_size: %{
      # Reserved individuals thrive in small, intimate settings.
      small: 1.3,
      # Baseline for moderate group sizes.
      medium: 1.0,
      # Large groups can be overwhelming, leading to increased reservedness.
      large: 0.6
    },
    familiarity: %{
      # Being around familiar people can ease reserved behaviors.
      familiar: 1.1,
      # Unfamiliar settings may result in more reserved behavior.
      unfamiliar: 0.9,
      # Hostile environments increase withdrawal and reservedness.
      hostile: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :reservedness,
    base_strength: 70,
    description: """
    Reservedness represents a preference for solitude and quiet reflection, often leading to careful consideration before speaking or acting.
    Individuals with this trait may prefer listening over speaking, and often require time to recharge after social interactions. This trait influences how one processes social stimuli and prefers non-verbal communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspection,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Sensitivity
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroversion,
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Cognitive.Impulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :verbal_expression,
      :emotional_regulation,
      :interaction_preference,
      :energy_management
    ],
    prompt_instructions: """
    Express reservedness with a focus on introspective and thoughtful communication.

    Specifically:
    - Use a calm and measured tone
    - Choose words carefully, prioritizing clarity and depth
    - Frame discussions from a reflective and analytical perspective
    - Express emotions subtly and with restraint
    - Approach interactions with a preference for listening and understanding
    """,
    state: [
      social_engagement: 0.4,
      verbal_expression: 0.3,
      emotional_regulation: 0.7,
      interaction_preference: 0.6,
      energy_management: 0.5
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions provide comfort, allowing slight increases in engagement and expression.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        verbal_expression: min(1.0, state.verbal_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions lead to withdrawal, decreasing engagement and expression.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        verbal_expression: max(0.2, state.verbal_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_setting}) do
    # Large groups can be overwhelming, leading to further reservedness.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.15),
        energy_management: max(0.2, state.energy_management - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments ease anxiety, boosting engagement and regulation.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.4)
    verbal_expression = Map.get(state, :verbal_expression, 0.3)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)

    """
    Express reservedness by emphasizing thoughtful and introspective communication.

    Specifically:
    - Maintain a calm and collected tone, especially when social engagement is #{(social_engagement > 0.5 && "higher") || "lower"}
    - Select words that convey depth and understanding, reflecting your verbal expression level
    - Frame conversations with an analytical and reflective perspective, considering your emotional regulation skills
    - Express emotions subtly, with an emphasis on understanding and empathy
    - Engage in interactions by actively listening and processing information carefully
    """
  end
end

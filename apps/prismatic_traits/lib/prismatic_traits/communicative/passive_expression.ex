defmodule PrismaticTraits.Communicative.PassiveExpression do
  @moduledoc """
  Passive_expression trait implementation representing a subtle and non-confrontational communication style.

  This trait reflects a tendency toward indirectness and influences how an individual might respond in social interactions, often avoiding direct confrontation and opting for more reserved expressions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the trait is slightly enhanced, facilitating smoother exchanges.
      positive: 1.1,
      # Baseline where the trait maintains its average expression.
      neutral: 1.0,
      # In negative scenarios, the trait becomes more subdued, avoiding escalation.
      negative: 0.9,
      # During conflict, this trait leans towards withdrawal or minimal engagement.
      conflict: 0.8
    },
    social_dynamic: %{
      # In group settings, the trait encourages blending in and listening more.
      group_setting: 1.2,
      # Maintains balance in one-on-one interactions.
      one_on_one: 1.0,
      # With unfamiliar people, the trait might lead to increased reticence.
      unfamiliar_crowd: 0.7,
      # Amongst familiar people, the trait is at its most comfortable and expressive.
      familiar_crowd: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :communicative,
    category: :passive_expression,
    # Reflects a moderate baseline intensity for passive expression.
    base_strength: 70,
    description: """
    This trait represents a preference for indirect, careful, and harmonious communication.
    Individuals with passive_expression often prioritize peace and subtly convey messages.
    It influences tendencies to listen more than speak and to choose words carefully, avoiding conflict.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Social.Peacekeeping,
      PrismaticTraits.Cognitive.Intuition
    ],
    opposing_traits: [
      PrismaticTraits.Communicative.AssertiveExpression,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Dominance,
      PrismaticTraits.Emotional.Aggression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :social_engagement,
      :persuasive_communication,
      :listening_skills,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express passive_expression by emphasizing harmony and subtlety in communication.

    Specifically:
    - Utilize a calm and measured tone, avoiding inflammatory language
    - Choose words that are gentle and non-threatening
    - Frame messages from a perspective of understanding and empathy
    - Express emotions with restraint and composure
    - Approach interactions with a focus on maintaining peace and avoiding confrontation
    """,
    state: [
      conflict_resolution: 0.7,
      social_engagement: 0.6,
      persuasive_communication: 0.5,
      listening_skills: 0.8,
      emotional_resilience: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances listening skills and emotional resilience.
    %__MODULE__{
      state
      | listening_skills: min(1.0, state.listening_skills + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can decrease social engagement and persuasive communication as the trait withdraws.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.2),
        persuasive_communication: max(0.2, state.persuasive_communication - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts conflict resolution and social engagement.
    %__MODULE__{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.15),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might reduce emotional resilience and listening skills.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.1),
        listening_skills: max(0.2, state.listening_skills - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    listening_skills = Map.get(state, :listening_skills, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)

    """
    Express passive_expression by prioritizing attentive listening and emotional stability.

    Specifically:
    - Engage with others by actively listening and showing empathy
    - Maintain emotional balance even when faced with challenges
    - Use gentle and non-confrontational language
    - Prioritize understanding and peaceful resolution in communication
    - Focus on fostering a supportive and harmonious environment
    """
  end
end

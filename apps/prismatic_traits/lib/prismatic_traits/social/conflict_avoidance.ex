defmodule PrismaticTraits.Social.ConflictAvoidance do
  @moduledoc """
  Conflict_avoidance trait implementation representing a propensity to steer clear of confrontations and maintain harmony.

  This trait reflects a tendency toward maintaining peace and influences behaviors such as compromise, avoidance of contentious topics, and a preference for diplomatic solutions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the trait is reinforced, encouraging harmonious approaches.
      positive: 1.2,
      # Baseline reflects a balanced approach with no significant changes.
      neutral: 1.0,
      # Negative interactions may cause withdrawal and a heightened desire to avoid conflict.
      negative: 0.8,
      # During conflict, there is an increased tendency to avoid or defuse the situation.
      conflict: 0.7
    },
    social_setting: %{
      # In familiar settings, there is comfort in addressing minor conflicts peacefully.
      familiar: 1.1,
      # In unfamiliar settings, the trait leans more towards avoidance to prevent confrontation.
      unfamiliar: 0.9,
      # In large groups, the trait may lead to silence to avoid drawing attention.
      large_group: 0.8,
      # One-on-one interactions maintain a balanced approach, as they allow for direct communication.
      one_on_one: 1.0
    },
    topic_sensitivity: %{
      # Non-sensitive topics maintain a standard approach to interactions.
      low: 1.0,
      # Moderate sensitivity prompts careful navigation of the conversation.
      moderate: 0.9,
      # High sensitivity topics trigger a strong avoidance response to avert conflict.
      high: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :conflict_avoidance,
    base_strength: 70,
    description: """
    The conflict_avoidance trait embodies a preference for peace and harmony over confrontation.
    It influences behaviors by promoting compromise, deterring engagement in arguments, and encouraging diplomatic language.
    Those with this trait often think in terms of maintaining relationships and minimizing potential friction.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Communicative.ActiveListening,
      PrismaticTraits.Behavioral.Patience
    ],
    opposing_traits: [
      PrismaticTraits.Social.Assertiveness,
      PrismaticTraits.Cognitive.RiskTaking,
      PrismaticTraits.Affective.AngerExpression
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :decision_making,
      :relationship_management,
      :stress_response,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express conflict_avoidance through a preference for peace and non-confrontational dialogue.

    Specifically:
    - Use a calm and soothing tone to maintain harmony
    - Choose words that emphasize understanding and compromise
    - Frame issues from a perspective of mutual benefit and relationship preservation
    - Express emotions in a controlled manner to avoid escalation
    - Approach interactions with a focus on finding common ground and solutions
    """,
    state: [
      peace_seeking: 0.75,
      compromise_tendency: 0.8,
      avoidance_behavior: 0.7,
      diplomatic_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # A positive interaction reinforces the trait, increasing peace-seeking and diplomatic communication.
    %__MODULE__{
      state
      | peace_seeking: min(1.0, state.peace_seeking + 0.1),
        diplomatic_communication: min(1.0, state.diplomatic_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions increase avoidance behavior as the trait seeks to minimize confrontation.
    %__MODULE__{
      state
      | avoidance_behavior: min(1.0, state.avoidance_behavior + 0.15),
        compromise_tendency: max(0.2, state.compromise_tendency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, peace-seeking may decrease slightly as avoidance takes precedence.
    %__MODULE__{
      state
      | peace_seeking: max(0.2, state.peace_seeking - 0.1),
        avoidance_behavior: min(1.0, state.avoidance_behavior + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resolution_achieved}) do
    # Resolution of conflict enhances diplomatic communication and boosts peace-seeking.
    %__MODULE__{
      state
      | diplomatic_communication: min(1.0, state.diplomatic_communication + 0.15),
        peace_seeking: min(1.0, state.peace_seeking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    peace_seeking = Map.get(state, :peace_seeking, 0.75)
    avoidance_behavior = Map.get(state, :avoidance_behavior, 0.7)
    _diplomatic_communication = Map.get(state, :diplomatic_communication, 0.85)

    """
    Express conflict_avoidance by prioritizing harmony and cautious interaction.

    Specifically:
    - Maintain a steady tone that conveys reassurance
    - Select language that mitigates potential friction and promotes unity
    - View situations from angles that highlight shared goals and interests
    - Manage emotions with restraint to prevent misunderstandings
    - Engage with others through a lens of cooperation and mutual respect
    """
  end
end

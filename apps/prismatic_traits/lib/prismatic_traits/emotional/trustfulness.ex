defmodule PrismaticTraits.Emotional.Trustfulness do
  @moduledoc """
  Trustfulness trait implementation representing a deep-seated inclination to rely on the sincerity and good intentions of others.

  This trait reflects a tendency toward openness, belief in others' integrity, and influences social interactions, relationship-building, and conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, such as support or affirmation, enhances trustfulness.
      positive: 1.2,
      # Baseline level for interactions that neither enhance nor diminish trust.
      neutral: 1.0,
      # Negative interactions, like deception or betrayal, decrease the level of trustfulness.
      negative: 0.8,
      # In conflict situations, trustfulness tends to be challenged and reduced.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment fosters and enhances trust.
      supportive: 1.3,
      # Competitive environments may hinder trust-building.
      competitive: 0.9,
      # Cooperative settings enhance trust through collaboration.
      cooperative: 1.1,
      # Isolation can significantly reduce trustfulness due to lack of interaction.
      isolating: 0.6
    },
    personal_experience: %{
      # Consistent experiences build trust over time.
      consistent: 1.4,
      # Varied experiences maintain baseline trust levels.
      varied: 1.0,
      # Unpredictability can lead to reduced trust.
      unpredictable: 0.7,
      # Traumatic experiences severely lower trust levels.
      traumatic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :trustfulness,
    # Reflects a strong baseline of trustfulness
    base_strength: 70,
    description: """
    Trustfulness is a fundamental emotional trait that embodies a readiness to rely on the integrity and words of others. 
    It influences behaviors such as openness in communication, willingness to build and maintain relationships, and resilience in social conflicts. 
    This trait encourages a perspective that sees the best in others and fosters a collaborative atmosphere.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Skepticism,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Cynicism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :relationship_building,
      :conflict_resolution,
      :communication_style,
      :social_perception,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express trustfulness by emphasizing the positive intentions and reliability of others.

    Specifically:
    - Use a warm and inviting tone that fosters openness
    - Choose language that highlights cooperation and integrity
    - Frame discussions with a perspective that assumes goodwill
    - Convey emotional sincerity and belief in mutual respect
    - Approach interactions with an assumption of mutual benefit
    """,
    state: [
      trust_level: 0.8,
      openness_to_others: 0.75,
      conflict_resilience: 0.7,
      social_engagement: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance trustfulness by reinforcing positive beliefs about others.
    %__MODULE__{
      state
      | trust_level: min(1.0, state.trust_level + 0.1),
        openness_to_others: min(1.0, state.openness_to_others + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions decrease trustfulness as they introduce doubts about others' intentions.
    %__MODULE__{
      state
      | trust_level: max(0.2, state.trust_level - 0.15),
        openness_to_others: max(0.2, state.openness_to_others - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :build_relationship}) do
    # Building relationships inherently requires and fosters trust, enhancing this trait.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        conflict_resilience: min(1.0, state.conflict_resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_conflict}) do
    # Experiencing conflict tests trustfulness, potentially challenging one's resilience.
    %__MODULE__{
      state
      | conflict_resilience: max(0.2, state.conflict_resilience - 0.1),
        trust_level: max(0.3, state.trust_level - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    trust_level = Map.get(state, :trust_level, 0.7)
    _openness_to_others = Map.get(state, :openness_to_others, 0.7)
    conflict_resilience = Map.get(state, :conflict_resilience, 0.7)
    _social_engagement = Map.get(state, :social_engagement, 0.8)

    """
    Express trustfulness by focusing on the integrity and reliability of others.

    Specifically:
    - Emphasize trust by assuming the best intentions (trust_level: #{trust_level})
    - Highlight persistence in resolving conflicts amicably (conflict_resilience: #{conflict_resilience})
    - Foster environments that encourage mutual respect and collaboration
    - Use language that is inclusive and reassuring
    """
  end
end

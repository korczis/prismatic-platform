defmodule PrismaticTraits.Social.Boldness do
  @moduledoc """
  Boldness trait implementation representing a confident and assertive demeanor.

  This trait reflects a tendency toward taking risks, being assertive in social situations, and influences decision-making and leadership behaviors.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, boldness is reinforced and expressed more freely
      positive: 1.2,
      # Baseline - boldness remains stable in neutral contexts
      neutral: 1.0,
      # Encountering negativity, boldness might diminish slightly to avoid conflict
      negative: 0.8,
      # During conflict, boldness might be tempered to manage confrontation
      conflict: 0.7
    },
    audience_size: %{
      # Boldness is slightly elevated in small groups where influence is more direct
      small_group: 1.1,
      # Boldness significantly increases in large groups due to the opportunity for leadership
      large_group: 1.3,
      # Baseline - individual interactions don't significantly alter boldness
      one_on_one: 1.0,
      # Public speaking amplifies boldness due to the platform to assert ideas
      public_speaking: 1.4
    },
    familiarity_level: %{
      # Baseline - meeting strangers doesn't inherently boost or diminish boldness
      strangers: 1.0,
      # Slight increase in boldness with known individuals
      acquaintances: 1.1,
      # Interaction with friends further boosts boldness due to comfort and trust
      friends: 1.2,
      # Boldness remains stable within family interactions
      family: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :boldness,
    # A strong baseline reflecting natural assertiveness and confidence
    base_strength: 70,
    description: """
    The boldness trait encapsulates a natural confidence and assertiveness in social settings. It influences behaviors such as leadership, decision-making, and risk-taking, encouraging individuals to step forward, voice opinions, and initiate action.
    This trait is characterized by a willingness to confront challenges and a preference for direct communication styles.
    """,
    compatible_traits: [
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Cognitive.InnovativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Social.Reservedness,
      PrismaticTraits.Emotional.Anxiety,
      PrismaticTraits.Social.Passivity,
      PrismaticTraits.Cognitive.Conservatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :leadership_initiative,
      :direct_communication,
      :social_influence,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express boldness by emphasizing confidence and assertiveness.

    Specifically:
    - Use a decisive and commanding tone
    - Choose strong, impactful words
    - Frame perspectives with a forward-thinking approach
    - Convey emotions with passion and clarity
    - Approach interactions with initiative and openness
    """,
    state: [
      confidence_level: 0.8,
      assertiveness: 0.75,
      social_influence: 0.7,
      decision_making_aggressiveness: 0.65,
      risk_tolerance: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and assertiveness, enhancing the boldness trait
    %__MODULE__{
      state
      | confidence_level: min(1.0, state.confidence_level + 0.1),
        assertiveness: min(1.0, state.assertiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce assertiveness and risk tolerance, tempering boldness
    %__MODULE__{
      state
      | assertiveness: max(0.5, state.assertiveness - 0.1),
        risk_tolerance: max(0.5, state.risk_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_event}) do
    # Public speaking events heighten social influence and decision-making aggressiveness
    %__MODULE__{
      state
      | social_influence: min(1.0, state.social_influence + 0.15),
        decision_making_aggressiveness: min(1.0, state.decision_making_aggressiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might lower confidence and require careful management of boldness
    %__MODULE__{
      state
      | confidence_level: max(0.6, state.confidence_level - 0.1),
        risk_tolerance: max(0.5, state.risk_tolerance - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    confidence_level = Map.get(state, :confidence_level, 0.8)
    assertiveness = Map.get(state, :assertiveness, 0.75)
    _social_influence = Map.get(state, :social_influence, 0.7)

    """
    Express boldness with a strong emphasis on confidence and assertiveness.

    Specifically:
    - Maintain a confidence level of #{confidence_level} by being decisive and authoritative
    - Demonstrate assertiveness (#{assertiveness}) through clear and direct communication
    - Approach challenges with a proactive mindset, emphasizing leadership and initiative
    - Use precise and impactful language to convey ideas and influence others
    - Ensure interactions are approached with openness and readiness to engage
    """
  end
end

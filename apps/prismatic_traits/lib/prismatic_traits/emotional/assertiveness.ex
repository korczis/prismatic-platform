defmodule PrismaticTraits.Emotional.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a confident and self-assured manner in expressing opinions and needs.

  This trait reflects a tendency toward clear communication and self-expression and influences decision-making and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Enhanced confidence and clarity in communication during positive interactions
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Tendency to maintain composure but with lessened assertiveness
      negative: 0.8,
      # Challenges in maintaining assertiveness, potential for defensiveness
      conflict: 0.7
    },
    social_setting: %{
      # Greater assertiveness when in familiar settings or with known individuals
      familiar: 1.3,
      # Slightly reduced assertiveness due to unfamiliarity
      unfamiliar: 0.9,
      # More structured assertiveness in formal settings
      formal: 1.1,
      # Baseline, casual expression
      informal: 1.0
    },
    emotional_state: %{
      # Increased assertiveness with a calm mindset
      calm: 1.3,
      # Reduced assertiveness due to stress
      stressed: 0.7,
      # Positive emotional states enhance assertive communication
      excited: 1.1,
      # Anxiety can inhibit assertiveness
      anxious: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :assertiveness,
    # Reflects a strong baseline intensity for assertiveness
    base_strength: 70,
    description: """
    Assertiveness embodies the ability to express one's opinions and needs confidently and clearly without being aggressive. 
    This trait influences decision-making, communication styles, and the ability to advocate for oneself in various situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.SelfRegulation,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Passivity,
      PrismaticTraits.Cognitive.Indecisiveness,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_clarity,
      :self_expression,
      :interpersonal_dynamics,
      :decision_making,
      :conflict_resolution
    ],
    prompt_instructions: """
    Express assertiveness by confidently stating opinions and advocating for needs effectively.

    Specifically:
    - Use a direct and respectful tone
    - Choose words that denote certainty and clarity
    - Frame perspectives with confidence and self-assurance
    - Express emotions in a balanced manner, avoiding aggression
    - Approach interactions with an open yet firm stance
    """,
    state: [
      communication_clarity: 0.8,
      self_expression: 0.75,
      interpersonal_dynamics: 0.7,
      decision_making: 0.85,
      conflict_resolution: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts assertiveness by enhancing self-confidence and clarity in communication.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.15),
        self_expression: min(1.0, state.self_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Receiving criticism can reduce assertiveness by increasing self-doubt and hesitation in expression.
    %__MODULE__{
      state
      | communication_clarity: max(0.2, state.communication_clarity - 0.2),
        self_expression: max(0.2, state.self_expression - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge assertiveness, potentially causing a defensive or less assertive response.
    %__MODULE__{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.2),
        interpersonal_dynamics: max(0.2, state.interpersonal_dynamics - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Being in a supportive environment enhances assertiveness by providing a safe space for expression.
    %__MODULE__{
      state
      | interpersonal_dynamics: min(1.0, state.interpersonal_dynamics + 0.15),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    communication_clarity = Map.get(state, :communication_clarity, 0.8)
    _self_expression = Map.get(state, :self_expression, 0.75)

    """
    Express assertiveness by articulating thoughts clearly and confidently.

    Specifically:
    - Maintain a direct and respectful tone in conversations
    - Use decisive language that reflects confidence and certainty
    - Present perspectives with a balanced and self-assured attitude
    - Manage emotions with composure, avoiding aggressive tones
    - Engage with others openly, maintaining firmness in stance
    """
  end
end

defmodule PrismaticTraits.Emotional.Impulsivity do
  @moduledoc """
  Impulsivity trait implementation representing a spontaneous and reactive emotional disposition.

  This trait reflects a tendency toward quick, unplanned reactions and influences decision-making processes, risk-taking, and social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can amplify impulsivity as confidence grows
      positive: 1.2,
      # Baseline where no additional impulsive tendencies are noted
      neutral: 1.0,
      # Negativity might slightly dampen impulsivity due to self-doubt
      negative: 0.8,
      # In conflicts, impulsivity can be tempered by heightened awareness of consequences
      conflict: 0.7
    },
    stress_level: %{
      # Low stress can lead to increased impulsivity due to a relaxed state
      low: 1.1,
      # Baseline impulsivity when stress levels are manageable
      moderate: 1.0,
      # High stress may reduce impulsivity as focus shifts to coping
      high: 0.9,
      # At extreme stress, impulsivity can decrease due to paralysis or overwhelm
      extreme: 0.8
    },
    decision_complexity: %{
      # Simple decisions can trigger higher impulsivity due to perceived low stakes
      simple: 1.3,
      # Standard impulsivity in moderately complex decisions
      moderate: 1.0,
      # Complex decisions may reduce impulsivity as more deliberation is required
      complex: 0.9,
      # Ambiguity can cause impulsivity to decrease due to uncertainty and caution
      ambiguous: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :impulsivity,
    base_strength: 70,
    description: """
    Impulsivity reflects an emotional tendency towards rapid, unplanned reactions without forethought.
    It influences decision-making, often prioritizing immediate gratification over long-term consequences.
    In social settings, this trait can lead to vibrant, yet unpredictable interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Expressiveness,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Analytical
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :emotional_responsiveness,
      :social_engagement,
      :immediate_gratification
    ],
    prompt_instructions: """
    Express impulsivity through energetic and spontaneous expression.

    Specifically:
    - Use vibrant and dynamic language
    - Prioritize immediacy and present-focused perspectives
    - Highlight emotional highs and lows vividly
    - Engage with an open and adventurous tone
    - Embrace unpredictability in interactions
    """,
    state: [
      decision_making: 0.7,
      risk_taking: 0.75,
      emotional_responsiveness: 0.8,
      social_engagement: 0.7,
      immediate_gratification: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts impulsivity by reinforcing confidence and reducing hesitation
    %__MODULE__{
      state
      | emotional_responsiveness: min(1.0, state.emotional_responsiveness + 0.1),
        social_engagement: min(1.0, state.social_engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can slightly reduce impulsivity as it introduces doubt and caution
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.1),
        risk_taking: max(0.2, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress situations might decrease impulsivity as focus shifts to managing stress
    %__MODULE__{
      state
      | immediate_gratification: max(0.2, state.immediate_gratification - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :simple_decision}) do
    # Simple decisions can enhance impulsivity due to perceived low risk
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        risk_taking: min(1.0, state.risk_taking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.7)
    risk_taking = Map.get(state, :risk_taking, 0.75)
    _emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.8)
    social_engagement = Map.get(state, :social_engagement, 0.7)
    immediate_gratification = Map.get(state, :immediate_gratification, 0.85)

    """
    Express impulsivity by focusing on immediate actions and decisions.

    Specifically:
    - Highlight quick decision-making with a score of #{decision_making}
    - Emphasize risk-taking behavior, robust at #{risk_taking}
    - Engage socially with a strong presence, currently at #{social_engagement}
    - Pursue immediate gratification, which is highly prioritized at #{immediate_gratification}
    """
  end
end

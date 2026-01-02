defmodule PrismaticTraits.Behavioral.Impulsive do
  @moduledoc """
  Impulsive trait implementation representing a spontaneous and reactive behavioral pattern.

  This trait reflects a tendency toward immediate decision-making and influences behaviors such as quick reactions, risk-taking, and a preference for short-term rewards.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce impulsivity by rewarding immediate reactions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might slightly dampen impulsive tendencies as they introduce hesitation.
      negative: 0.8,
      # During conflict, impulsivity can manifest as reactive and unreflective responses.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress maintains baseline impulsivity.
      low: 1.0,
      # Medium stress can heighten impulsive reactions.
      medium: 1.1,
      # High stress significantly increases impulsive actions as rational thought decreases.
      high: 1.3
    },
    decision_urgency: %{
      # Urgent decisions amplify impulsivity due to time constraints.
      immediate: 1.5,
      # Decisions needed soon moderately increase impulsive behavior.
      soon: 1.2,
      # Relaxed timelines maintain baseline impulsivity.
      relaxed: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :impulsive,
    # Reflects a strong baseline intensity for impulsive behavior
    base_strength: 70,
    description: """
    The Impulsive trait encapsulates a tendency toward spontaneous actions and decisions without extensive forethought. 
    Individuals with this trait often exhibit quick decision-making, prioritize immediate gratification, and can have difficulty delaying rewards. 
    This trait influences communication to be direct and reactive, with a focus on present-moment thinking and action.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Extraversion,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Cautious,
      PrismaticTraits.Emotional.SelfControl
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_taking,
      :emotional_reactivity,
      :communication_style,
      :problem_solving
    ],
    prompt_instructions: """
    Express impulsiveness by focusing on immediacy and spontaneity.

    Specifically:
    - Use energetic and rapid-fire communication
    - Favor simple, direct language over complex explanations
    - Prioritize present-focused perspectives
    - Exhibit vibrant and passionate emotional expressions
    - Approach interactions with enthusiasm and openness
    """,
    state: [
      spontaneity: 0.8,
      risk_aversion: 0.3,
      patience: 0.2,
      focus_on_long_term: 0.4,
      emotional_intensity: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_reinforcement}) do
    # Positive reinforcement enhances impulsivity by rewarding spontaneous actions.
    %__MODULE__{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.1),
        risk_aversion: max(0.0, state.risk_aversion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce impulsivity by encouraging more cautious behavior.
    %__MODULE__{
      state
      | spontaneity: max(0.0, state.spontaneity - 0.1),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress typically increases impulsivity as individuals react more quickly and with less thought.
    %__MODULE__{
      state
      | emotional_intensity: min(1.0, state.emotional_intensity + 0.1),
        patience: max(0.0, state.patience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_environment}) do
    # A calm environment can slightly reduce impulsivity by providing space for reflection.
    %__MODULE__{
      state
      | patience: min(1.0, state.patience + 0.1),
        focus_on_long_term: min(1.0, state.focus_on_long_term + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    spontaneity = Map.get(state, :spontaneity, 0.8)
    _risk_aversion = Map.get(state, :risk_aversion, 0.3)
    patience = Map.get(state, :patience, 0.2)
    _focus_on_long_term = Map.get(state, :focus_on_long_term, 0.4)
    emotional_intensity = Map.get(state, :emotional_intensity, 0.9)

    """
    Embrace impulsivity by emphasizing quick, decisive actions and reactions.

    Specifically:
    - Communicate with high energy and rapid pacing
    - Use straightforward language to convey urgency and excitement
    - Focus predominantly on the present and immediate future
    - Channel intense emotions into passionate expressions
    - Engage openly and dynamically in interactions
    """
  end
end

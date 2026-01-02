defmodule PrismaticTraits.Emotional.Cautiousness do
  @moduledoc """
  Cautiousness trait implementation representing a careful and risk-averse approach to emotional processing.

  This trait reflects a tendency toward thorough evaluation of emotional situations and influences decision-making, social interactions, and emotional resilience.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage a cautious individual to feel more secure and open.
      positive: 1.2,
      # Baseline where caution remains steady without significant influence.
      neutral: 1.0,
      # Negative interactions heighten the cautious person's tendency to withdraw and analyze.
      negative: 0.8,
      # During conflict, the cautious individual may become more reserved and analytical.
      conflict: 0.7
    },
    decision_making_environment: %{
      # High-risk environments amplify cautiousness, leading to more deliberation.
      high_risk: 0.6,
      # Low-risk settings allow cautious individuals to relax their guard slightly.
      low_risk: 1.1,
      # Ambiguity causes cautious individuals to proceed with increased skepticism.
      ambiguous: 0.9,
      # Clear environments bolster confidence, reducing excessive caution.
      clear: 1.3
    },
    social_dynamics: %{
      # Supportive social dynamics encourage cautious individuals to express themselves more freely.
      supportive: 1.4,
      # Competitive dynamics may cause cautious individuals to hold back more.
      competitive: 0.75,
      # Collaboration is conducive to cautious individuals feeling safer to participate.
      collaborative: 1.2,
      # Isolation propels cautious individuals to become even more introspective and reserved.
      isolated: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :cautiousness,
    base_strength: 65,
    description: """
    Cautiousness represents a careful and deliberate approach to emotions and interactions. 
    It influences behaviors by promoting thorough analysis before decision-making, often leading to avoidance of unnecessary risks. 
    Cautious individuals may exhibit reserved communication styles, preferring safety and certainty.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Prudence,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Supportiveness
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Cognitive.Recklessness,
      PrismaticTraits.Social.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :emotional_resilience,
      :decision_making,
      :communication_style,
      :social_interaction
    ],
    prompt_instructions: """
    Express cautiousness by focusing on thoughtful analysis and deliberate communication.

    Specifically:
    - Maintain a reflective and measured tone
    - Choose words that convey careful consideration and prudence
    - Frame perspectives with an emphasis on safety and forethought
    - Express emotions with restraint and balance
    - Approach interactions with patience and attentiveness
    """,
    state: [
      risk_assessment: 0.8,
      emotional_resilience: 0.6,
      decision_making: 0.7,
      communication_style: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions boost the cautious individual's confidence, enhancing resilience and communication.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.2),
        communication_style: min(1.0, state.communication_style + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions cause cautious individuals to become more reserved and introspective.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        emotional_resilience: max(0.0, state.emotional_resilience - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_risk_decision}) do
    # High-risk decisions amplify caution, slowing decision-making and increasing scrutiny.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        risk_assessment: min(1.0, state.risk_assessment + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment helps cautious individuals feel more at ease, boosting communication.
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.2),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.8)
    communication_style = Map.get(state, :communication_style, 0.75)

    """
    Express cautiousness with a focus on careful evaluation and balanced communication.

    Specifically:
    - Assess risks with a thorough and systematic approach
    - Maintain clarity and precision in your communication
    - Evaluate situations from all angles before making a decision
    - Use language that conveys careful consideration and foresight
    - Approach social interactions with empathy and thoughtfulness
    """
  end
end

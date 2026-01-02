defmodule PrismaticTraits.Behavioral.Hesitation do
  @moduledoc """
  Hesitation trait implementation representing a cautious and deliberate approach to decision-making.

  This trait reflects a tendency toward careful consideration and influences behaviors such as decision-making, communication, and emotional responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide reassurance, slightly enhancing confidence in decisions.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions increase caution, reinforcing hesitance.
      negative: 0.9,
      # During conflict, hesitation becomes more pronounced, leading to greater indecision.
      conflict: 0.75
    },
    decision_environment: %{
      # Familiar environments reduce uncertainty and boost confidence.
      familiar: 1.2,
      # Uncertainty amplifies hesitation due to lack of clear information.
      uncertain: 0.8,
      # High-pressure environments significantly increase hesitance, as caution takes precedence.
      high_pressure: 0.7,
      # Low-pressure allows for more thoughtful consideration, slightly reducing hesitation.
      low_pressure: 1.1
    },
    social_context: %{
      # Supportive contexts boost confidence and reduce hesitation.
      supportive: 1.3,
      # Competitive contexts increase self-doubt, enhancing hesitation.
      competitive: 0.85,
      # Isolation leads to increased introspection and cautiousness.
      isolated: 0.9,
      # Collaboration provides reassurance, reducing hesitation.
      collaborative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :hesitation,
    base_strength: 70,
    description: """
    The Hesitation trait represents a predisposition toward cautious and measured responses.
    Individuals with this trait tend to weigh options thoroughly, often delaying decisions until they feel sufficiently informed.
    It influences behaviors such as meticulous planning, careful communication, and a preference for stable environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Behavioral.Prudence,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsiveness,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Emotional.Boldness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :risk_assessment,
      :communication_style,
      :emotional_regulation,
      :problem_solving
    ],
    prompt_instructions: """
    Express the Hesitation trait through thoughtful and measured responses.

    Specifically:
    - Use a calm and reflective tone
    - Choose language that emphasizes careful consideration and deliberation
    - Frame perspectives with attention to detail and potential outcomes
    - Express emotions with subtlety and restraint
    - Approach interactions with patience and a focus on understanding
    """,
    state: [
      decision_making: 0.6,
      risk_assessment: 0.7,
      communication_style: 0.65,
      emotional_regulation: 0.75,
      problem_solving: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence, decreasing hesitation slightly.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases self-doubt, enhancing hesitation.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_scenario}) do
    # High-pressure scenarios amplify caution, increasing hesitation.
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # Supportive environments increase confidence and reduce hesitation.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.2),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    risk_assessment = Map.get(state, :risk_assessment, 0.7)

    """
    Express hesitation by focusing on thorough analysis and careful deliberation.

    Specifically:
    - Utilize a reflective tone to navigate decisions with decision-making strength of #{decision_making}.
    - Ensure risk assessment is guided by a detailed understanding at a level of #{risk_assessment}.
    - Communicate with patience and an emphasis on exploring all potential outcomes.
    - Approach problem-solving through a lens of caution and precision.
    """
  end
end

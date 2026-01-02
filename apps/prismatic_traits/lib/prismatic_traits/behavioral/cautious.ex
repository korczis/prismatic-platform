defmodule PrismaticTraits.Behavioral.Cautious do
  @moduledoc """
  Cautious trait implementation representing a careful and risk-averse approach to situations.

  This trait reflects a tendency toward meticulous planning, risk assessment, and influences decision-making and interpersonal interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage cautious individuals to open up slightly more
      positive: 1.2,
      # Baseline; maintains typical cautious behavior
      neutral: 1.0,
      # Negative interactions heighten the cautious stance, leading to withdrawal
      negative: 0.8,
      # During conflict, cautious trait results in avoidance and heightened alertness
      conflict: 0.7
    },
    decision_context: %{
      # High certainty allows cautious individuals to proceed with confidence
      certainty: 1.3,
      # Uncertainty increases cautiousness, leading to hesitation
      uncertainty: 0.7,
      # High-risk scenarios trigger maximum cautious behavior
      risk_high: 0.6,
      # Low-risk scenarios reduce the cautious tendency slightly
      risk_low: 1.1
    },
    emotional_climate: %{
      # Supportive environments lessen cautious behavior by providing reassurance
      supportive: 1.2,
      # Tense environments increase cautious behavior due to perceived threats
      tense: 0.8,
      # Relaxed environments slightly decrease cautiousness
      relaxed: 1.1,
      # Hostile environments heighten cautiousness to maximum levels
      hostile: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :cautious,
    # Reflects a strong baseline intensity of cautious behavior
    base_strength: 72,
    description: """
    The cautious trait embodies a careful, risk-averse approach to decision-making and interactions.
    It influences behaviors such as thorough planning, detailed risk assessment, and a preference for secure environments.
    This trait affects communication styles by promoting thoughtful, measured responses and avoiding hasty decisions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Patient,
      PrismaticTraits.Emotional.Stable
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Impulsive,
      PrismaticTraits.Cognitive.AdventurousThinking,
      PrismaticTraits.Emotional.Reactive
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :interpersonal_communication,
      :problem_solving,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express the cautious trait with a focus on detail and precision.

    Specifically:
    - Use a measured and deliberate tone
    - Choose words that convey careful consideration and thoughtfulness
    - Frame perspectives from a risk-aware viewpoint
    - Express emotions with restraint and control
    - Approach interactions with a focus on understanding and minimizing risks
    """,
    state: [
      risk_assessment: 0.9,
      decision_making: 0.85,
      interpersonal_communication: 0.75,
      problem_solving: 0.8,
      emotional_regulation: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback encourages cautious individuals to be more open, enhancing confidence in their interactions
    %__MODULE__{
      state
      | interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1),
        emotional_regulation: min(1.0, state.emotional_regulation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encounter_uncertainty}) do
    # Encountering uncertainty heightens cautious behavior as the individual becomes more alert to potential risks
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_risk_scenario}) do
    # High-risk scenarios amplify cautious behavior, leading to more thorough planning and risk assessment
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment helps reduce the intensity of cautious behavior by providing reassurance
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.9)
    decision_making = Map.get(state, :decision_making, 0.85)

    """
    Express cautiousness by focusing on thorough risk evaluation and thoughtful decision-making.

    Specifically:
    - Maintain a deliberate and careful tone
    - Use language that reflects a deep understanding of potential risks
    - Frame discussions around minimizing risks and ensuring stability
    - Carefully weigh pros and cons before making decisions
    - Approach interactions with a focus on building trust and understanding
    """
  end
end

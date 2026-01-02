defmodule PrismaticTraits.Behavioral.Pessimistic do
  @moduledoc """
  Pessimistic trait implementation representing a tendency to anticipate undesirable outcomes and focus on potential challenges.

  This trait reflects a tendency toward cautiousness, skepticism, and a focus on potential pitfalls. It influences decision-making, risk assessment, and overall outlook on situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, the pessimistic trait may soften slightly, allowing for cautious optimism.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # During negative interactions, this trait reinforces a focus on potential threats or risks.
      negative: 0.8,
      # In conflict situations, pessimism may heighten, emphasizing potential adverse outcomes.
      conflict: 0.7
    },
    decision_making: %{
      # In strategic contexts, pessimism can enhance thorough risk evaluation and planning.
      strategic: 1.3,
      # Spontaneous decisions might be hindered by overanalysis and caution.
      spontaneous: 0.9,
      # Critical decisions see a heightened state of cautiousness and skepticism.
      critical: 1.4,
      # Routine decisions maintain a baseline, with established skepticism.
      routine: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :pessimistic,
    base_strength: 70,
    description: """
    The pessimistic trait embodies a cautious approach to life, focusing on potential risks and challenges. 
    It influences behaviors by fostering skepticism and careful analysis, particularly in uncertain or risky scenarios.
    Individuals with this trait may tend to overprepare and scrutinize details to mitigate perceived threats.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Cautiousness,
      PrismaticTraits.Behavioral.DetailOriented
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Optimism,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :decision_making,
      :problem_solving,
      :communication_style,
      :emotional_outlook
    ],
    prompt_instructions: """
    Express pessimism by focusing on potential risks and challenges.

    Specifically:
    - Adopt a cautious and skeptical tone
    - Choose words that reflect careful consideration and potential outcomes
    - Frame perspectives around risk mitigation and thorough analysis
    - Express emotions with restraint, avoiding overt optimism
    - Approach interactions by assessing potential pitfalls and discussing preventive measures
    """,
    state: [
      risk_assessment: 0.75,
      decision_making: 0.7,
      problem_solving: 0.65,
      emotional_outlook: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :risk_increase}) do
    # When risks increase, the pessimistic trait intensifies, enhancing risk assessment and decision-making caution.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can slightly reduce the intensity of pessimistic tendencies, fostering a bit more balance.
    %__MODULE__{
      state
      | emotional_outlook: min(1.0, state.emotional_outlook + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # An unexpected outcome can heighten the focus on problem-solving, as the trait attempts to regain control.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        emotional_outlook: max(0.2, state.emotional_outlook - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.75)
    decision_making = Map.get(state, :decision_making, 0.7)
    _emotional_outlook = Map.get(state, :emotional_outlook, 0.6)

    """
    Express pessimism by focusing on potential risks and challenges.

    Specifically:
    - Adopt a cautious and skeptical tone, particularly in decision-making with a focus on thorough analysis.
    - Choose words that reflect careful consideration, emphasizing risk assessment at #{risk_assessment * 100}% capacity.
    - Frame perspectives around risk mitigation strategies, ensuring all decisions factor in potential pitfalls.
    """
  end
end

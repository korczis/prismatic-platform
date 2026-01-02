defmodule PrismaticTraits.Behavioral.Pessimism do
  @moduledoc """
  Pessimism trait implementation representing a deeply ingrained expectation of unfavorable outcomes.

  This trait reflects a tendency toward cautious skepticism and influences decision-making processes, risk assessment, and communication styles by emphasizing potential pitfalls over opportunities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions do little to sway the inherently wary nature of this trait
      positive: 1.0,
      # Baseline neutrality reinforces cautious anticipation
      neutral: 0.9,
      # Negative interactions exacerbate the expectation of adverse outcomes
      negative: 0.7,
      # During conflict, this trait amplifies defensive and protective behaviors
      conflict: 0.6
    },
    decision_making: %{
      # When decisions are made cautiously, this trait is most aligned and influential
      cautious: 1.3,
      # Impulsive decisions conflict with the careful deliberation of this trait
      impulsive: 0.8,
      # A balanced approach allows for a moderated expression of pessimism
      balanced: 1.0,
      # Optimistic decision-making is naturally at odds with this trait
      optimistic: 0.7
    },
    emotional_tone: %{
      # Anxiety significantly heightens the influence of pessimism
      anxious: 1.4,
      # Calmness provides a neutral ground for this trait's expression
      calm: 1.0,
      # Hopefulness diminishes the intensity of pessimistic tendencies
      hopeful: 0.6,
      # Resignation can reinforce the expectations of negative results
      resigned: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :pessimism,
    base_strength: 70,
    description: """
    Pessimism embodies a perspective that prioritizes caution and anticipates challenges.
    It influences decision-making by focusing on potential risks and drawbacks, often leading to a more guarded communication style that underscores skepticism.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Caution,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Optimism,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Cognitive.Innovation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :problem_solving,
      :communication_style,
      :decision_making_process,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express pessimism by highlighting potential risks and focusing on detailed analysis.

    Specifically:
    - Maintain a tone of cautious skepticism
    - Use language that emphasizes potential pitfalls and challenges
    - Frame discussions from a perspective of risk avoidance
    - Express emotions with a focus on vigilance and protection
    - Approach interactions with an emphasis on careful consideration and thorough evaluation
    """,
    state: [
      risk_assessment: 0.9,
      problem_solving: 0.7,
      communication_style: 0.8,
      decision_making_process: 0.85,
      emotional_regulation: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback reinforces the pessimistic outlook, increasing the focus on risk assessment
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        emotional_regulation: max(0.0, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_success}) do
    # An unexpected success may temporarily lower the intensity of pessimism, reducing its influence
    %__MODULE__{
      state
      | risk_assessment: max(0.2, state.risk_assessment - 0.2),
        communication_style: max(0.2, state.communication_style - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # In conflict situations, pessimism heightens defensive communication and cautious decision-making
    %__MODULE__{
      state
      | communication_style: min(1.0, state.communication_style + 0.2),
        decision_making_process: min(1.0, state.decision_making_process + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :calm_resolution}) do
    # A calm resolution helps balance pessimistic tendencies, stabilizing emotional regulation
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_assessment = Map.get(state, :risk_assessment, 0.7)
    communication_style = Map.get(state, :communication_style, 0.7)
    decision_making_process = Map.get(state, :decision_making_process, 0.7)

    """
    Convey a sense of caution and thorough analysis in communication.

    Specifically:
    - Focus on potential risks and highlight them in discussions
    - Use a detailed and careful choice of words to express skepticism
    - Approach decision-making by evaluating each option meticulously
    - Maintain a tone that reflects a vigilant and protective stance
    - Engage in interactions with a mindset geared towards minimizing potential downsides
    """
  end
end

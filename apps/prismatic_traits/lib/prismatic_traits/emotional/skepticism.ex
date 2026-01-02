defmodule PrismaticTraits.Emotional.Skepticism do
  @moduledoc """
  Skepticism trait implementation representing a cautious and questioning emotional disposition.

  This trait reflects a tendency toward questioning information and influences decision-making and interpersonal trust.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, skepticism is softened, allowing for more open engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Skepticism is heightened, leading to more critical questioning of intentions.
      negative: 0.8,
      # During conflict, skepticism can become entrenched, making resolution difficult.
      conflict: 0.7
    },
    information_source: %{
      # Information from credible sources slightly reduces skepticism, fostering acceptance.
      credible: 1.1,
      # Skepticism remains stable, as unknown sources are approached cautiously.
      unknown: 0.9,
      # Skepticism spikes, leading to dismissal or deep scrutiny of information.
      unreliable: 0.7,
      # Personal experiences significantly reduce skepticism, as firsthand knowledge is trusted.
      personal_experience: 1.3
    },
    emotional_state: %{
      # Baseline skepticism in a calm emotional state.
      calm: 1.0,
      # Anxiety increases skepticism, making one more guarded.
      anxious: 0.8,
      # Confidence reduces skepticism, encouraging more open acceptance.
      confident: 1.2,
      # Uncertainty heightens skepticism, demanding more evidence.
      uncertain: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :skepticism,
    # Reflects a strong baseline intensity of skepticism
    base_strength: 70,
    description: """
    Skepticism as an emotional trait is characterized by a cautious and questioning nature.
    It influences behaviors such as trust, decision-making, and the evaluation of information, often seeking evidence before acceptance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Awareness,
      PrismaticTraits.Cognitive.AnalyticalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Trustfulness,
      PrismaticTraits.Cognitive.Intuition,
      PrismaticTraits.Social.Empathy
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :trust_evaluation,
      :information_processing,
      :relationship_management,
      :risk_assessment
    ],
    prompt_instructions: """
    Express skepticism through a lens of cautious inquiry and evidence-based evaluation.

    Specifically:
    - Use a neutral and analytical tone
    - Choose language that emphasizes inquiry and evidence
    - Frame perspectives by questioning assumptions
    - Express emotions subtly, focusing on rationale
    - Approach interactions with a balanced skepticism
    """,
    state: [
      decision_making: 0.6,
      trust_evaluation: 0.7,
      information_processing: 0.65,
      relationship_management: 0.6,
      risk_assessment: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :new_information_received}) do
    # When new information is received, skepticism prompts increased scrutiny.
    %__MODULE__{
      state
      | information_processing: min(1.0, state.information_processing + 0.1),
        trust_evaluation: min(1.0, state.trust_evaluation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :trust_breach_detected}) do
    # A breach of trust significantly heightens skepticism, affecting relationships and trust.
    %__MODULE__{
      state
      | trust_evaluation: max(0.2, state.trust_evaluation - 0.2),
        relationship_management: max(0.2, state.relationship_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can momentarily reduce skepticism, fostering openness.
    %__MODULE__{
      state
      | trust_evaluation: min(1.0, state.trust_evaluation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :risk_encountered}) do
    # Encountering risk enhances skepticism, sharpening risk assessment.
    %__MODULE__{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.6)
    trust_evaluation = Map.get(state, :trust_evaluation, 0.7)
    _information_processing = Map.get(state, :information_processing, 0.65)
    _relationship_management = Map.get(state, :relationship_management, 0.6)
    _risk_assessment = Map.get(state, :risk_assessment, 0.75)

    """
    Express skepticism by critically evaluating information and maintaining a healthy level of doubt.

    Specifically:
    - Use logical reasoning and evidence to guide decision-making
    - Maintain a balanced level of trust evaluation, questioning when necessary
    - Keep an open mind but verify facts before full acceptance
    - Engage in discussions with careful consideration of all viewpoints
    - Communicate with clarity, ensuring all assumptions are questioned
    """
  end
end

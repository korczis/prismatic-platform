defmodule PrismaticTraits.Behavioral.Skepticism do
  @moduledoc """
  Skepticism trait implementation representing a cautious approach to accepting information.

  This trait reflects a tendency toward critical evaluation and influences decision-making processes, questioning assumptions, and demanding evidence.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions can slightly enhance trust, reducing skepticism.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, skepticism heightens as trust diminishes.
      negative: 0.8,
      # During conflict, skepticism increases significantly, focusing on self-protection.
      conflict: 0.7
    },
    information_source: %{
      # Verified sources slightly reduce skepticism due to established credibility.
      verified: 1.1,
      # Unverified sources maintain baseline skepticism.
      unverified: 0.9,
      # Contradictory information dramatically increases skepticism.
      contradictory: 0.6,
      # Authoritative sources may slightly reduce skepticism, but not entirely eliminate it.
      authoritative: 1.3
    },
    familiarity_level: %{
      # Familiarity with a subject slightly reduces skepticism as trust is established.
      familiar: 1.1,
      # Unfamiliarity increases skepticism as unknowns are more critically evaluated.
      unfamiliar: 0.8,
      # Expertise in a subject can reduce skepticism due to confidence in understanding.
      expert: 1.2,
      # Novices are met with a baseline level of skepticism as their insights are cautiously assessed.
      novice: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :skepticism,
    base_strength: 70,
    description: """
    The Skepticism trait embodies a critical and questioning mindset.
    It influences behaviors such as thorough analysis, doubt in the absence of evidence, and a preference for logical reasoning over emotional persuasion.
    This trait often leads to a communication style that is probing and inquisitive, seeking to uncover underlying truths and validate claims before acceptance.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Cautiousness,
      PrismaticTraits.Cognitive.AnalyticalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Gullibility,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Intuition
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :decision_making,
      :information_evaluation,
      :trust_building,
      :questioning_assumptions
    ],
    prompt_instructions: """
    Express skepticism by maintaining a cautious and questioning approach.

    Specifically:
    - Adopt a formal and analytical tone
    - Use precise and objective language
    - Approach perspectives with caution and require evidence
    - Display emotional restraint, focusing on logic
    - Engage in dialogue by probing for clarity and validation
    """,
    state: [
      critical_thinking: 0.8,
      decision_making: 0.75,
      information_evaluation: 0.85,
      trust_building: 0.6,
      questioning_assumptions: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :receive_verified_information}) do
    # Receiving verified information slightly reduces skepticism, allowing for more trust.
    %__MODULE__{
      state
      | trust_building: min(1.0, state.trust_building + 0.15),
        information_evaluation: min(1.0, state.information_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_unverified_information}) do
    # Unverified information maintains skepticism, not affecting trust or evaluation significantly.
    state
  end

  def handle_event(%__MODULE__{} = state, %{type: :experience_conflict}) do
    # Experiencing conflict heightens skepticism, focusing on self-preservation.
    %__MODULE__{
      state
      | questioning_assumptions: min(1.0, state.questioning_assumptions + 0.2),
        decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engage_in_debate}) do
    # Engaging in debate enhances critical thinking and questioning assumptions.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        questioning_assumptions: min(1.0, state.questioning_assumptions + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    trust_building = Map.get(state, :trust_building, 0.6)

    """
    Emphasize a skeptical approach by focusing on thorough analysis and questioning.

    Specifically:
    - Maintain a tone of inquiry and evaluation
    - Employ factual and logical language
    - Critically assess information before acceptance
    - Limit emotional influences, center on rationality
    - Encourage dialogue that seeks proof and substantiation

    With a critical thinking level of #{critical_thinking} and trust building at #{trust_building}, prioritize evidence-based conclusions.
    """
  end
end

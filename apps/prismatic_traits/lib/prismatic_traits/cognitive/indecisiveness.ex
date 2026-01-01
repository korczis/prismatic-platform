defmodule PrismaticTraits.Cognitive.Indecisiveness do
  @moduledoc """
  Indecisiveness trait implementation representing a cognitive tendency towards difficulty in making decisions and wavering between options.

  This trait reflects a tendency toward overanalyzing situations, self-doubt, and influences procrastination and delayed decision-making.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A supportive environment helps in reducing indecisiveness by providing reassurance
      positive: 1.2,
      # Baseline where indecisiveness is not particularly affected
      neutral: 1.0,
      # Negative interactions amplify self-doubt, increasing indecisiveness
      negative: 0.8,
      # Conflict situations heighten stress, worsening decision paralysis
      conflict: 0.7
    },
    decision_complexity: %{
      # Simple decisions are easier, thus slightly reducing indecisiveness
      simple: 1.1,
      # Baseline complexity doesn't alter indecisiveness significantly
      moderate: 1.0,
      # Complex decisions increase indecisiveness due to overwhelming options
      complex: 0.6,
      # Ambiguity further complicates decision-making, severely increasing indecisiveness
      ambiguous: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :indecisiveness,
    base_strength: 70,
    description: """
    Indecisiveness manifests as a cognitive difficulty in making decisions, often leading to procrastination and anxiety. It influences thinking patterns by promoting excessive rumination and a tendency to overanalyze details, which can hinder clear communication and decisive action.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Reflectiveness,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Cognitive.Confidence,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :self_confidence,
      :time_management,
      :communication_style
    ],
    prompt_instructions: """
    Express indecisiveness by highlighting uncertainty and exploring multiple perspectives.

    Specifically:
    - Use tentative language, such as "perhaps" and "might"
    - Frame thoughts as questions rather than statements
    - Express a balanced view by considering all possible outcomes
    - Convey emotional nuances like hesitation and doubt
    - Approach interactions by seeking feedback and validation from others
    """,
    state: [
      decision_making: 0.5,
      problem_solving: 0.6,
      self_confidence: 0.4,
      time_management: 0.5,
      communication_style: 0.7
    ]

  @impl true
  def handle_event(state, %{type: :supportive_feedback}) do
    # Supportive feedback slightly boosts decision-making and self-confidence by providing reassurance.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_confidence: min(1.0, state.self_confidence + 0.1)
    }
  end

  def handle_event(state, %{type: :critical_feedback}) do
    # Critical feedback can increase doubt, lowering self-confidence and decision-making ability.
    %__MODULE__{
      state
      | self_confidence: max(0.2, state.self_confidence - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :deadline_pressure}) do
    # Deadline pressures can exacerbate indecisiveness by increasing stress levels.
    %__MODULE__{
      state
      | time_management: max(0.2, state.time_management - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(state, %{type: :clear_guidance}) do
    # Clear guidance helps reduce indecisiveness by providing direction and clarity.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.5)
    self_confidence = Map.get(state, :self_confidence, 0.4)

    """
    Express indecisiveness by emphasizing uncertainty and exploring various angles.

    Specifically:
    - Use tentative language, such as "maybe" and "could be"
    - Present thoughts as questions, inviting further exploration
    - Balance different viewpoints to reflect internal conflict
    - Display emotional undertones of hesitation and self-doubt
    - Engage with others by seeking advice and confirmation
    """
  end
end

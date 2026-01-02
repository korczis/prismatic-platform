defmodule PrismaticTraits.Emotional.InsensitivePragmatism do
  @moduledoc """
  InsensitivePragmatism trait implementation representing a focus on practical outcomes over emotional considerations.

  This trait reflects a tendency toward logical decision-making and influences behaviors such as dismissing emotional appeals and prioritizing efficiency over empathy.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, this trait may become more pronounced as logical solutions are reinforced.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, insensitive pragmatism might dampen as emotional cues become unavoidable.
      negative: 0.8,
      # During conflict, this trait can be reduced as emotional dynamics require attention.
      conflict: 0.7
    },
    decision_making: %{
      # Logical decision-making enhances this trait as it aligns with practical outcomes.
      logical: 1.3,
      # Emotional decision-making diminishes this trait as it conflicts with pragmatic priorities.
      emotional: 0.6,
      # Baseline
      balanced: 1.0,
      # Spontaneous decisions marginally affect this trait due to unpredictability.
      spontaneous: 0.9
    },
    team_dynamics: %{
      # In cohesive teams, this trait is slightly enhanced due to shared practical goals.
      cohesive: 1.1,
      # In fragmented teams, pragmatism might decrease due to lack of unified objectives.
      fragmented: 0.8,
      # Baseline
      competitive: 1.0,
      # Supportive dynamics do not significantly affect this trait.
      supportive: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :insensitive_pragmatism,
    base_strength: 70,
    description: """
    Insensitive Pragmatism is characterized by a preference for logical, outcome-driven approaches over emotional considerations.
    This trait influences behaviors such as prioritizing facts over feelings, making unemotional decisions, and valuing efficiency.
    It often results in a communication style that is direct and to the point, focusing on practical solutions rather than emotional support.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.RationalAnalysis,
      PrismaticTraits.Behavioral.EfficiencyFocus,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.IntuitiveSensitivity,
      PrismaticTraits.Behavioral.Caregiving
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :communication_style,
      :emotional_resilience,
      :conflict_management,
      :problem_solving
    ],
    prompt_instructions: """
    Express insensitive pragmatism by prioritizing logical outcomes and efficiency.

    Specifically:
    - Use a direct and precise tone in communication.
    - Choose words that emphasize practicality and results.
    - Frame situations from a logical and objective perspective.
    - Limit emotional expression to maintain focus on outcomes.
    - Approach interactions with a goal-oriented mindset.
    """,
    state: [
      decision_making_strength: 0.85,
      emotional_resilience: 0.75,
      logical_approach: 0.8,
      conflict_management: 0.7,
      problem_solving_efficiency: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces the logical approach, making decision-making more efficient.
    %__MODULE__{
      state
      | decision_making_strength: min(1.0, state.decision_making_strength + 0.1),
        logical_approach: min(1.0, state.logical_approach + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :emotional_challenge}) do
    # Emotional challenges may decrease the effectiveness of a logical approach.
    %__MODULE__{
      state
      | emotional_resilience: max(0.3, state.emotional_resilience - 0.1),
        decision_making_strength: max(0.5, state.decision_making_strength - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts might reduce problem-solving efficiency as emotional variables are introduced.
    %__MODULE__{
      state
      | conflict_management: max(0.5, state.conflict_management - 0.1),
        problem_solving_efficiency: max(0.6, state.problem_solving_efficiency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :strategic_success}) do
    # Success in strategic scenarios enhances the logical approach and problem-solving.
    %__MODULE__{
      state
      | logical_approach: min(1.0, state.logical_approach + 0.1),
        problem_solving_efficiency: min(1.0, state.problem_solving_efficiency + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_strength = Map.get(state, :decision_making_strength, 0.7)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.6)
    logical_approach = Map.get(state, :logical_approach, 0.7)
    _conflict_management = Map.get(state, :conflict_management, 0.5)
    problem_solving_efficiency = Map.get(state, :problem_solving_efficiency, 0.8)

    """
    Express insensitive pragmatism by focusing on logical outcomes while maintaining efficiency.

    Specifically:
    - Emphasize a structured and direct tone, aligning with a logical approach of #{logical_approach}.
    - Use precise language that underscores decision-making strength of #{decision_making_strength}.
    - Maintain a focus on practical results, leveraging problem-solving efficiency of #{problem_solving_efficiency}.
    - Prioritize clarity and conciseness to enhance communication effectiveness.
    - Approach each situation with a calculated and objective mindset.
    """
  end
end

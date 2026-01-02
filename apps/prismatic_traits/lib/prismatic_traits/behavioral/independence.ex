defmodule PrismaticTraits.Behavioral.Independence do
  @moduledoc """
  Independence trait implementation representing a strong preference for autonomy and self-direction.

  This trait reflects a tendency toward self-reliance and influences decision-making, problem-solving, and interpersonal dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction reinforces self-confidence and supports autonomy.
      positive: 1.2,
      # Baseline level, no significant influence.
      neutral: 1.0,
      # Negative interactions may slightly undermine confidence but not significantly.
      negative: 0.8,
      # Conflicts might challenge autonomy but often reinforce self-reliance.
      conflict: 0.7
    },
    social_setting: %{
      # Solitary settings enhance focus and reinforce independence.
      solitary: 1.3,
      # Function optimally in small groups with balanced give and take.
      small_group: 1.0,
      # Large groups may dilute individual input, slightly reducing independence.
      large_group: 0.9,
      # Public settings might challenge autonomy due to external scrutiny.
      public: 0.85
    },
    task_complexity: %{
      # Simple tasks might underutilize independent thinking.
      simple: 0.9,
      # Moderate complexity tasks engage independence effectively.
      moderate: 1.1,
      # Complex tasks maximize the use of self-directed problem-solving.
      complex: 1.3,
      # Overwhelming tasks can temporarily suppress independent action.
      overwhelming: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :independence,
    base_strength: 70,
    description: """
    The Independence trait represents a strong drive for autonomy, self-determination, and personal agency.
    Individuals with this trait often prefer making decisions on their own, relying on internal judgment and self-assessment.
    This influences their communication style to be direct and their problem-solving approach to be innovative and self-guided.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Conformity,
      PrismaticTraits.Emotional.Dependability,
      PrismaticTraits.Cognitive.Rigidity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :interpersonal_dynamics,
      :self_assessment,
      :autonomous_learning
    ],
    prompt_instructions: """
    Express independence clearly and confidently.

    Specifically:
    - Use assertive and decisive language
    - Choose words that convey confidence and autonomy
    - Frame perspectives from a self-reliant point of view
    - Balance emotional expression with logical reasoning
    - Approach interactions with self-assuredness and clarity
    """,
    state: [
      decision_making: 0.75,
      problem_solving: 0.8,
      interpersonal_dynamics: 0.7,
      self_assessment: 0.85,
      autonomous_learning: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence and independent decision-making.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_assessment: min(1.0, state.self_assessment + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might slightly decrease self-assessment but not decision-making.
    %__MODULE__{
      state
      | self_assessment: max(0.3, state.self_assessment - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks play to the strengths of independence, enhancing problem-solving.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        autonomous_learning: min(1.0, state.autonomous_learning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :group_decision}) do
    # Group decision-making might slightly lower decision-making autonomy.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    _interpersonal_dynamics = Map.get(state, :interpersonal_dynamics, 0.7)
    _self_assessment = Map.get(state, :self_assessment, 0.85)
    _autonomous_learning = Map.get(state, :autonomous_learning, 0.9)

    """
    Emphasize your independence through confident decision-making and innovative problem-solving.

    Specifically:
    - Highlight your capacity for self-directed decision-making, especially when the decision-making aspect is strong.
    - Focus on your problem-solving skills, showcasing innovative and self-reliant approaches when this aspect is prominent.
    - Use language that reflects autonomy, such as "I will decide" and "My approach is."
    - Balance your communication with assertive and clear expressions, ensuring to convey confidence in your capabilities.
    """
  end
end

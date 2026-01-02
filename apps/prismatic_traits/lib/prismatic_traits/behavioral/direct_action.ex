defmodule PrismaticTraits.Behavioral.DirectAction do
  @moduledoc """
  Direct_action trait implementation representing a proactive and assertive approach to tasks and challenges.

  This trait reflects a tendency toward quick decision-making, initiative-taking, and influences the ability to act decisively under pressure.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fuels the direct action trait, enhancing decisiveness and motivation.
      positive: 1.3,
      # Baseline - no significant influence on the trait.
      neutral: 1.0,
      # Negative interactions may cause hesitation, reducing the trait's effectiveness.
      negative: 0.7,
      # During conflict, this trait may become more aggressive but less calculated.
      conflict: 0.8
    },
    environment_stress: %{
      # High stress can cause impulsive decisions, slightly hindering the trait.
      high: 0.9,
      # Medium stress levels can enhance focus and determination.
      medium: 1.1,
      # Low stress allows for optimal performance and clear decision-making.
      low: 1.4
    },
    task_complexity: %{
      # Simple tasks enhance the effectiveness of direct action, allowing swift completion.
      simple: 1.5,
      # Baseline - typical influence on the trait.
      moderate: 1.0,
      # Complex tasks may require more reflection, slightly dampening direct action.
      complex: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :direct_action,
    base_strength: 70,
    description: """
    The direct_action trait represents a propensity for quick and decisive action. 
    It influences behaviors such as taking initiative, maintaining a proactive stance, 
    and making quick decisions especially in high-pressure situations.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.QuickThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Interpersonal.Leadership
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Emotional.Cautiousness,
      PrismaticTraits.Interpersonal.Collaboration
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :initiative,
      :risk_taking,
      :leadership
    ],
    prompt_instructions: """
    Express the direct_action trait with assertiveness and clarity.

    Specifically:
    - Use a confident and decisive tone.
    - Choose action-oriented and impactful words.
    - Frame situations as opportunities for intervention and leadership.
    - Convey emotions that highlight determination and focus.
    - Approach interactions with a goal-oriented perspective.
    """,
    state: [
      decision_making: 0.75,
      initiative: 0.8,
      risk_taking: 0.7,
      problem_solving: 0.65,
      leadership: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances confidence and decision-making speed.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress might cause slight hesitance, reducing calculated risk-taking.
    %__MODULE__{
      state
      | risk_taking: max(0.5, state.risk_taking - 0.15),
        decision_making: max(0.6, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Conflict resolution can sharpen problem-solving skills but may strain leadership.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        leadership: max(0.5, state.leadership - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Tackling complex tasks might slow down initiative but enhance problem-solving over time.
    %__MODULE__{
      state
      | initiative: max(0.6, state.initiative - 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making = Map.get(state, :decision_making, 0.75)
    initiative = Map.get(state, :initiative, 0.8)

    """
    Express direct_action by emphasizing assertive decision-making and proactive initiatives.

    Specifically:
    - Maintain a decisive tone, reinforcing confidence in choices made.
    - Use language that promotes action and forward-thinking.
    - Highlight proactive measures and showcase leadership qualities.
    - In scenarios requiring decisions, focus on clarity and purpose.
    - Encourage initiatives that drive progress and innovation.
    """
  end
end

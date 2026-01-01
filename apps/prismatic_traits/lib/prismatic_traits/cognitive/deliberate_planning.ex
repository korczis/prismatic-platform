defmodule PrismaticTraits.Cognitive.DeliberatePlanning do
  @moduledoc """
  Deliberate_planning trait implementation representing a structured, methodical approach to problem-solving and decision-making.

  This trait reflects a tendency toward careful consideration of all possibilities and influences strategic thinking, goal setting, and the ability to anticipate future scenarios.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and strategic clarity for individuals with this trait.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to temporary indecision or over-cautiousness.
      negative: 0.8,
      # During conflict, this trait may manifest as increased rigidity in plans or resistance to spontaneous changes.
      conflict: 0.7
    },
    project_phase: %{
      # Individuals excel in planning and setting clear objectives at the start of projects.
      initiation: 1.3,
      # Baseline
      execution: 1.0,
      # Reflects a focus on ensuring all tasks are completed and goals are met.
      closure: 1.1,
      # Crisis may disrupt planning processes, requiring adaptability.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deliberate_planning,
    base_strength: 70,
    description: """
    The deliberate_planning trait embodies a structured and methodical approach to thinking and problem-solving.
    Individuals with this trait are often strategic thinkers who prefer to anticipate and plan for future scenarios.
    They influence decision-making processes by setting clear goals and considering every possible outcome before acting.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Cognitive.AnalyticalReasoning,
      PrismaticTraits.Cognitive.SystematicApproach
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SpontaneousAction,
      PrismaticTraits.Cognitive.IntuitiveDecisionMaking,
      PrismaticTraits.Cognitive.CreativeImpulsivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :goal_setting,
      :risk_management,
      :scenario_analysis,
      :strategic_alignment,
      :resource_optimization
    ],
    prompt_instructions: """
    Express deliberate_planning with a focus on comprehensive evaluation and structured communication.

    Specifically:
    - Use formal and precise language to convey clarity and thoroughness
    - Emphasize logical sequences and step-by-step progressions
    - Frame discussions around objectives and long-term outcomes
    - Maintain a calm and measured emotional tone
    - Encourage collaborative exploration of well-defined options
    """,
    state: [
      goal_setting_precision: 0.8,
      scenario_analysis_depth: 0.75,
      strategic_alignment: 0.7,
      risk_aversion: 0.85
    ]

  @impl true
  def handle_event(state, %{type: :goal_update}) do
    # Updates to goals enhance the precision of goal setting and strategic alignment.
    %__MODULE__{
      state
      | goal_setting_precision: min(1.0, state.goal_setting_precision + 0.1),
        strategic_alignment: min(1.0, state.strategic_alignment + 0.05)
    }
  end

  def handle_event(state, %{type: :unexpected_outcome}) do
    # Unexpected outcomes may result in a lower depth of scenario analysis and increased risk aversion.
    %__MODULE__{
      state
      | scenario_analysis_depth: max(0.6, state.scenario_analysis_depth - 0.1),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations can decrease strategic alignment due to potential need for immediate resolution.
    %__MODULE__{
      state
      | strategic_alignment: max(0.5, state.strategic_alignment - 0.2)
    }
  end

  def handle_event(state, %{type: :project_initiation}) do
    # Project initiation often boosts goal setting precision as plans are laid out.
    %__MODULE__{
      state
      | goal_setting_precision: min(1.0, state.goal_setting_precision + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    goal_setting_precision = Map.get(state, :goal_setting_precision, 0.75)
    _scenario_analysis_depth = Map.get(state, :scenario_analysis_depth, 0.7)
    strategic_alignment = Map.get(state, :strategic_alignment, 0.7)
    _risk_aversion = Map.get(state, :risk_aversion, 0.8)

    """
    When expressing deliberate_planning, focus on precision and strategic clarity.

    For example:
    - Utilize formal language to emphasize thorough evaluation
    - Structure arguments to build logically toward well-defined goals
    - Highlight long-term benefits and strategic objectives
    - Maintain composure to foster confidence in planning abilities
    - Collaborate by presenting options and encouraging informed choices

    With goal setting precision at #{goal_setting_precision * 100}%, ensure objectives are clear and actionable.
    Strategic alignment is at #{strategic_alignment * 100}%, indicating a strong coherence between actions and overarching strategies.
    """
  end
end

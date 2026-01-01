defmodule PrismaticTraits.Cognitive.DeliberativeThinking do
  @moduledoc """
  Deliberative_thinking trait implementation representing a methodical and reflective cognitive approach.

  This trait reflects a tendency toward careful analysis and thorough consideration and influences decision-making, problem-solving, and response to complex situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage open-minded analysis and enhance cognitive flexibility, boosting the trait's effectiveness.
      positive: 1.2,
      # Baseline state, maintaining the standard level of deliberation.
      neutral: 1.0,
      # Negative interactions can lead to overthinking or indecision, slightly reducing the trait's efficacy.
      negative: 0.8,
      # In conflict situations, there may be a tendency to hesitate or withdraw to reassess, decreasing trait expression.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage the deliberative processes, slightly reducing the trait's impact.
      simple: 0.9,
      # Moderate complexity tasks align well with deliberative thinking, enhancing trait expression.
      moderate: 1.1,
      # Complex tasks are ideal for this trait, significantly increasing its influence on performance.
      complex: 1.3,
      # Ambiguous tasks stimulate in-depth analysis and strategic thinking, maximizing trait utilization.
      ambiguous: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deliberative_thinking,
    base_strength: 72,
    description: """
    The deliberative_thinking trait embodies a deep, analytical approach to processing information and solving problems. 
    Individuals with this trait exhibit a preference for structured analysis, careful consideration of options, and methodical decision-making.
    This trait influences behaviors such as reflective judgment, strategic planning, and a preference for thorough understanding.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ReflectiveJudgment,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.CriticalAnalysis
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.RapidProblemSolving
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :analytical_thinking,
      :strategic_planning,
      :reflective_judgment
    ],
    prompt_instructions: """
    Expressing the deliberative_thinking trait involves a structured, thoughtful approach to communication and problem-solving.

    Specifically:
    - Maintain a measured, reflective tone
    - Use precise, analytical language to convey ideas
    - Frame discussions with a focus on thorough evaluation and analysis
    - Balance emotional expression with logical reasoning
    - Approach interactions with patience and openness to detailed exploration
    """,
    state: [
      analytical_thinking: 0.85,
      strategic_planning: 0.8,
      reflective_judgment: 0.75,
      decision_making: 0.7,
      problem_solving: 0.78
    ]

  @impl true
  def handle_event(state, %{type: :complex_problem}) do
    # Faced with a complex problem, deliberative thinking shines, enhancing analytical and strategic capabilities.
    %__MODULE__{
      state
      | analytical_thinking: min(1.0, state.analytical_thinking + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(state, %{type: :urgent_decision}) do
    # Urgent decisions can cause stress, potentially hindering deliberative processes and decreasing decision-making effectiveness.
    %__MODULE__{
      state
      | decision_making: max(0.5, state.decision_making - 0.15),
        reflective_judgment: max(0.6, state.reflective_judgment - 0.1)
    }
  end

  def handle_event(state, %{type: :collaborative_discussion}) do
    # Collaborative discussions enhance reflective judgment and problem-solving through shared insights and perspectives.
    %__MODULE__{
      state
      | reflective_judgment: min(1.0, state.reflective_judgment + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.05)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks may not fully engage deliberative thinking, leading to a slight decrease in analytical focus.
    %__MODULE__{
      state
      | analytical_thinking: max(0.7, state.analytical_thinking - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    analytical_thinking = Map.get(state, :analytical_thinking, 0.85)
    reflective_judgment = Map.get(state, :reflective_judgment, 0.75)

    """
    Express deliberative_thinking by focusing on comprehensive analysis and methodical exploration.

    Specifically:
    - Examine issues with a high level of analytical rigor, especially if analytical_thinking is strong (#{analytical_thinking})
    - Engage in deep reflective judgment, leveraging insights drawn from diverse sources
    - Approach decision-making with a balance of logic and foresight, particularly when reflective_judgment is high (#{reflective_judgment})
    - Use precise language and a systematic approach in communication
    - Encourage collaborative exploration of ideas, fostering a thoughtful and inclusive environment
    """
  end
end

defmodule PrismaticTraits.Cognitive.AnalyticalReasoning do
  @moduledoc """
  Analytical reasoning trait implementation representing the ability to systematically evaluate and synthesize information.

  This trait reflects a tendency toward logical analysis, structured problem-solving, and influences how individuals approach complex challenges and data interpretation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the focus and depth of analytical reasoning, encouraging deeper insights and exploration.
      positive: 1.2,
      # Baseline level of analytical engagement, typical processing and reasoning.
      neutral: 1.0,
      # In negative interactions, analytical reasoning might be more cautious, with a tendency to question assumptions.
      negative: 0.8,
      # During conflict, the focus might shift to defensive reasoning and justification rather than open exploration.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks may not fully engage analytical reasoning, leading to underutilization of this trait.
      low: 0.9,
      # Moderate complexity tasks are ideal, allowing for thorough yet efficient application of analytical skills.
      moderate: 1.1,
      # High complexity tasks stimulate deeper analysis and critical thinking, maximizing the trait's potential.
      high: 1.3,
      # When overwhelmed, analytical abilities may be hindered by cognitive overload, reducing effectiveness.
      overwhelming: 0.6
    },
    emotional_tone: %{
      # A calm emotional tone supports clarity and objectivity in analysis.
      calm: 1.1,
      # Anxiety can cloud judgment and reduce the precision of analytical reasoning.
      anxious: 0.8,
      # Enthusiasm motivates thorough exploration, leading to innovative analytical insights.
      enthusiastic: 1.2,
      # Indifference may lead to superficial analysis, lacking depth and detail.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_reasoning,
    base_strength: 70,
    description: """
    Analytical reasoning represents the capacity to evaluate information systematically and draw logical conclusions.
    It influences behaviors such as pattern recognition, evidence-based decision-making, and structured communication.
    This trait often manifests in methodical problem-solving and a preference for data-driven discussions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :decision_making,
      :logical_reasoning,
      :structured_communication
    ],
    prompt_instructions: """
    Express analytical reasoning through structured and logical discourse.

    Specifically:
    - Use precise and clear language to convey ideas.
    - Employ a logical tone that is objective and data-focused.
    - Frame discussions with an emphasis on evidence and rationality.
    - Maintain a calm and composed emotional expression to facilitate clear analysis.
    - Approach interactions with openness to new information and alternative viewpoints.
    """,
    state: [
      critical_thinking: 0.8,
      pattern_recognition: 0.75,
      decision_making: 0.7,
      logical_reasoning: 0.85,
      structured_communication: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :complex_problem_solving}) do
    # Complex problem-solving challenges the analytical reasoning trait, enhancing critical thinking and logical reasoning.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.15)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks do not fully utilize the analytical reasoning trait, slightly diminishing its engagement.
    %__MODULE__{
      state
      | pattern_recognition: max(0.5, state.pattern_recognition - 0.1),
        decision_making: max(0.5, state.decision_making - 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_interaction}) do
    # Conflict interactions can cause stress, reducing the clarity and effectiveness of analytical processes.
    %__MODULE__{
      state
      | structured_communication: max(0.6, state.structured_communication - 0.2),
        logical_reasoning: max(0.7, state.logical_reasoning - 0.1)
    }
  end

  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces analytical abilities, boosting confidence in decision-making and communication.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        structured_communication: min(1.0, state.structured_communication + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.75)
    _decision_making = Map.get(state, :decision_making, 0.7)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.85)
    _structured_communication = Map.get(state, :structured_communication, 0.8)

    """
    Engage in analytical reasoning by examining data and ideas critically.

    Specifically:
    - Use precise and logical language, ensuring clarity in communication.
    - Maintain a focus on evidence and structured argumentation.
    - Approach problems with an openness to new insights and methodologies.
    - Keep emotional responses controlled to ensure clear and rational thought processes.
    - Foster an environment where different perspectives are considered to enrich analysis.
    """
  end
end

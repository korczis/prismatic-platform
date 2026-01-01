defmodule PrismaticTraits.Cognitive.RationalAnalysis do
  @moduledoc """
  Rational_analysis trait implementation representing an individual's propensity for logical evaluation and systematic thinking.

  This trait reflects a tendency toward objective decision-making, methodical problem-solving, and influences behaviors such as careful planning and analytical observation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage confidence in analytical thinking, enhancing rational analysis.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause doubt, slightly impairing rational decision processes.
      negative: 0.8,
      # During conflict, rational analysis might be compromised by emotional interference.
      conflict: 0.7
    },
    decision_environment: %{
      # Under pressure, rational analysis is slightly hindered by stress.
      high_pressure: 0.9,
      # In calm settings, rational analysis flourishes with ample time for evaluation.
      low_pressure: 1.1,
      # Ambiguity may challenge the clarity of rational analysis.
      ambiguous: 0.8,
      # Structured environments enhance logical and systematic thinking.
      structured: 1.3
    },
    information_availability: %{
      # An abundance of information supports comprehensive analysis.
      abundant: 1.4,
      # Limited information constrains analytical depth.
      limited: 0.9,
      # Conflicting information might confuse or delay rational conclusions.
      conflicting: 0.7,
      # Clear information aids in precise and accurate rational analysis.
      clear: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :rational_analysis,
    base_strength: 72,
    description: """
    Rational analysis represents a cognitive style oriented toward logical evaluation and structured problem-solving. 
    Individuals with a strong rational analysis trait often approach situations with a focus on facts and objective reasoning, influencing their decision-making and communication to be clear, precise, and systematic.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SystematicPlanning,
      PrismaticTraits.Emotional.EmotionalIntelligence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Emotional.Impulsivity,
      PrismaticTraits.Social.CharismaticLeadership
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :systematic_thinking,
      :decision_making,
      :problem_solving,
      :data_interpretation
    ],
    prompt_instructions: """
    Express rational analysis by employing a structured, objective tone and focusing on factual content.

    Specifically:
    - Use precise and clear language to articulate thoughts
    - Frame discussions around logical structures and frameworks
    - Maintain emotional neutrality, prioritizing objectivity
    - Approach interactions with a methodical and analytical style
    - Explore different angles with a focus on evidence-based conclusions
    """,
    state: [
      logical_reasoning: 0.85,
      systematic_thinking: 0.8,
      decision_making: 0.75,
      problem_solving: 0.7,
      data_interpretation: 0.9
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces confidence in rational analysis, enhancing logical reasoning and problem-solving abilities.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :information_overload}) do
    # Information overload can overwhelm rational processing, decreasing data interpretation and decision-making efficiency.
    %__MODULE__{
      state
      | data_interpretation: max(0.2, state.data_interpretation - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :structured_environment}) do
    # A structured environment supports systematic thinking by providing clarity and order.
    %__MODULE__{
      state
      | systematic_thinking: min(1.0, state.systematic_thinking + 0.15),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.05)
    }
  end

  def handle_event(state, %{type: :ambiguous_situation}) do
    # Ambiguous situations challenge rational analysis, slightly reducing systematic thinking and decision-making.
    %__MODULE__{
      state
      | systematic_thinking: max(0.2, state.systematic_thinking - 0.1),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    logical_reasoning = Map.get(state, :logical_reasoning, 0.85)
    _systematic_thinking = Map.get(state, :systematic_thinking, 0.8)

    """
    Express rational analysis by emphasizing logical reasoning and structured methodologies.

    Specifically:
    - Prioritize clarity and precision in communication
    - Utilize logical frameworks to dissect and understand problems
    - Maintain an objective viewpoint, focusing on facts and evidence
    - Encourage systematic exploration of ideas
    - Balance rational conclusions with available data and logical consistency
    """
  end
end

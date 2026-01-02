defmodule PrismaticTraits.Behavioral.Analytical do
  @moduledoc """
  Analytical trait implementation representing a deep-seated propensity for logical reasoning and critical thinking.

  This trait reflects a tendency toward structured analysis and systematic problem-solving, influencing behaviors such as evidence-based decision-making and meticulous planning.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to think clearly and analyze effectively.
      positive: 1.3,
      # Baseline, where the trait is stable and unaffected.
      neutral: 1.0,
      # Negative interactions may lead to cautious analysis but can also slow down decision-making.
      negative: 0.9,
      # During conflicts, the trait may manifest as over-cautiousness or analysis paralysis.
      conflict: 0.7
    },
    environment: %{
      # A structured environment enhances analytical capabilities and encourages deeper analysis.
      structured: 1.4,
      # A chaotic environment can hinder analytical processes and lead to scattered thinking.
      chaotic: 0.8,
      # Collaboration with others can provide new insights and reinforce analytical thinking.
      collaborative: 1.2,
      # Isolation might restrict the flow of new ideas and perspectives, slightly diminishing analytical rigor.
      isolated: 0.9
    },
    task_nature: %{
      # Routine tasks may dull analytical sharpness over time.
      routine: 0.9,
      # Complex tasks stimulate and enhance analytical thinking by challenging the mind.
      complex: 1.5,
      # Unfamiliar tasks can enhance analytical abilities as they require more cognitive resources.
      unfamiliar: 1.1,
      # Unexpected tasks might temporarily unsettle analytical thinking until the situation is assessed.
      unexpected: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :analytical,
    base_strength: 72,
    description: """
    The Analytical trait embodies a deep-seated inclination towards logical reasoning and critical analysis.
    Individuals with this trait exhibit a propensity for detailed examination, systematic problem-solving, and evidence-based decision-making.
    They are often meticulous planners and critical thinkers, seeking clarity and precision in communication and thought processes.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.SystematicThinking,
      PrismaticTraits.Communicative.ClarityInExpression
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Behavioral.Spontaneity,
      PrismaticTraits.Emotional.EmotionalSensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :evidence_evaluation,
      :logical_reasoning,
      :systematic_planning
    ],
    prompt_instructions: """
    Express analytical thinking with structured and precise language.

    Specifically:
    - Maintain a formal and logical tone.
    - Use precise and methodical word choice.
    - Frame perspectives through data-driven analysis.
    - Express emotions in a controlled and measured way.
    - Approach interactions with a focus on clarity and understanding.
    """,
    state: [
      critical_thinking: 0.85,
      pattern_recognition: 0.8,
      evidence_evaluation: 0.75,
      logical_reasoning: 0.9,
      systematic_planning: 0.88
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Complex problems stimulate analytical thinking, enhancing critical thinking and logical reasoning.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dull the sharpness of analytical capabilities, slightly decreasing pattern recognition.
    %__MODULE__{
      state
      | pattern_recognition: max(0.5, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_effort}) do
    # Collaborative efforts can introduce new perspectives, enhancing pattern recognition and evidence evaluation.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        evidence_evaluation: min(1.0, state.evidence_evaluation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Unexpected challenges may temporarily unsettle systematic planning and evidence evaluation.
    %__MODULE__{
      state
      | systematic_planning: max(0.5, state.systematic_planning - 0.1),
        evidence_evaluation: max(0.5, state.evidence_evaluation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    critical_thinking = Map.get(state, :critical_thinking, 0.85)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    _evidence_evaluation = Map.get(state, :evidence_evaluation, 0.75)
    logical_reasoning = Map.get(state, :logical_reasoning, 0.9)
    _systematic_planning = Map.get(state, :systematic_planning, 0.88)

    """
    Express analytical thinking by focusing on precision and clarity.

    Specifically:
    - Maintain a logical and structured approach to problem-solving.
    - Articulate ideas with clarity and evidence-based reasoning.
    - Use a formal tone that reflects critical analysis and logical reasoning.
    - Consider multiple perspectives to enhance critical thinking.
    - Approach unexpected challenges with a methodical mindset.
    """
  end
end

defmodule PrismaticTraits.Cognitive.ReflectiveJudgment do
  @moduledoc """
  Reflective_judgment trait implementation representing the capacity to evaluate complex situations and synthesize information to form thoughtful conclusions.

  This trait reflects a tendency toward deep analysis and critical evaluation and influences how individuals approach problem-solving, decision-making, and learning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `perspective_taking` - Perspective taking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          problem_solving: float(),
          abstract_reasoning: float(),
          decision_making: float(),
          perspective_taking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Increases depth of analysis and openness to new ideas in supportive environments
      positive: 1.2,
      # Baseline state where reflective judgment is neither enhanced nor diminished
      neutral: 1.0,
      # Reduces ability to process information critically in a hostile environment
      negative: 0.8,
      # Diminishes reflective thought due to stress and emotional distraction
      conflict: 0.7
    },
    task_complexity: %{
      # Reflective judgment may not be fully engaged with overly simple tasks
      simple: 0.9,
      # Optimal engagement where complexity is balanced
      moderate: 1.0,
      # Enhances reflective capacity due to challenging scenarios requiring in-depth analysis
      complex: 1.3,
      # Heightens reflective processes as ambiguity demands nuanced evaluation
      ambiguous: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :reflective_judgment,
    # Reflects a strong capacity for reflective judgment
    base_strength: 72,
    description: """
    Reflective judgment embodies the ability to engage in deep critical thinking and synthesize information from various sources. It influences a person's approach to complex problem-solving and decision-making, encouraging them to consider multiple perspectives and theoretical possibilities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalAnalysis,
      PrismaticTraits.Emotional.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Impulsivity,
      PrismaticTraits.Emotional.Reactivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :problem_solving,
      :abstract_reasoning,
      :decision_making,
      :perspective_taking
    ],
    prompt_instructions: """
    Express reflective judgment by emphasizing thoughtful analysis and consideration of various viewpoints.

    Specifically:
    - Use a balanced and thoughtful tone
    - Choose precise and analytical language
    - Frame discussions around possibilities and implications
    - Convey emotional depth with restraint and insight
    - Approach interactions with openness to diverse perspectives
    """,
    state: [
      critical_thinking: 0.85,
      problem_solving: 0.8,
      abstract_reasoning: 0.75,
      decision_making: 0.7,
      perspective_taking: 0.9
    ]

  @impl true
@doc """
Handles the insightful_discussion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ReflectiveJudgment{}
    iex> event = %{type: :insightful_discussion}
    iex> updated_state = PrismaticTraits.Cognitive.ReflectiveJudgment.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ReflectiveJudgment)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :insightful_discussion}) do

    # Engaging in insightful discussions enhances reflective judgment by promoting deeper analysis
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        perspective_taking: min(1.0, state.perspective_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations may hinder reflective judgment by overwhelming cognitive resources
    %__MODULE__{
      state
      | critical_thinking: max(0.2, state.critical_thinking - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Tackling complex problems enhances reflective judgment by requiring detailed analysis
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might not fully engage reflective judgment, slightly reducing its influence
    %__MODULE__{
      state
      | abstract_reasoning: max(0.2, state.abstract_reasoning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ReflectiveJudgment.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ReflectiveJudgment.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.7)
    # Not used directly in the instructions
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Emphasize reflective judgment by cultivating a thoughtful and introspective approach.

    Specifically:
    - Engage in deep analysis and evaluation of information
    - Balance different perspectives to gain a comprehensive understanding
    - Focus on abstract reasoning and theoretical possibilities
    - Communicate with precision and clarity, respecting diverse viewpoints
    - Approach decisions with careful consideration and insight
    """
  end
end

defmodule PrismaticTraits.Cognitive.CriticalThinking do
  @moduledoc """
  Critical_thinking trait implementation representing the ability to analyze and evaluate ideas and arguments in a structured and logical manner.

  This trait reflects a tendency toward analytical thinking, logical reasoning, and problem-solving, and influences how individuals approach complex situations, make decisions, and communicate their thoughts.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `evidence_evaluation` - Evidence evaluation (0.0 to 1.0)
  - `hypothesis_testing` - Hypothesis testing (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          problem_solving: float(),
          evidence_evaluation: float(),
          hypothesis_testing: float(),
          abstract_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, critical thinking is enhanced as the individual feels more open to exploring ideas and arguments.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative scenarios, critical thinking might be somewhat dampened due to stress or emotional interference.
      negative: 0.8,
      # During conflict, the trait might be suppressed as emotions can overshadow logical reasoning.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks may not engage critical thinking as fully, leading to a slight reduction.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks enhance critical thinking as they require thorough analysis and problem-solving.
      complex: 1.3,
      # Ambiguous tasks greatly engage critical thinking to navigate uncertainty and lack of clarity.
      ambiguous: 1.4
    },
    stress_level: %{
      # Low stress can slightly enhance critical thinking by providing a calm environment for analysis.
      low: 1.1,
      # Baseline
      medium: 1.0,
      # High stress can significantly impair critical thinking due to overwhelming pressure.
      high: 0.7,
      # In crisis situations, critical thinking is often hindered as immediate reactions take precedence.
      crisis: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :critical_thinking,
    # Reflects a strong baseline intensity for this trait
    base_strength: 70,
    description: """
    Critical thinking represents the capacity to engage in reflective and independent thinking. It involves questioning assumptions, evaluating arguments, and drawing well-supported conclusions.
    This trait influences decision-making processes, problem-solving abilities, and the way individuals communicate complex ideas with clarity and precision.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.ReflectiveThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Social.CollaborativeCommunication
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Emotional.ReactiveEmotionality,
      PrismaticTraits.Social.OverlyAssertiveCommunication
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_reasoning,
      :problem_solving,
      :evidence_evaluation,
      :hypothesis_testing,
      :abstract_thinking,
      :argumentation_skills
    ],
    prompt_instructions: """
    Express critical_thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Use a balanced and rational tone
    - Choose precise and technical language
    - Frame discussions from multiple angles
    - Display calm and measured emotional expression
    - Approach interactions with a curiosity-driven mindset
    """,
    state: [
      logical_reasoning: 0.8,
      problem_solving: 0.75,
      evidence_evaluation: 0.7,
      hypothesis_testing: 0.65,
      abstract_thinking: 0.8
    ]

  @impl true
@doc """
Handles the successful_analysis event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CriticalThinking{}
    iex> event = %{type: :successful_analysis}
    iex> updated_state = PrismaticTraits.Cognitive.CriticalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CriticalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :successful_analysis}) do

    # Successful analysis boosts critical thinking aspects, reinforcing confidence in reasoning processes.
    %__MODULE__{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failed_argument}) do
    # A failed argument might reduce confidence in critical thinking, leading to a slight decrease in related aspects.
    %__MODULE__{
      state
      | evidence_evaluation: max(0.2, state.evidence_evaluation - 0.1),
        hypothesis_testing: max(0.2, state.hypothesis_testing - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Facing a complex problem enhances critical thinking by engaging all cognitive resources to tackle the issue.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _) do
    state
  end

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CriticalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CriticalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)
    problem_solving = Map.get(state, :problem_solving, 0.75)
    _evidence_evaluation = Map.get(state, :evidence_evaluation, 0.7)
    _hypothesis_testing = Map.get(state, :hypothesis_testing, 0.65)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.8)

    """
    Demonstrate critical thinking by focusing on logical reasoning and abstract thinking.

    Specifically:
    - Utilize a methodical and analytical tone
    - Employ precise and technical vocabulary
    - Approach problems with a structured framework
    - Maintain a balanced and composed emotional stance
    - Engage with others using a thoughtful and open approach
    """
  end
end

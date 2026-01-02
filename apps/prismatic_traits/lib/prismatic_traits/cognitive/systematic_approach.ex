defmodule PrismaticTraits.Cognitive.SystematicApproach do
  @moduledoc """
  Systematic_approach trait implementation representing a methodical and structured way of thinking and problem-solving.

  This trait reflects a tendency toward organized, analytical processing of information and influences behaviors such as meticulous planning, detail-oriented analysis, and a preference for order and predictability.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `organizational_skill` - Organizational skill (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          problem_solving: float(),
          pattern_recognition: float(),
          organizational_skill: float(),
          decision_making: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce systematic thinking, encouraging thorough exploration of ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause distraction, reducing focus on systematization.
      negative: 0.8,
      # During conflict, systematic thinkers might struggle with emotional responses, affecting their processing.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might not fully engage the systematic approach, reducing its effectiveness.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks enhance systematic processing, allowing thorough analysis and structured problem-solving.
      complex: 1.3,
      # Chaotic environments hinder the ability to apply a systematic approach effectively.
      chaotic: 0.6
    },
    time_pressure: %{
      # Low time pressure allows for a more comprehensive and systematic approach.
      low: 1.1,
      # Baseline
      moderate: 1.0,
      # High time pressure can disrupt the systematic process, leading to potential oversight.
      high: 0.7,
      # Under critical time constraints, the systematic approach may falter due to haste.
      critical: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :systematic_approach,
    base_strength: 70,
    description: """
    The systematic_approach trait embodies a disciplined and methodical mindset, characterized by a commitment to organization and detailed analysis.
    Individuals with this trait are likely to engage in structured planning, aiming to understand and predict outcomes through logical sequencing and pattern recognition.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.PlanningSkill
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :problem_solving,
      :pattern_recognition,
      :organizational_skill,
      :decision_making
    ],
    prompt_instructions: """
    Emphasize the systematic_approach by articulating thoughts with precision and clarity.

    Specifically:
    - Maintain a formal and logical tone
    - Use precise and technical language
    - Frame discussions around logical structures and sequences
    - Express emotions in a controlled and measured manner
    - Approach interactions with a focus on clarity and detail
    """,
    state: [
      critical_thinking: 0.8,
      problem_solving: 0.85,
      pattern_recognition: 0.75,
      organizational_skill: 0.9,
      decision_making: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SystematicApproach{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.SystematicApproach.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SystematicApproach)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces the systematic approach, boosting confidence in decision-making and problem-solving.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :tight_deadline}) do
    # Tight deadlines may disrupt the systematic process, causing a decline in organizational skills and pattern recognition.
    %__MODULE__{
      state
      | organizational_skill: max(0.2, state.organizational_skill - 0.2),
        pattern_recognition: max(0.2, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Complex problems stimulate the systematic approach, enhancing critical thinking and problem-solving.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge the systematic approach, potentially decreasing decision-making efficacy and organizational skill.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.15),
        organizational_skill: max(0.2, state.organizational_skill - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SystematicApproach.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SystematicApproach.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    problem_solving = Map.get(state, :problem_solving, 0.85)

    """
    Highlight the systematic_approach by emphasizing methodical processes and structured reasoning.

    Specifically:
    - Analyze situations with a critical eye, ensuring thorough evaluation
    - Approach problems with a problem-solving mindset, employing logic and strategy
    - Recognize patterns and connections to build comprehensive solutions
    - Organize thoughts and ideas into coherent frameworks for clear communication
    - Maintain consistency and precision in all expressions and interactions
    """
  end
end

defmodule PrismaticTraits.Cognitive.ProblemSolving do
  @moduledoc """
  Problem_solving trait implementation representing an individual's capacity to identify solutions to complex problems through critical thinking and analysis.

  This trait reflects a tendency toward analytical thinking, creativity, and perseverance, and influences decision-making, strategic planning, and adaptive responses to challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `adaptive_decision_making` - Adaptive decision making (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          strategic_planning: float(),
          adaptive_decision_making: float(),
          innovative_thinking: float(),
          logical_analysis: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance this trait by promoting open-mindedness and collaborative problem-solving.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions might hinder cognitive clarity, reducing problem-solving effectiveness.
      negative: 0.8,
      # Conflicts can cause stress, often leading to reduced problem-solving capacity and increased emotional responses.
      conflict: 0.7
    },
    environmental_pressure: %{
      # High-pressure environments might initially inhibit but can sharpen problem-solving under sustained exposure.
      high_pressure: 0.9,
      # Low-pressure environments allow for more creative and expansive thinking, enhancing problem-solving.
      low_pressure: 1.1,
      # Chaotic environments can distract and overwhelm, leading to decreased problem-solving efficiency.
      chaotic: 0.8,
      # Stable environments provide the cognitive space necessary for thorough analysis and effective problem-solving.
      stable: 1.3
    },
    resource_availability: %{
      # Abundant resources enable more thorough exploration of solutions, enhancing problem-solving.
      abundant: 1.4,
      # Limited resources require more strategic thinking, potentially challenging but also honing problem-solving skills.
      limited: 0.9,
      # Scarce resources can significantly inhibit the ability to develop solutions, as options are constrained.
      scarce: 0.7,
      # A balanced resource environment maintains standard problem-solving capabilities.
      balanced: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :problem_solving,
    base_strength: 70,
    description: """
    The problem_solving trait encapsulates the ability to identify, analyze, and resolve challenges through logical reasoning and innovative thinking. It influences an individual's capacity for strategic planning and adaptive decision-making, often resulting in effective and efficient solutions to complex issues.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Inflexibility,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :strategic_planning,
      :adaptive_decision_making,
      :innovative_thinking,
      :logical_analysis,
      :solution_orientation
    ],
    prompt_instructions: """
    Express problem_solving by focusing on strategic and innovative approaches.

    Specifically:
    - Use clear, logical language and structured arguments to convey ideas
    - Incorporate creativity by exploring unconventional solutions
    - Maintain a balanced tone that emphasizes adaptability and resilience
    - Frame challenges as opportunities for growth and learning
    - Engage collaboratively, inviting diverse perspectives and insights
    """,
    state: [
      critical_thinking: 0.8,
      strategic_planning: 0.75,
      adaptive_decision_making: 0.7,
      innovative_thinking: 0.85,
      logical_analysis: 0.8
    ]

  @impl true
@doc """
Handles the problem_resolution event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ProblemSolving{}
    iex> event = %{type: :problem_resolution}
    iex> updated_state = PrismaticTraits.Cognitive.ProblemSolving.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ProblemSolving)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :problem_resolution}) do

    # When a problem is resolved, confidence in problem-solving increases, boosting related aspects.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering an unexpected obstacle may temporarily hinder problem-solving, reducing effectiveness.
    %__MODULE__{
      state
      | adaptive_decision_making: max(0.5, state.adaptive_decision_making - 0.2),
        innovative_thinking: max(0.6, state.innovative_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_brainstorming}) do
    # Engaging in creative brainstorming enhances innovative thinking and problem-solving capabilities.
    %__MODULE__{
      state
      | innovative_thinking: min(1.0, state.innovative_thinking + 0.15),
        logical_analysis: min(1.0, state.logical_analysis + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ProblemSolving.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ProblemSolving.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.8)
    innovative_thinking = Map.get(state, :innovative_thinking, 0.85)

    """
    Embrace problem_solving by leveraging both critical and innovative thinking.

    Specifically:
    - Employ a methodical approach that prioritizes critical analysis
    - Encourage creative exploration to discover novel solutions
    - Balance logical reasoning with imaginative insights
    - Foster a cooperative environment that values diverse inputs
    - Communicate solutions with clarity and confidence
    """
  end
end

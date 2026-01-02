defmodule PrismaticTraits.Cognitive.AbstractReasoning do
  @moduledoc """
  Abstract reasoning trait implementation representing the ability to think about complex concepts and discern patterns.

  This trait reflects a tendency toward analytical thinking, conceptualization, and influences decision-making and problem-solving strategies.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `theoretical_analysis` - Theoretical analysis (0.0 to 1.0)
  - `conceptual_frameworks` - Conceptual frameworks (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `innovative_problem_solving` - Innovative problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          pattern_recognition: float(),
          theoretical_analysis: float(),
          conceptual_frameworks: float(),
          strategic_planning: float(),
          innovative_problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the ability to think abstractly due to increased confidence and encouragement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder complex thinking as they introduce stress and doubt.
      negative: 0.8,
      # During conflict, abstract reasoning may be compromised due to heightened emotional responses.
      conflict: 0.7
    },
    complexity_level: %{
      # Simple scenarios might not fully engage abstract reasoning capabilities.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex scenarios stimulate abstract reasoning, promoting deeper engagement with the material.
      complex: 1.3,
      # Chaotic environments can overwhelm and reduce abstract reasoning effectiveness.
      chaotic: 0.6
    },
    task_nature: %{
      # Routine tasks may not require robust abstract reasoning, potentially leading to underutilization.
      routine: 0.8,
      # Exploratory tasks enhance abstract reasoning by encouraging novel connections and ideas.
      exploratory: 1.4,
      # Analytical tasks naturally complement abstract reasoning, fostering critical thinking.
      analytical: 1.3,
      # Creative tasks engage abstract reasoning by allowing freedom to explore concepts and ideas.
      creative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :abstract_reasoning,
    base_strength: 75,
    description: """
    Abstract reasoning involves the ability to process and manipulate complex information and ideas, transcending concrete details to focus on patterns and underlying principles.
    It influences behaviors such as strategic planning, innovative problem-solving, and the ability to conceptualize scenarios beyond immediate realities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.FlexibleThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.LiteralInterpretation,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :pattern_recognition,
      :theoretical_analysis,
      :conceptual_frameworks,
      :strategic_planning,
      :innovative_problem_solving
    ],
    prompt_instructions: """
    Express abstract reasoning by delving into complex concepts and identifying overarching patterns.

    Specifically:
    - Use a thoughtful and reflective tone
    - Choose language that emphasizes interconnectedness and theory
    - Approach topics from a broad perspective, considering various angles
    - Balance emotional expression with rational analysis
    - Engage in interactions by exploring diverse viewpoints and solutions
    """,
    state: [
      pattern_recognition: 0.8,
      theoretical_analysis: 0.75,
      conceptual_frameworks: 0.7,
      strategic_planning: 0.85,
      innovative_problem_solving: 0.82
    ]

  @impl true
@doc """
Handles the complex_scenario event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AbstractReasoning{}
    iex> event = %{type: :complex_scenario}
    iex> updated_state = PrismaticTraits.Cognitive.AbstractReasoning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AbstractReasoning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_scenario}) do

    # Encountering a complex scenario enhances the need for abstract reasoning, increasing proficiency in related areas.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        theoretical_analysis: min(1.0, state.theoretical_analysis + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks do not require extensive abstract reasoning, leading to a decrease in activation of these cognitive processes.
    %__MODULE__{
      state
      | conceptual_frameworks: max(0.5, state.conceptual_frameworks - 0.1),
        strategic_planning: max(0.5, state.strategic_planning - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Creative challenges stimulate abstract reasoning by requiring innovative solutions and pattern recognition.
    %__MODULE__{
      state
      | innovative_problem_solving: min(1.0, state.innovative_problem_solving + 0.2),
        conceptual_frameworks: min(1.0, state.conceptual_frameworks + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AbstractReasoning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AbstractReasoning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    pattern_recognition = Map.get(state, :pattern_recognition, 0.8)
    theoretical_analysis = Map.get(state, :theoretical_analysis, 0.75)

    """
    Express abstract reasoning by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, enhancing pattern recognition with a current level of #{pattern_recognition}
    - Identify underlying patterns and connections with emphasis on theoretical analysis, currently at #{theoretical_analysis}
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

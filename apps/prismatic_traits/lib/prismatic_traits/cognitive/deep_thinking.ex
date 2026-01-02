defmodule PrismaticTraits.Cognitive.DeepThinking do
  @moduledoc """
  Deep_thinking trait implementation representing a profound and introspective cognitive approach.

  This trait reflects a tendency toward analytical reflection and influences problem-solving, decision-making, and communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `analytical_depth` - Analytical depth (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `conceptual_understanding` - Conceptual understanding (0.0 to 1.0)
  - `reflective_judgment` - Reflective judgment (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          analytical_depth: float(),
          pattern_recognition: float(),
          conceptual_understanding: float(),
          reflective_judgment: float(),
          strategic_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage deeper exploration and confidence in ideas
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions lead to self-doubt, reducing cognitive exploration
      negative: 0.8,
      # Conflict triggers defensive thinking, narrowing focus
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks may not engage deep thinking fully
      simple: 0.9,
      # Moderate complexity stimulates engagement and analysis
      moderate: 1.1,
      # High complexity tasks fully activate deep thinking
      complex: 1.3
    },
    environmental_stimuli: %{
      # Quiet environments enhance concentration and depth of thought
      quiet: 1.2,
      # Baseline
      moderate: 1.0,
      # Noisy environments disrupt focus and reduce analytical depth
      noisy: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deep_thinking,
    # Reflects a strong baseline intensity for deep thinking
    base_strength: 70,
    description: """
    Deep thinking embodies an analytical and reflective approach to processing information and solving problems.
    It influences behaviors such as thorough analysis, pattern recognition, and a preference for complex problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.StrategicPlanning,
      PrismaticTraits.Cognitive.IntrospectiveAnalysis
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.SurfaceThinking,
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DistractedFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :analytical_depth,
      :pattern_recognition,
      :conceptual_understanding,
      :reflective_judgment,
      :strategic_planning,
      :problem_solving
    ],
    prompt_instructions: """
    Express deep thinking by delving into abstract concepts and uncovering hidden patterns.

    Specifically:
    - Maintain an analytical and thoughtful tone
    - Use precise and complex language to articulate ideas
    - Frame discussions around broad, theoretical perspectives
    - Express emotions subtly, focusing on intellectual depth
    - Engage with others by exploring ideas collaboratively
    """,
    state: [
      analytical_depth: 0.75,
      pattern_recognition: 0.7,
      conceptual_understanding: 0.8,
      reflective_judgment: 0.65,
      strategic_planning: 0.6
    ]

  @impl true
@doc """
Handles the complex_problem_encountered event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DeepThinking{}
    iex> event = %{type: :complex_problem_encountered}
    iex> updated_state = PrismaticTraits.Cognitive.DeepThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DeepThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem_encountered}) do

    # Encountering a complex problem stimulates deep thinking, enhancing analytical depth and pattern recognition.
    %__MODULE__{
      state
      | analytical_depth: min(1.0, state.analytical_depth + 0.15),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distraction}) do
    # A distraction hinders deep thinking, reducing both conceptual understanding and strategic planning.
    %__MODULE__{
      state
      | conceptual_understanding: max(0.2, state.conceptual_understanding - 0.2),
        strategic_planning: max(0.2, state.strategic_planning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_collaboration}) do
    # Positive collaboration inspires reflective judgment and enhances conceptual understanding.
    %__MODULE__{
      state
      | reflective_judgment: min(1.0, state.reflective_judgment + 0.1),
        conceptual_understanding: min(1.0, state.conceptual_understanding + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can impede strategic planning, decreasing the effectiveness of deep thinking.
    %__MODULE__{
      state
      | strategic_planning: max(0.2, state.strategic_planning - 0.2),
        analytical_depth: max(0.2, state.analytical_depth - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DeepThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DeepThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    analytical_depth = Map.get(state, :analytical_depth, 0.7)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.6)

    """
    Express deep thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

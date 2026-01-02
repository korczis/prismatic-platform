defmodule PrismaticTraits.Cognitive.AnalyticalProcessing do
  @moduledoc """
  Analytical processing trait implementation representing a methodical and logical approach to problem-solving.

  This trait reflects a tendency toward structured thinking, pattern recognition, and influences decision-making processes and the ability to dissect complex information.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          pattern_recognition: float(),
          logical_reasoning: float(),
          decision_making: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction enhances analytical clarity and precision.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may introduce emotional bias, slightly clouding judgment.
      negative: 0.8,
      # During conflict, this trait may struggle with emotional interference, reducing efficiency.
      conflict: 0.7
    },
    task_complexity: %{
      # Baseline
      simple: 1.0,
      # Moderate complexity engages the trait, improving focus and methodical processing.
      moderate: 1.1,
      # Complex tasks stimulate deep analytical thinking and pattern recognition.
      complex: 1.3,
      # Chaotic environments overwhelm the trait, leading to reduced performance.
      chaotic: 0.6
    },
    time_pressure: %{
      # Baseline
      low: 1.0,
      # Moderate pressure can slightly enhance focus but may introduce stress.
      moderate: 0.9,
      # High pressure diminishes analytical capacity due to stress and urgency.
      high: 0.7,
      # Extreme pressure severely hampers analytical processing, inducing errors.
      extreme: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_processing,
    base_strength: 72,
    description: """
    Analytical processing represents a structured, logical approach to evaluating information and solving problems.
    It influences behaviors such as critical thinking, systematic analysis, and effective decision-making.
    Individuals with this trait excel in environments that require pattern recognition and logical reasoning.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SystematicProcessing
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.IntuitiveFeeling,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.ImpulsiveAction
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :logical_reasoning,
      :decision_making,
      :problem_solving
    ],
    prompt_instructions: """
    Express analytical processing by maintaining a precise and structured approach in thought and communication.

    Specifically:
    - Use formal, precise language focusing on clarity and logic.
    - Structure arguments with clear premises and conclusions.
    - Approach problems with an objective, fact-based mindset.
    - Minimize emotional language, emphasizing rational analysis.
    - Engage in interactions with a calm, methodical demeanor.
    """,
    state: [
      critical_thinking: 0.8,
      pattern_recognition: 0.75,
      logical_reasoning: 0.85,
      decision_making: 0.7,
      problem_solving: 0.8
    ]

  @impl true
@doc """
Handles the complex_problem_encountered event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalProcessing{}
    iex> event = %{type: :complex_problem_encountered}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalProcessing.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalProcessing)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_problem_encountered}) do

    # Encountering a complex problem enhances pattern recognition and logical reasoning as the trait is stimulated.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.10),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_pressure_situation}) do
    # High pressure situations lead to a decrease in decision-making efficiency due to stress.
    %__MODULE__{
      state
      | decision_making: max(0.2, state.decision_making - 0.20),
        problem_solving: max(0.2, state.problem_solving - 0.10)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback_received}) do
    # Receiving positive feedback boosts confidence, thus enhancing critical thinking.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.10)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :distracting_environment}) do
    # A distracting environment reduces the ability for logical reasoning and pattern recognition.
    %__MODULE__{
      state
      | logical_reasoning: max(0.3, state.logical_reasoning - 0.15),
        pattern_recognition: max(0.3, state.pattern_recognition - 0.10)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalProcessing.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalProcessing.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.7)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    _logical_reasoning = Map.get(state, :logical_reasoning, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express analytical processing by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives with a critical thinking score of #{critical_thinking}.
    - Identify underlying patterns and connections, leveraging a pattern recognition score of #{pattern_recognition}.
    - Consider theoretical possibilities beyond concrete examples.
    - Enhance decision-making clarity, guided by a decision-making score of #{decision_making}.
    - Communicate ideas with clarity and nuance while maintaining logical coherence.
    """
  end
end

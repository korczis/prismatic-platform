defmodule PrismaticTraits.Cognitive.AnalyticalMind do
  @moduledoc """
  AnalyticalMind trait implementation representing a strong propensity for logical reasoning and critical evaluation.

  This trait reflects a tendency toward dissecting complex problems, identifying patterns, and influences methodical problem-solving and decision-making processes.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `systematic_analysis` - Systematic analysis (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          pattern_recognition: float(),
          logical_reasoning: float(),
          problem_solving: float(),
          systematic_analysis: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and analytical clarity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause distraction, reducing analytical focus.
      negative: 0.8,
      # During conflict, analytical processes might be disrupted, leading to scattered thinking.
      conflict: 0.7
    },
    task_complexity: %{
      # High complexity tasks invigorate analytical thinking, enhancing focus.
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Low complexity may not fully engage analytical capabilities.
      low: 0.9,
      # Trivial tasks can lead to reduced engagement and analytical interest.
      trivial: 0.7
    },
    emotional_tone: %{
      # A calm environment facilitates deep analytical processes.
      calm: 1.2,
      # Tension can hinder analytical clarity and precision.
      tense: 0.9,
      # Chaos significantly disrupts analytical flow and concentration.
      chaotic: 0.6,
      # A focused atmosphere amplifies analytical capabilities.
      focused: 1.4
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_mind,
    # Reflects a strong baseline intensity for analytical processing
    base_strength: 70,
    description: """
    The AnalyticalMind trait represents a deep-seated inclination towards logical reasoning, critical thinking, and systematic problem-solving.
    Individuals with this trait excel in dissecting complex issues, identifying underlying patterns, and deriving solutions through structured analysis.
    This trait influences behaviors such as meticulous planning, thorough research, and clear, coherent communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Personality.Curiousity,
      PrismaticTraits.Cognitive.AbstractThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Personality.Spontaneity,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Impulsiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :logical_reasoning,
      :problem_solving,
      :systematic_analysis
    ],
    prompt_instructions: """
    The AnalyticalMind trait should be expressed through clarity and structured argumentation.

    Specifically:
    - Adopt a precise and logical tone in all discourse.
    - Use language that reflects careful consideration and depth of thought.
    - Approach situations from a balanced, objective perspective.
    - Express emotions with restraint, focusing on rationality over impulse.
    - Engage with others through reasoned dialogue and open-ended questioning.
    """,
    state: [
      critical_thinking: 0.8,
      pattern_recognition: 0.75,
      logical_reasoning: 0.8,
      problem_solving: 0.85,
      systematic_analysis: 0.9
    ]

  @impl true
@doc """
Handles the complex_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalMind{}
    iex> event = %{type: :complex_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalMind.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalMind)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do

    # Encountering a complex challenge enhances analytical engagement and focus.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can decrease engagement, slightly reducing analytical precision.
    %__MODULE__{
      state
      | logical_reasoning: max(0.5, state.logical_reasoning - 0.1),
        systematic_analysis: max(0.6, state.systematic_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress can disrupt logical reasoning and systematic analysis.
    %__MODULE__{
      state
      | logical_reasoning: max(0.4, state.logical_reasoning - 0.2),
        systematic_analysis: max(0.5, state.systematic_analysis - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :inspiring_lecture}) do
    # Exposure to inspiring content can boost pattern recognition and critical thinking.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        critical_thinking: min(1.0, state.critical_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalMind.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalMind.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.8)

    """
    Express analytical_mind by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

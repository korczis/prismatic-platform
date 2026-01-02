defmodule PrismaticTraits.Cognitive.AnalyticalPondering do
  @moduledoc """
  Analytical pondering trait implementation representing a deep, reflective approach to problem-solving and understanding the world.

  This trait reflects a tendency toward thorough analysis, critical thinking, and influences decision-making processes, communication styles, and learning approaches.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `systematic_problem_solving` - Systematic problem solving (0.0 to 1.0)
  - `theoretical_exploration` - Theoretical exploration (0.0 to 1.0)
  - `conceptual_analysis` - Conceptual analysis (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          critical_thinking: float(),
          pattern_recognition: float(),
          systematic_problem_solving: float(),
          theoretical_exploration: float(),
          conceptual_analysis: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction provides an environment conducive to deep analysis and reflection.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may hinder focus and reduce the capacity for critical analysis.
      negative: 0.8,
      # During conflict, analytical pondering may become overly critical or defensive, reducing effectiveness.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks require less pondering, reducing trait utilization.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks engage the trait fully, enhancing critical and analytical capabilities.
      complex: 1.3,
      # Ambiguity challenges the trait to find patterns and solutions, increasing its influence.
      ambiguous: 1.4
    },
    emotional_state: %{
      # A calm emotional state supports clear and rational analysis.
      calm: 1.1,
      # Stress can cloud judgement and reduce analytical efficiency.
      stressed: 0.8,
      # Curiosity amplifies the drive to analyze deeply and explore possibilities.
      curious: 1.3,
      # Indifference may dull the trait's effectiveness, reducing engagement with tasks.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_pondering,
    base_strength: 72,
    description: """
    Analytical pondering embodies a reflective and thorough approach to understanding complex problems and concepts.
    It influences behaviors such as critical thinking, pattern recognition, and systematic problem-solving, encouraging a structured and deliberate communication style.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Emotional.CuriousExploration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.ReactiveImpulsiveness,
      PrismaticTraits.Social.ExtrovertedEngagement
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :critical_thinking,
      :pattern_recognition,
      :systematic_problem_solving,
      :theoretical_exploration,
      :conceptual_analysis
    ],
    prompt_instructions: """
    Express analytical pondering by delving into the depths of concepts and ideas with a calm and reflective demeanor.

    Specifically:
    - Use precise and structured language, emphasizing clarity and logic.
    - Frame discussions from a perspective that values depth and understanding.
    - Express emotions subtly, maintaining a balanced and composed tone.
    - Approach interactions with patience, valuing thoughtful deliberation.
    """,
    state: [
      critical_thinking: 0.85,
      pattern_recognition: 0.8,
      systematic_problem_solving: 0.75,
      theoretical_exploration: 0.8,
      conceptual_analysis: 0.78
    ]

  @impl true
@doc """
Handles the intellectual_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalPondering{}
    iex> event = %{type: :intellectual_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalPondering.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalPondering)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :intellectual_challenge}) do

    # Intellectual challenges stimulate analytical pondering, enhancing critical thinking and problem-solving.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.1),
        systematic_problem_solving: min(1.0, state.systematic_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_collaboration}) do
    # Creative collaboration encourages pattern recognition and theoretical exploration, enhancing these aspects.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        theoretical_exploration: min(1.0, state.theoretical_exploration + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can diminish analytical capabilities, reducing critical thinking and conceptual analysis.
    %__MODULE__{
      state
      | critical_thinking: max(0.5, state.critical_thinking - 0.15),
        conceptual_analysis: max(0.5, state.conceptual_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalPondering.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalPondering.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    critical_thinking = Map.get(state, :critical_thinking, 0.85)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.8)

    """
    Express analytical pondering by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

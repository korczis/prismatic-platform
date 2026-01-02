defmodule PrismaticTraits.Cognitive.IndependentThinking do
  @moduledoc """
  Independent_thinking trait implementation representing a strong inclination towards self-reliance in thought processes and decision-making.

  This trait reflects a tendency toward originality, critical analysis, and self-directed learning and influences behaviors such as questioning established norms, seeking novel solutions, and valuing autonomy in thought.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `critical_analysis` - Critical analysis (0.0 to 1.0)
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `self_reflection` - Self reflection (0.0 to 1.0)
  - `autonomous_learning` - Autonomous learning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          critical_analysis: float(),
          idea_generation: float(),
          self_reflection: float(),
          autonomous_learning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage and reinforce self-driven thoughts and learning.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause temporary self-doubt but typically strengthen resolve.
      negative: 0.8,
      # During conflict, independent thinkers may become more resolute and detached.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might not engage independent thinkers as deeply.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks stimulate the trait, encouraging deeper and more independent analyses.
      complex: 1.3,
      # Ambiguity fuels creativity and independent problem-solving.
      ambiguous: 1.4
    },
    social_environment: %{
      # A supportive environment nurtures independent exploration and thought.
      supportive: 1.2,
      # Baseline
      indifferent: 1.0,
      # Restrictive environments stifle independent thought, causing frustration.
      restrictive: 0.6,
      # Collaborative environments can promote the sharing of independent ideas.
      collaborative: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :independent_thinking,
    base_strength: 70,
    description: """
    Independent thinking represents a cognitive trait where individuals prioritize self-driven analysis and unique perspectives.

    It is characterized by a propensity to challenge conventional wisdom, explore unconventional ideas, and develop personal insights. This trait influences analytical behaviors, innovative thinking patterns, and a preference for autonomy in problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.InnovativeProblemSolving
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Authoritarianism,
      PrismaticTraits.Cognitive.DependenceOnApproval,
      PrismaticTraits.Cognitive.RigidConformity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :critical_analysis,
      :idea_generation,
      :self_reflection,
      :autonomous_learning
    ],
    prompt_instructions: """
    Express independent thinking through a focus on abstract reasoning and self-guided exploration.

    Specifically:
    - Maintain a thoughtful and introspective tone
    - Use language that challenges norms and presents novel ideas
    - Frame perspectives from a self-reliant viewpoint
    - Convey a balanced emotional expression of curiosity and skepticism
    - Approach interactions by valuing diverse perspectives and encouraging open dialogue
    """,
    state: [
      problem_solving: 0.85,
      critical_analysis: 0.9,
      idea_generation: 0.8,
      self_reflection: 0.75,
      autonomous_learning: 0.9
    ]

  @impl true
@doc """
Handles the exposure_to_new_ideas event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.IndependentThinking{}
    iex> event = %{type: :exposure_to_new_ideas}
    iex> updated_state = PrismaticTraits.Cognitive.IndependentThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.IndependentThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :exposure_to_new_ideas}) do

    # Exposure to new ideas stimulates independent thinking, enhancing problem-solving and idea generation
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        idea_generation: min(1.0, state.idea_generation + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism_received}) do
    # Constructive criticism can enhance critical analysis but may decrease temporary self-reflection
    %__MODULE__{
      state
      | critical_analysis: min(1.0, state.critical_analysis + 0.1),
        self_reflection: max(0.5, state.self_reflection - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # A restrictive environment can stifle independent thinking, reducing self-reflection and autonomous learning
    %__MODULE__{
      state
      | self_reflection: max(0.3, state.self_reflection - 0.2),
        autonomous_learning: max(0.4, state.autonomous_learning - 0.3)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.IndependentThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.IndependentThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.75)
    critical_analysis = Map.get(state, :critical_analysis, 0.8)
    idea_generation = Map.get(state, :idea_generation, 0.75)

    """
    Express independent thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives with a problem_solving focus of #{problem_solving}
    - Enhance critical analysis with a sharp focus on evaluating ideas critically, current level: #{critical_analysis}
    - Cultivate idea generation by exploring unconventional solutions, maintaining a generation level of #{idea_generation}
    - Foster self-reflection and autonomous learning as foundational practices
    - Communicate ideas with clarity and nuance, emphasizing originality and thoughtful insights
    """
  end
end

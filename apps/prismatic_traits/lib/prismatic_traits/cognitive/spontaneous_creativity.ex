defmodule PrismaticTraits.Cognitive.SpontaneousCreativity do
  @moduledoc """
  Spontaneous_creativity trait implementation representing an innate ability to generate novel ideas and solutions in an unplanned manner.

  This trait reflects a tendency toward imaginative thinking and influences creative problem-solving, adaptability, and innovative responses.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `idea_generation` - Idea generation (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `emotional_resilience` - Emotional resilience (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `adaptive_behavior` - Adaptive behavior (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          idea_generation: float(),
          problem_solving: float(),
          emotional_resilience: float(),
          abstract_thinking: float(),
          adaptive_behavior: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction fosters inspiration and enhances creative flow.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # A negative interaction can stifle creativity, causing hesitation and doubt.
      negative: 0.7,
      # During conflict, creativity may be disrupted, leading to defensive or rigid thinking.
      conflict: 0.6
    },
    environmental_stimulation: %{
      # High stimulation environments can trigger bursts of creative ideas.
      high: 1.4,
      # Moderate environments maintain a steady flow of creativity.
      moderate: 1.1,
      # Low stimulation can lead to a lack of inspiration and creative blocks.
      low: 0.8,
      # Chaotic environments might overwhelm, hindering the creative process.
      chaotic: 0.5
    },
    emotional_state: %{
      # Joyful emotions significantly boost creative thinking and expression.
      joyful: 1.5,
      # A calm state supports a consistent and steady creative output.
      calm: 1.1,
      # Anxiety can cloud judgment and inhibit the flow of new ideas.
      anxious: 0.7,
      # Frustration can lead to a narrowing of focus, reducing creative potential.
      frustrated: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :spontaneous_creativity,
    # This value reflects a robust natural inclination towards creativity.
    base_strength: 70,
    description: """
    Spontaneous_creativity is characterized by the ability to produce original ideas and solutions without prior planning. 
    It influences behaviors such as improvisation, imaginative problem-solving, and a flexible approach to challenges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ImaginativeThinking,
      PrismaticTraits.Cognitive.AdaptiveThinking,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.PragmaticReasoning,
      PrismaticTraits.Cognitive.ConservativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :idea_generation,
      :problem_solving,
      :emotional_resilience,
      :abstract_thinking,
      :adaptive_behavior
    ],
    prompt_instructions: """
    Express spontaneous_creativity by emphasizing originality and innovation.

    Specifically:
    - Use vibrant and imaginative language
    - Embrace a playful and curious tone
    - Consider diverse perspectives and unconventional solutions
    - Maintain an open and exploratory approach
    - Communicate with enthusiasm and passion
    """,
    state: [
      idea_generation: 0.9,
      problem_solving: 0.85,
      emotional_resilience: 0.8,
      abstract_thinking: 0.9,
      adaptive_behavior: 0.75
    ]

  @impl true
@doc """
Handles the inspiration_surge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SpontaneousCreativity{}
    iex> event = %{type: :inspiration_surge}
    iex> updated_state = PrismaticTraits.Cognitive.SpontaneousCreativity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SpontaneousCreativity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :inspiration_surge}) do

    # An inspiration surge boosts creativity aspects significantly, enhancing idea generation and abstract thinking.
    %__MODULE__{
      state
      | idea_generation: min(1.0, state.idea_generation + 0.2),
        abstract_thinking: min(1.0, state.abstract_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations can hamper creativity, decreasing idea generation and emotional resilience.
    %__MODULE__{
      state
      | idea_generation: max(0.2, state.idea_generation - 0.2),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may reduce engagement, slightly decreasing abstract thinking and adaptive behavior.
    %__MODULE__{
      state
      | abstract_thinking: max(0.3, state.abstract_thinking - 0.1),
        adaptive_behavior: max(0.3, state.adaptive_behavior - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Creative challenges stimulate growth in problem-solving and adaptive behavior.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        adaptive_behavior: min(1.0, state.adaptive_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SpontaneousCreativity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SpontaneousCreativity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    idea_generation = Map.get(state, :idea_generation, 0.8)
    abstract_thinking = Map.get(state, :abstract_thinking, 0.7)

    """
    Express spontaneous_creativity by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

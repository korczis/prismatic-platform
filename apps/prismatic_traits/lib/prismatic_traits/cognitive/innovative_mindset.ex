defmodule PrismaticTraits.Cognitive.InnovativeMindset do
  @moduledoc """
  Innovative_mindset trait implementation representing a deep-seated capacity for creative thinking and novel problem-solving.

  This trait reflects a tendency toward abstract thinking, pattern recognition, and influences one's ability to ideate, adapt, and innovate in various scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_ideation` - Creative ideation (0.0 to 1.0)
  - `adaptive_thinking` - Adaptive thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_ideation: float(),
          adaptive_thinking: float(),
          pattern_recognition: float(),
          problem_solving: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster creativity and openness to new ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negativity may stifle creativity and limit openness to novel ideas.
      negative: 0.8,
      # Conflict can hinder innovative thought by causing stress and distraction.
      conflict: 0.7
    },
    environment: %{
      # Environments rich with stimuli enhance innovative thinking.
      stimulating: 1.3,
      # Routine settings offer no particular advantage or disadvantage.
      routine: 1.0,
      # Restrictive environments suppress creativity and innovation.
      restrictive: 0.6,
      # Collaborative settings foster idea exchange and innovation.
      collaborative: 1.4
    },
    task_type: %{
      # Complex tasks engage deeper cognitive resources, enhancing innovation.
      complex: 1.5,
      # Simple tasks may not engage this trait as fully.
      simple: 0.9,
      # Ambiguity can spark creative problem-solving and innovation.
      ambiguous: 1.3,
      # Routine tasks may lead to cognitive stagnation if not varied.
      routine: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :innovative_mindset,
    base_strength: 70,
    description: """
    The innovative_mindset trait embodies a rich capacity for creativity and original thinking. Individuals with this trait excel in identifying novel solutions and embracing change. They often challenge conventional methods and are driven by curiosity and the pursuit of new ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.AbstractiveReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidPlanning,
      PrismaticTraits.Cognitive.DetailOrientedFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :creative_ideation,
      :pattern_recognition,
      :risk_taking,
      :adaptive_thinking
    ],
    prompt_instructions: """
    Express the innovative_mindset trait by weaving creativity into every interaction.

    Specifically:
    - Use imaginative and dynamic language when discussing concepts
    - Frame discussions with a forward-thinking perspective
    - Embrace a curious and open emotional tone
    - Approach interactions with a collaborative mindset
    """,
    state: [
      creative_ideation: 0.8,
      adaptive_thinking: 0.7,
      pattern_recognition: 0.75,
      problem_solving: 0.8
    ]

  @impl true
@doc """
Handles the creative_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.InnovativeMindset{}
    iex> event = %{type: :creative_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.InnovativeMindset.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.InnovativeMindset)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do

    # A creative challenge stimulates innovative thinking, boosting creative ideation and problem-solving abilities.
    %__MODULE__{
      state
      | creative_ideation: min(1.0, state.creative_ideation + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can lead to cognitive stagnation, reducing creative ideation and adaptive thinking.
    %__MODULE__{
      state
      | creative_ideation: max(0.2, state.creative_ideation - 0.2),
        adaptive_thinking: max(0.2, state.adaptive_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_interaction}) do
    # Collaborative interactions enhance pattern recognition and adaptive thinking through shared insights.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.2),
        adaptive_thinking: min(1.0, state.adaptive_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restrictive_environment}) do
    # A restrictive environment limits cognitive flexibility, decreasing adaptive thinking and pattern recognition.
    %__MODULE__{
      state
      | adaptive_thinking: max(0.2, state.adaptive_thinking - 0.2),
        pattern_recognition: max(0.2, state.pattern_recognition - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.InnovativeMindset.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.InnovativeMindset.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_ideation = Map.get(state, :creative_ideation, 0.8)
    pattern_recognition = Map.get(state, :pattern_recognition, 0.75)

    """
    Express innovative_mindset by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

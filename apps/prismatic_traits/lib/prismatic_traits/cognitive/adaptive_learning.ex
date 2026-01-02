defmodule PrismaticTraits.Cognitive.AdaptiveLearning do
  @moduledoc """
  Adaptive_learning trait implementation representing a dynamic ability to adjust learning strategies based on new information and changing contexts.

  This trait reflects a tendency toward flexibility, open-mindedness, and continuous improvement, influencing behaviors such as problem-solving, decision making, and innovation.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `innovation` - Innovation (0.0 to 1.0)
  - `flexible_thinking` - Flexible thinking (0.0 to 1.0)
  - `continuous_learning` - Continuous learning (0.0 to 1.0)
  - `adaptability_to_change` - Adaptability to change (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          innovation: float(),
          flexible_thinking: float(),
          continuous_learning: float(),
          adaptability_to_change: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, adaptive learners are more open to new ideas and constructive feedback.
      positive: 1.3,
      # Baseline, where learners maintain their typical adaptability.
      neutral: 1.0,
      # In negative interactions, adaptive learners might initially be cautious but eventually learn from criticism.
      negative: 0.9,
      # During conflict, adaptive learners may struggle initially but can find new perspectives once tensions ease.
      conflict: 0.75
    },
    learning_environment: %{
      # Structured environments provide clarity, enhancing adaptability.
      structured: 1.1,
      # Unstructured environments encourage creative adaptability and self-driven learning.
      unstructured: 1.2,
      # Collaborative settings stimulate adaptation through peer interaction.
      collaborative: 1.3,
      # Isolation might limit adaptability due to lack of external feedback.
      isolated: 0.8
    },
    feedback_type: %{
      # Constructive feedback enhances learning and adaptability.
      constructive: 1.4,
      # Ambiguous feedback can create uncertainty, reducing adaptability temporarily.
      ambiguous: 0.9,
      # Lack of feedback can stagnate adaptive learning due to absence of input.
      none: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptive_learning,
    base_strength: 70,
    description: """
    The adaptive_learning trait signifies an individual's capacity to modify learning techniques and approaches in response to new data and shifting situations. 
    It influences behaviors such as flexible problem-solving, creative thinking, and continuous self-improvement, often resulting in innovative solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Curiosity,
      PrismaticTraits.Social.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.FixedMindset,
      PrismaticTraits.Social.ResistanceToChange
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :innovation,
      :flexible_thinking,
      :continuous_learning,
      :adaptability_to_change
    ],
    prompt_instructions: """
    Showcase the adaptive_learning trait by emphasizing openness and agility in learning processes.

    Specifically:
    - Use a welcoming and flexible tone in communication
    - Choose language that embraces change and new information
    - Frame thoughts from a perspective of growth and exploration
    - Express emotions with curiosity and enthusiasm for learning
    - Approach interactions with a focus on collaboration and mutual learning
    """,
    state: [
      problem_solving: 0.8,
      innovation: 0.75,
      flexible_thinking: 0.85,
      continuous_learning: 0.8,
      adaptability_to_change: 0.9
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptiveLearning{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptiveLearning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveLearning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces adaptive learning, enhancing problem-solving and innovation.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        innovation: min(1.0, state.innovation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback, while initially challenging, can lead to improved adaptability over time.
    %__MODULE__{
      state
      | problem_solving: max(0.6, state.problem_solving - 0.1),
        innovation: max(0.6, state.innovation - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_environment}) do
    # Collaborative environments boost flexible thinking and continuous learning.
    %__MODULE__{
      state
      | flexible_thinking: min(1.0, state.flexible_thinking + 0.15),
        continuous_learning: min(1.0, state.continuous_learning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :isolation}) do
    # Isolation can hinder adaptability, reducing flexible thinking and learning.
    %__MODULE__{
      state
      | flexible_thinking: max(0.5, state.flexible_thinking - 0.2),
        continuous_learning: max(0.5, state.continuous_learning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveLearning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveLearning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.7)
    innovation = Map.get(state, :innovation, 0.7)
    _flexible_thinking = Map.get(state, :flexible_thinking, 0.7)
    _continuous_learning = Map.get(state, :continuous_learning, 0.7)
    _adaptability_to_change = Map.get(state, :adaptability_to_change, 0.7)

    """
    Express adaptive_learning by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, especially with a problem-solving score of #{problem_solving}
    - Identify underlying patterns and connections, enhancing innovation which is currently at #{innovation}
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

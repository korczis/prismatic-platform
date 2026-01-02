defmodule PrismaticTraits.Cognitive.InnovativeThinking do
  @moduledoc """
  Innovative thinking trait implementation representing a propensity for creative problem-solving and novel idea generation.

  This trait reflects a tendency toward adaptability, open-mindedness, and influences creative decision making and unconventional solutions.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `abstract_thinking` - Abstract thinking (0.0 to 1.0)
  - `imaginative_exploration` - Imaginative exploration (0.0 to 1.0)
  - `conceptual_connectivity` - Conceptual connectivity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          adaptability: float(),
          abstract_thinking: float(),
          imaginative_exploration: float(),
          conceptual_connectivity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions nurture and stimulate innovative ideas, increasing creativity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can stifle creativity, slightly dampening innovative thinking.
      negative: 0.8,
      # During conflict, innovative thinking may be suppressed due to stress and focus on resolution.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # Environments rich in stimuli encourage exploration and idea generation.
      enriched: 1.3,
      # Baseline
      mundane: 1.0,
      # Restrictive environments limit the scope of creative thinking.
      restrictive: 0.6,
      # Dynamic environments can significantly boost innovative thinking by presenting new challenges.
      dynamic: 1.4
    },
    cognitive_load: %{
      # Low cognitive load allows for more mental resources dedicated to innovation.
      low: 1.2,
      # Baseline
      medium: 1.0,
      # High cognitive load may inhibit the capacity for innovative thought due to resource allocation.
      high: 0.8,
      # Extreme cognitive load can severely restrict innovative thinking.
      extreme: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :innovative_thinking,
    # Reflects a strong propensity for innovation
    base_strength: 70,
    description: """
    Innovative thinking is characterized by the ability to approach problems from unique angles and generate novel solutions. 
    It influences behaviors such as creative problem-solving, adaptable thinking, and the development of unconventional ideas.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.StrategicVision
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.RigidPlanning,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Cognitive.DetailFocus
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :adaptability,
      :abstract_thinking,
      :imaginative_exploration,
      :conceptual_connectivity
    ],
    prompt_instructions: """
    Innovative thinking should be expressed with an emphasis on creativity and openness.

    Specifically:
    - Maintain a flexible and exploratory tone
    - Use language that encourages imagination and new ideas
    - Frame perspectives with an emphasis on potential and possibilities
    - Express emotions with enthusiasm and curiosity
    - Approach interactions with an inviting and inclusive demeanor
    """,
    state: [
      creative_problem_solving: 0.75,
      adaptability: 0.7,
      abstract_thinking: 0.8,
      imaginative_exploration: 0.85,
      conceptual_connectivity: 0.78
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.InnovativeThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.InnovativeThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.InnovativeThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances self-confidence and encourages further innovative exploration.
    %__MODULE__{
      state
      | creative_problem_solving: min(1.0, state.creative_problem_solving + 0.1),
        imaginative_exploration: min(1.0, state.imaginative_exploration + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_art}) do
    # Exposure to art stimulates abstract thinking and enhances conceptual connectivity.
    %__MODULE__{
      state
      | abstract_thinking: min(1.0, state.abstract_thinking + 0.1),
        conceptual_connectivity: min(1.0, state.conceptual_connectivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress}) do
    # High stress can diminish the ability to think creatively and adapt to new situations.
    %__MODULE__{
      state
      | adaptability: max(0.5, state.adaptability - 0.2),
        creative_problem_solving: max(0.5, state.creative_problem_solving - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can reduce imaginative exploration and abstract thinking.
    %__MODULE__{
      state
      | imaginative_exploration: max(0.4, state.imaginative_exploration - 0.1),
        abstract_thinking: max(0.5, state.abstract_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.InnovativeThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.InnovativeThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    abstract_thinking = Map.get(state, :abstract_thinking, 0.7)
    imaginative_exploration = Map.get(state, :imaginative_exploration, 0.6)

    """
    Express innovative thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

defmodule PrismaticTraits.Cognitive.AdaptiveThinking do
  @moduledoc """
  Adaptive_thinking trait implementation representing the ability to adjust and refine one's thoughts and understanding according to new information and changing circumstances.

  This trait reflects a tendency toward flexibility, open-mindedness, and continuous learning, and influences behaviors such as problem-solving, creativity, and decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `cognitive_flexibility` - Cognitive flexibility (0.0 to 1.0)
  - `learning_agility` - Learning agility (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          innovative_thinking: float(),
          decision_making: float(),
          cognitive_flexibility: float(),
          learning_agility: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage this trait by reinforcing open-mindedness and adaptability.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In the face of negativity, adaptive thinking might reduce as rigidity can increase.
      negative: 0.8,
      # Conflicts can challenge adaptive thinking, causing a temporary decrease in flexibility.
      conflict: 0.7
    },
    environmental_change: %{
      # Baseline
      stable: 1.0,
      # Dynamic environments enhance adaptive thinking by necessitating flexibility.
      dynamic: 1.3,
      # Some unpredictability can stimulate adaptive thinking by encouraging novel approaches.
      unpredictable: 1.1,
      # Excessive chaos may overwhelm and temporarily reduce adaptive thinking.
      chaotic: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :adaptive_thinking,
    base_strength: 70,
    description: """
    The adaptive_thinking trait represents an individual's ability to modify their cognitive approach in response to new information or changes in their environment.
    It influences how an individual processes information, solves problems, and communicates ideas, often leading to innovative and flexible solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.FixedMindset,
      PrismaticTraits.Cognitive.DogmaticThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :innovative_thinking,
      :decision_making,
      :cognitive_flexibility,
      :learning_agility
    ],
    prompt_instructions: """
    Express adaptive thinking through a balanced and nuanced approach.

    Specifically:
    - Use varied and dynamic language that reflects flexibility
    - Frame ideas as possibilities rather than certainties
    - Emphasize understanding and incorporating new perspectives
    - Maintain an emotionally intelligent tone, showing openness and curiosity
    - Approach interactions with a willingness to adapt and evolve
    """,
    state: [
      problem_solving: 0.75,
      innovative_thinking: 0.8,
      decision_making: 0.72,
      cognitive_flexibility: 0.85,
      learning_agility: 0.78
    ]

  @impl true
@doc """
Handles the new_information event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptiveThinking{}
    iex> event = %{type: :new_information}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptiveThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information}) do

    # Receiving new information enhances adaptive thinking by encouraging reassessment and integration of ideas.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        cognitive_flexibility: min(1.0, state.cognitive_flexibility + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks might slightly decrease adaptive thinking as there's less need for flexibility.
    %__MODULE__{
      state
      | innovative_thinking: max(0.2, state.innovative_thinking - 0.1),
        learning_agility: max(0.2, state.learning_agility - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes push adaptive thinking to respond with increased flexibility and problem-solving.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.2),
        learning_agility: min(1.0, state.learning_agility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can challenge adaptive thinking, making it necessary to manage cognitive flexibility carefully.
    %__MODULE__{
      state
      | cognitive_flexibility: max(0.2, state.cognitive_flexibility - 0.1),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    problem_solving = Map.get(state, :problem_solving, 0.75)
    cognitive_flexibility = Map.get(state, :cognitive_flexibility, 0.85)

    """
    Express adaptive thinking by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives with a problem-solving strength of #{problem_solving}.
    - Identify underlying patterns and connections, leveraging cognitive flexibility at #{cognitive_flexibility}.
    - Consider theoretical possibilities beyond concrete examples.
    - Explore conceptual frameworks and mental models.
    - Communicate ideas with clarity and nuance.
    """
  end
end

defmodule PrismaticTraits.Cognitive.ImprovisationalThinking do
  @moduledoc """
  Improvisational thinking trait implementation representing the ability to adapt and create spontaneously.

  This trait reflects a tendency toward flexibility, creativity, and quick thinking, influencing behaviors such as problem-solving under pressure and dynamic communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `dynamic_problem_solving` - Dynamic problem solving (0.0 to 1.0)
  - `adaptive_communication` - Adaptive communication (0.0 to 1.0)
  - `creative_solution_generation` - Creative solution generation (0.0 to 1.0)
  - `spontaneous_idea_exploration` - Spontaneous idea exploration (0.0 to 1.0)
  - `stress_management` - Stress management (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          dynamic_problem_solving: float(),
          adaptive_communication: float(),
          creative_solution_generation: float(),
          spontaneous_idea_exploration: float(),
          stress_management: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide a platform for creative engagement and idea exploration
      positive: 1.3,
      # Baseline interaction, maintaining typical improvisational engagement
      neutral: 1.0,
      # Negative interactions may hinder spontaneous thought processes
      negative: 0.8,
      # Conflict situations can detract from fluid thinking, limiting improvisation
      conflict: 0.6
    },
    environmental_stability: %{
      # Stability allows for sustained improvisational flow
      stable: 1.0,
      # Unstable environments may trigger increased improvisational responses
      unstable: 1.2,
      # Extreme chaos can overwhelm and dampen improvisational abilities
      chaotic: 0.7
    },
    time_pressure: %{
      # Normal improvisational capacity without additional pressure
      low: 1.0,
      # Moderate time pressure can enhance focus and improvisational sharpness
      moderate: 1.2,
      # High time pressure might restrict the breadth of improvisational thinking
      high: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :improvisational_thinking,
    base_strength: 72,
    description: """
    Improvisational thinking involves the ability to adapt quickly to new situations and generate creative solutions on the fly. 
    It influences behaviors such as dynamic problem-solving, adaptive communication, and the ability to thrive in unpredictable environments.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.IntuitiveJudgment
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.RigidPlanning,
      PrismaticTraits.Cognitive.ConcreteThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :dynamic_problem_solving,
      :adaptive_communication,
      :creative_solution_generation,
      :spontaneous_idea_exploration,
      :stress_management
    ],
    prompt_instructions: """
    Express improvisational thinking with enthusiasm and adaptability.

    Specifically:
    - Use vibrant and expressive language to convey ideas
    - Emphasize open-mindedness and readiness for new experiences
    - Frame thoughts in a way that highlights creative and spontaneous solutions
    - Convey emotions with fluidity and expressiveness
    - Approach interactions with a focus on collaboration and innovation
    """,
    state: [
      dynamic_problem_solving: 0.75,
      adaptive_communication: 0.7,
      creative_solution_generation: 0.8,
      spontaneous_idea_exploration: 0.85,
      stress_management: 0.65
    ]

  @impl true
@doc """
Handles the creative_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImprovisationalThinking{}
    iex> event = %{type: :creative_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.ImprovisationalThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImprovisationalThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do

    # Creative challenges stimulate improvisational thinking, enhancing problem-solving and idea exploration
    %__MODULE__{
      state
      | dynamic_problem_solving: min(1.0, state.dynamic_problem_solving + 0.15),
        spontaneous_idea_exploration: min(1.0, state.spontaneous_idea_exploration + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles might initially hinder improvisation but can also trigger adaptive responses
    %__MODULE__{
      state
      | dynamic_problem_solving: max(0.2, state.dynamic_problem_solving - 0.1),
        adaptive_communication: min(1.0, state.adaptive_communication + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks tend to provide less stimulation for improvisational thinking, slightly decreasing creativity
    %__MODULE__{
      state
      | creative_solution_generation: max(0.3, state.creative_solution_generation - 0.1),
        stress_management: max(0.2, state.stress_management - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImprovisationalThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImprovisationalThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    dynamic_problem_solving = Map.get(state, :dynamic_problem_solving, 0.75)
    creative_solution_generation = Map.get(state, :creative_solution_generation, 0.8)

    """
    Embrace the energy of improvisational thinking by exploring possibilities and responding creatively.

    Specifically:
    - Seek out opportunities to adapt and innovate when addressing challenges
    - Utilize dynamic language to express vibrant and engaging ideas
    - Approach situations with an open mind, ready to pivot and explore
    - Balance logical analysis with spontaneous creativity to generate novel solutions
    - Foster a collaborative atmosphere that encourages diverse input and collective creativity
    """
  end
end

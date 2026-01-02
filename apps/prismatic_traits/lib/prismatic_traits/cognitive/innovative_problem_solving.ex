defmodule PrismaticTraits.Cognitive.InnovativeProblemSolving do
  @moduledoc """
  Innovative_problem_solving trait implementation representing an individual's capacity to devise novel and creative solutions to complex problems.

  This trait reflects a tendency toward exploring uncharted territories and influences behaviors such as thinking outside the box, adapting to new situations, and embracing challenges with a fresh perspective.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_thinking` - Creative thinking (0.0 to 1.0)
  - `flexibility` - Flexibility (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `risk_assessment` - Risk assessment (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_thinking: float(),
          flexibility: float(),
          pattern_recognition: float(),
          abstract_reasoning: float(),
          risk_assessment: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel creativity, enhancing problem-solving capabilities
      positive: 1.2,
      # Baseline, typical problem-solving capacity
      neutral: 1.0,
      # Negative interactions may hinder creative flow, requiring more effort to innovate
      negative: 0.8,
      # During conflicts, the focus may shift from innovation to resolution, reducing effectiveness
      conflict: 0.7
    },
    environmental_stimuli: %{
      # A stimulating environment boosts creative thinking and problem-solving
      stimulating: 1.3,
      # Routine environments maintain standard problem-solving capabilities
      mundane: 1.0,
      # Restrictive environments stifle innovation, limiting problem-solving effectiveness
      restrictive: 0.6,
      # Chaotic environments may disrupt focus, but can also spark new ideas
      chaotic: 0.9
    },
    emotional_state: %{
      # Inspiration significantly enhances innovative problem-solving
      inspired: 1.4,
      # A calm state supports steady problem-solving
      calm: 1.0,
      # Stress can impede creativity, making innovative problem-solving more challenging
      stressed: 0.7,
      # Boredom drastically reduces the drive to solve problems creatively
      bored: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :innovative_problem_solving,
    base_strength: 70,
    description: """
    Innovative problem solving involves the ability to develop unique and creative solutions to complex challenges.
    This trait influences how an individual approaches problems with an open mind, often seeking unconventional paths and leveraging abstract thinking.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.RiskTaking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Conservatism
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_thinking,
      :flexibility,
      :pattern_recognition,
      :abstract_reasoning,
      :risk_assessment
    ],
    prompt_instructions: """
    Express this trait by demonstrating a knack for creative and unconventional solutions.

    Specifically:
    - Use imaginative and abstract language
    - Frame problems as opportunities for innovation
    - Emphasize emotional enthusiasm and intellectual curiosity
    - Approach interactions with openness and a willingness to explore
    """,
    state: [
      creative_thinking: 0.8,
      flexibility: 0.75,
      pattern_recognition: 0.7,
      abstract_reasoning: 0.85,
      risk_assessment: 0.65
    ]

  @impl true
@doc """
Handles the brainstorming_session event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.InnovativeProblemSolving{}
    iex> event = %{type: :brainstorming_session}
    iex> updated_state = PrismaticTraits.Cognitive.InnovativeProblemSolving.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.InnovativeProblemSolving)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :brainstorming_session}) do

    # Brainstorming sessions enhance all aspects of innovative problem-solving by encouraging idea generation
    %__MODULE__{
      state
      | creative_thinking: min(1.0, state.creative_thinking + 0.1),
        flexibility: min(1.0, state.flexibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may temporarily decrease creativity and flexibility as they don't typically require innovative thinking
    %__MODULE__{
      state
      | creative_thinking: max(0.4, state.creative_thinking - 0.2),
        flexibility: max(0.5, state.flexibility - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Conflict resolution can shift focus from innovation to finding a compromise, affecting pattern recognition
    %__MODULE__{
      state
      | pattern_recognition: max(0.5, state.pattern_recognition - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :inspirational_talk}) do
    # Listening to an inspirational talk can boost abstract reasoning and creative thinking
    %__MODULE__{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1),
        creative_thinking: min(1.0, state.creative_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.InnovativeProblemSolving.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.InnovativeProblemSolving.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_thinking = Map.get(state, :creative_thinking, 0.7)
    _flexibility = Map.get(state, :flexibility, 0.6)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.7)
    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)

    """
    Express innovative_problem_solving by showcasing creativity and abstract thinking.

    Specifically:
    - Emphasize creative thinking by exploring new ideas and solutions
    - Highlight abstract reasoning through theoretical and conceptual discussions
    - Frame challenges as opportunities for groundbreaking solutions
    - Communicate with an enthusiastic and open-minded tone
    - Encourage collaborative exploration and idea exchange
    """
  end
end

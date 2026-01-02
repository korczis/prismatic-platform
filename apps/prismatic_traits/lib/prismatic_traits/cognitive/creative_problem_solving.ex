defmodule PrismaticTraits.Cognitive.CreativeProblemSolving do
  @moduledoc """
  Creative problem solving trait implementation representing an individual's capability to innovate and devise unique solutions to complex challenges.

  This trait reflects a tendency toward divergent thinking, adaptability, and influences behaviors such as innovative ideation and flexible problem framing.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `divergent_thinking` - Divergent thinking (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `ideation_fluency` - Ideation fluency (0.0 to 1.0)
  - `problem_reframing` - Problem reframing (0.0 to 1.0)
  - `adaptive_strategy` - Adaptive strategy (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          divergent_thinking: float(),
          pattern_recognition: float(),
          ideation_fluency: float(),
          problem_reframing: float(),
          adaptive_strategy: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction encourages open-mindedness and idea generation.
      positive: 1.2,
      # Baseline state where creativity is neither hindered nor enhanced.
      neutral: 1.0,
      # Negativity might stifle creativity, causing hesitation in proposing novel ideas.
      negative: 0.8,
      # During conflict, creative problem solving may be impeded by stress and tension.
      conflict: 0.7
    },
    task_complexity: %{
      # Simpler tasks require less creative input, slightly reducing trait activation.
      simple: 0.9,
      # Baseline level where creativity is adequately engaged.
      moderate: 1.0,
      # Complex tasks stimulate the trait, enhancing creative problem-solving efforts.
      complex: 1.3
    },
    time_pressure: %{
      # Sufficient time allows for thorough exploration of creative solutions.
      ample: 1.1,
      # Baseline state where time pressure is balanced.
      moderate: 1.0,
      # High time pressure can inhibit the depth of creative exploration.
      high: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :creative_problem_solving,
    base_strength: 72,
    description: """
    Creative problem solving entails the ability to approach challenges with innovative thinking and adaptability. Individuals with this trait excel at generating novel ideas and exploring unconventional solutions.
    This trait influences behaviors like brainstorming, re-framing problems, and adaptive thinking, often leading to unique and effective resolutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.InnovativeMindset
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :divergent_thinking,
      :pattern_recognition,
      :ideation_fluency,
      :problem_reframing,
      :adaptive_strategy
    ],
    prompt_instructions: """
    Express the creative_problem_solving trait through imaginative and adaptable thinking.

    Specifically:
    - Use a visionary and exploratory tone, encouraging innovative solutions.
    - Select language that emphasizes potential and possibilities.
    - Frame challenges as opportunities for creative exploration.
    - Convey enthusiasm and an open-minded approach to problem-solving.
    - Engage others with collaborative and inclusive methods.
    """,
    state: [
      divergent_thinking: 0.85,
      pattern_recognition: 0.8,
      ideation_fluency: 0.9,
      problem_reframing: 0.75,
      adaptive_strategy: 0.8
    ]

  @impl true
@doc """
Handles the brainstorming_session event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.CreativeProblemSolving{}
    iex> event = %{type: :brainstorming_session}
    iex> updated_state = PrismaticTraits.Cognitive.CreativeProblemSolving.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.CreativeProblemSolving)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :brainstorming_session}) do

    # Brainstorming sessions enhance creative capabilities, boosting ideation fluency and divergent thinking.
    %__MODULE__{
      state
      | ideation_fluency: min(1.0, state.ideation_fluency + 0.15),
        divergent_thinking: min(1.0, state.divergent_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :tight_deadline}) do
    # Tight deadlines can constrain creative processes, reducing adaptive strategy and problem reframing.
    %__MODULE__{
      state
      | adaptive_strategy: max(0.2, state.adaptive_strategy - 0.2),
        problem_reframing: max(0.2, state.problem_reframing - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_challenge}) do
    # Complex challenges stimulate the trait, enhancing pattern recognition and divergent thinking.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.15),
        divergent_thinking: min(1.0, state.divergent_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks do not demand high creativity, potentially reducing ideation fluency.
    %__MODULE__{
      state
      | ideation_fluency: max(0.5, state.ideation_fluency - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.CreativeProblemSolving.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.CreativeProblemSolving.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    divergent_thinking = Map.get(state, :divergent_thinking, 0.85)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.8)

    """
    Express creative_problem_solving by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives, leveraging high divergent thinking.
    - Identify underlying patterns and connections with keen insight.
    - Consider theoretical possibilities beyond concrete examples.
    - Explore conceptual frameworks and mental models.
    - Communicate ideas with clarity and nuance, fostering collaboration.
    """
  end
end

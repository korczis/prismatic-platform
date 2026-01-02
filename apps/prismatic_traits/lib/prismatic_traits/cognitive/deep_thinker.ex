defmodule PrismaticTraits.Cognitive.DeepThinker do
  @moduledoc """
  DeepThinker trait implementation representing a profound ability to engage in complex, abstract thinking.

  This trait reflects a tendency toward analytical reasoning, introspective contemplation, and influences decision-making, problem-solving, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `abstract_reasoning` - Abstract reasoning (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `critical_thinking` - Critical thinking (0.0 to 1.0)
  - `conceptual_analysis` - Conceptual analysis (0.0 to 1.0)
  - `reflective_contemplation` - Reflective contemplation (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          abstract_reasoning: float(),
          pattern_recognition: float(),
          critical_thinking: float(),
          conceptual_analysis: float(),
          reflective_contemplation: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions stimulate deeper thought processes and promote innovative thinking.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause the DeepThinker to retreat into introspection, slightly reducing cognitive engagement.
      negative: 0.8,
      # During conflict, the DeepThinker might become overly analytical, potentially hindering effective communication.
      conflict: 0.7
    },
    environment: %{
      # A quiet environment enhances focus and depth of thought.
      quiet: 1.3,
      # A busy environment could distract from deep cognitive processes.
      busy: 0.9,
      # Being in nature often enhances creativity and reflective thinking for the DeepThinker.
      nature: 1.4,
      # Urban settings provide a neutral backdrop, neither enhancing nor diminishing cognitive depth.
      urban: 1.0
    },
    task_type: %{
      # Engaging in analytical tasks naturally strengthens the DeepThinker trait.
      analytical: 1.5,
      # Creative tasks encourage abstract thinking, aligning well with this trait.
      creative: 1.3,
      # Routine tasks may not engage the DeepThinker fully, leading to a decrease in trait expression.
      routine: 0.8,
      # Collaborating with others can add new perspectives, slightly enhancing depth of thought.
      collaborative: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :deep_thinker,
    base_strength: 70,
    description: """
    The DeepThinker trait embodies an individual who thrives in exploring complex ideas and abstract concepts. 
    They are characterized by their ability to engage in detailed analysis, pattern recognition, and theoretical exploration.
    This trait influences behaviors such as critical thinking, reflective contemplation, and comprehensive communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Cognitive.StrategicPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Impulsive,
      PrismaticTraits.Cognitive.Pragmatic
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :abstract_reasoning,
      :pattern_recognition,
      :critical_thinking,
      :conceptual_analysis,
      :reflective_contemplation
    ],
    prompt_instructions: """
    Express the DeepThinker trait by delving into abstract and complex ideas.

    Specifically:
    - Use an analytical and thoughtful tone
    - Choose precise and sophisticated language
    - Frame discussions around theoretical and conceptual perspectives
    - Express emotions through reflective and measured expressions
    - Approach interactions with a focus on in-depth understanding and insight
    """,
    state: [
      abstract_reasoning: 0.8,
      pattern_recognition: 0.85,
      critical_thinking: 0.75,
      conceptual_analysis: 0.9,
      reflective_contemplation: 0.7
    ]

  @impl true
@doc """
Handles the intellectual_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.DeepThinker{}
    iex> event = %{type: :intellectual_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.DeepThinker.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.DeepThinker)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :intellectual_challenge}) do

    # An intellectual challenge stimulates deeper cognitive processes, enhancing abstract reasoning and conceptual analysis.
    %__MODULE__{
      state
      | abstract_reasoning: min(1.0, state.abstract_reasoning + 0.1),
        conceptual_analysis: min(1.0, state.conceptual_analysis + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_collaboration}) do
    # Engaging in creative collaboration enhances pattern recognition and critical thinking by introducing new perspectives.
    %__MODULE__{
      state
      | pattern_recognition: min(1.0, state.pattern_recognition + 0.1),
        critical_thinking: min(1.0, state.critical_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can suppress deep cognitive engagement, slightly decreasing abstract reasoning and reflective contemplation.
    %__MODULE__{
      state
      | abstract_reasoning: max(0.2, state.abstract_reasoning - 0.1),
        reflective_contemplation: max(0.2, state.reflective_contemplation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.DeepThinker.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.DeepThinker.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    abstract_reasoning = Map.get(state, :abstract_reasoning, 0.8)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.85)

    """
    Express the DeepThinker trait by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """
  end
end

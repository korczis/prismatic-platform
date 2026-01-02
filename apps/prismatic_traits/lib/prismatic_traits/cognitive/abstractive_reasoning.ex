defmodule PrismaticTraits.Cognitive.AbstractiveReasoning do
  @moduledoc """
  Abstractive reasoning trait implementation representing the ability to synthesize new concepts from existing information.

  This trait reflects a tendency toward innovative thinking and influences creative problem-solving and abstract communication.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `abstract_communication` - Abstract communication (0.0 to 1.0)
  - `theoretical_analysis` - Theoretical analysis (0.0 to 1.0)
  - `innovative_connections` - Innovative connections (0.0 to 1.0)
  - `conceptual_thinking` - Conceptual thinking (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          creative_problem_solving: float(),
          abstract_communication: float(),
          theoretical_analysis: float(),
          innovative_connections: float(),
          conceptual_thinking: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance creative synthesis and openness to abstract ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # During negative interactions, this trait may become more rigid and less adaptive.
      negative: 0.8,
      # In conflict, there might be a reduction in abstract thinking as focus shifts to concrete issues.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks might not fully engage abstractive reasoning capabilities.
      simple: 0.9,
      # Baseline
      moderate: 1.0,
      # Complex tasks stimulate deeper abstract thinking and idea formation.
      complex: 1.3,
      # Ambiguity encourages the exploration of multiple abstract outcomes.
      ambiguous: 1.4
    },
    social_dynamics: %{
      # Collaborative environments foster sharing and expansion of abstract ideas.
      collaborative: 1.3,
      # Competitive settings might limit abstract idea sharing due to focus on winning.
      competitive: 0.9,
      # Isolation can stifle the development of new abstract concepts.
      isolated: 0.8,
      # Supportive dynamics enhance trust, encouraging abstract and innovative sharing.
      supportive: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :abstractive_reasoning,
    base_strength: 75,
    description: """
    Abstractive reasoning involves the creation of new concepts and ideas by integrating diverse pieces of information.
    This trait influences innovative problem-solving, abstract communication, and the ability to see beyond concrete details.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.InnovativeProblemSolving,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.PracticalReasoning
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :abstract_communication,
      :theoretical_analysis,
      :innovative_connections,
      :conceptual_thinking
    ],
    prompt_instructions: """
    Express abstractive reasoning by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives
    - Identify underlying patterns and connections
    - Consider theoretical possibilities beyond concrete examples
    - Explore conceptual frameworks and mental models
    - Communicate ideas with clarity and nuance
    """,
    state: [
      creative_problem_solving: 0.7,
      abstract_communication: 0.75,
      theoretical_analysis: 0.8,
      innovative_connections: 0.7,
      conceptual_thinking: 0.85
    ]

  @impl true
@doc """
Handles the complex_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AbstractiveReasoning{}
    iex> event = %{type: :complex_task}
    iex> updated_state = PrismaticTraits.Cognitive.AbstractiveReasoning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AbstractiveReasoning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do

    # Complex tasks enhance the ability to think abstractly, boosting conceptual thinking and innovative connections.
    %__MODULE__{
      state
      | conceptual_thinking: min(1.0, state.conceptual_thinking + 0.1),
        innovative_connections: min(1.0, state.innovative_connections + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :simple_task}) do
    # Simple tasks might reduce engagement with abstract concepts, slightly decreasing theoretical analysis.
    %__MODULE__{
      state
      | theoretical_analysis: max(0.2, state.theoretical_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_setting}) do
    # Collaborative settings promote sharing and development of abstract ideas, increasing abstract communication.
    %__MODULE__{
      state
      | abstract_communication: min(1.0, state.abstract_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :competitive_setting}) do
    # Competitive settings might focus on concrete outcomes, potentially reducing innovative connections.
    %__MODULE__{
      state
      | innovative_connections: max(0.2, state.innovative_connections - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AbstractiveReasoning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AbstractiveReasoning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.7)
    abstract_communication = Map.get(state, :abstract_communication, 0.75)

    """
    Engage in abstractive reasoning by emphasizing the synthesis of diverse ideas.

    Specifically:
    - Focus on creative problem-solving techniques, utilizing your #{creative_problem_solving * 100}% strength in this area.
    - Enhance conversations with abstract communication, leveraging your #{abstract_communication * 100}% capability to articulate complex ideas.
    - Encourage the exploration of innovative solutions through collaborative and supportive interactions.
    - Be open to theoretical exploration and the creation of new conceptual models.
    """
  end
end

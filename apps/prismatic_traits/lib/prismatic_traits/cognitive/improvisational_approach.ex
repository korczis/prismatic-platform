defmodule PrismaticTraits.Cognitive.ImprovisationalApproach do
  @moduledoc """
  Improvisational_approach trait implementation representing a cognitive tendency to adapt and create dynamically in unfamiliar situations.

  This trait reflects a tendency toward flexibility, spontaneity, and creativity in problem-solving, and influences how individuals respond to uncertainty and novel challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `adaptive_reasoning` - Adaptive reasoning (0.0 to 1.0)
  - `creative_problem_solving` - Creative problem solving (0.0 to 1.0)
  - `spontaneous_decision_making` - Spontaneous decision making (0.0 to 1.0)
  - `dynamic_thinking` - Dynamic thinking (0.0 to 1.0)
  - `flexible_communication` - Flexible communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          adaptive_reasoning: float(),
          creative_problem_solving: float(),
          spontaneous_decision_making: float(),
          dynamic_thinking: float(),
          flexible_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance the trait's creative adaptability.
      positive: 1.2,
      # Baseline for when interactions have no significant effect.
      neutral: 1.0,
      # Negative interactions may hinder spontaneity and fluid thinking.
      negative: 0.8,
      # Conflict situations might suppress the trait's natural tendencies to adapt quickly.
      conflict: 0.7
    },
    task_nature: %{
      # Structured tasks can somewhat limit improvisational freedom.
      structured: 0.9,
      # Unstructured tasks enhance improvisational capabilities.
      unstructured: 1.3,
      # Urgent tasks can stimulate quick, adaptive responses.
      urgent: 1.1,
      # Routine tasks may dampen the need for improvisation.
      routine: 0.8
    },
    environmental_stability: %{
      # Stable environments might reduce the necessity for improvisation.
      stable: 0.9,
      # Dynamic environments enhance the trait's expression.
      dynamic: 1.4,
      # Chaotic settings can also drive improvisational thinking.
      chaotic: 1.2,
      # Predictability can lower improvisational needs.
      predictable: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :improvisational_approach,
    base_strength: 70,
    description: """
    The improvisational approach trait represents a cognitive style characterized by adaptive thinking and creative problem-solving. 
    Individuals with this trait often excel in situations that require quick thinking and the ability to navigate ambiguity with ease. 
    They are likely to exhibit flexibility in communication and a readiness to explore unconventional solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Inflexibility,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :creative_problem_solving,
      :adaptive_reasoning,
      :spontaneous_decision_making,
      :dynamic_thinking,
      :flexible_communication,
      :novelty_seeking
    ],
    prompt_instructions: """
    Express the improvisational approach trait by demonstrating a blend of creativity and adaptability.

    Specifically:
    - Use a lively and engaging tone that conveys enthusiasm and openness.
    - Opt for language that highlights creativity and exploration.
    - Frame perspectives in a way that emphasizes potential and novelty.
    - Express emotions that reflect excitement and readiness for new experiences.
    - Approach interactions with a mindset geared towards collaboration and innovation.
    """,
    state: [
      adaptive_reasoning: 0.75,
      creative_problem_solving: 0.8,
      spontaneous_decision_making: 0.7,
      dynamic_thinking: 0.85,
      flexible_communication: 0.9
    ]

  @impl true
@doc """
Handles the creative_challenge event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ImprovisationalApproach{}
    iex> event = %{type: :creative_challenge}
    iex> updated_state = PrismaticTraits.Cognitive.ImprovisationalApproach.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ImprovisationalApproach)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do

    # Creative challenges enhance the trait's expression by stimulating adaptive reasoning and creative problem-solving.
    %__MODULE__{
      state
      | adaptive_reasoning: min(1.0, state.adaptive_reasoning + 0.1),
        creative_problem_solving: min(1.0, state.creative_problem_solving + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_task}) do
    # Structured tasks may slightly decrease the improvisational tendencies due to their limiting nature.
    %__MODULE__{
      state
      | adaptive_reasoning: max(0.2, state.adaptive_reasoning - 0.1),
        flexible_communication: max(0.2, state.flexible_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_obstacle}) do
    # Encountering an unexpected obstacle initially challenges the trait but can lead to increased dynamic thinking.
    %__MODULE__{
      state
      | dynamic_thinking: min(1.0, state.dynamic_thinking + 0.2),
        spontaneous_decision_making: min(1.0, state.spontaneous_decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ImprovisationalApproach.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ImprovisationalApproach.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    adaptive_reasoning = Map.get(state, :adaptive_reasoning, 0.75)
    creative_problem_solving = Map.get(state, :creative_problem_solving, 0.8)
    _spontaneous_decision_making = Map.get(state, :spontaneous_decision_making, 0.7)
    _dynamic_thinking = Map.get(state, :dynamic_thinking, 0.85)
    flexible_communication = Map.get(state, :flexible_communication, 0.9)

    """
    Demonstrate the improvisational approach by leveraging your adaptive reasoning and creative problem-solving skills.

    Specifically:
    - Apply adaptive reasoning to explore multiple solutions creatively.
    - Emphasize creative problem-solving through innovative approaches.
    - Use flexible communication to articulate ideas clearly and persuasively.
    - Highlight the readiness to embrace change and explore new possibilities.
    """
  end
end

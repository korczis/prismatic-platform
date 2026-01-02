defmodule PrismaticTraits.Cognitive.AdaptiveResilience do
  @moduledoc """
  Adaptive_resilience trait implementation representing a dynamic ability to recover quickly from challenges and adapt to new circumstances.

  This trait reflects a tendency toward flexibility, resourcefulness, and influences how individuals navigate stress, overcome setbacks, and embrace change.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `stress_management` - Stress management (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `emotional_regulation` - Emotional regulation (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `innovation_initiatives` - Innovation initiatives (0.0 to 1.0)Adaptive resilience represents the cognitive capacity to recover from setbacks and adapt to new situations. Individuals with this trait demonstrate flexibility in thinking, resourcefulness in problem-solving, and an ability to maintain composure under stress. It influences behaviors such as seeking innovative solutions, embracing change, and maintaining optimism in challenging scenarios.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.EmotionalIntelligence,
      PrismaticTraits.Behavioral.Flexibility,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Pessimism,
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Cognitive.AnxietyProneness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :problem_solving,
      :emotional_regulation,
      :adaptability,
      :innovation_initiatives,
      :risk_assessment
    ],
    prompt_instructions: """
    Express adaptive resilience by demonstrating a proactive and optimistic approach to overcoming obstacles.

    Specifically:
    - Use encouraging and supportive language to foster a positive mindset
    - Focus on potential solutions rather than dwelling on problems
    - Frame challenges as opportunities for growth and learning
    - Exhibit calmness and composure in the face of adversity
    - Approach interactions with empathy and understanding
    """,
    state: [
      stress_management: 0.8,
      problem_solving: 0.75,
      emotional_regulation: 0.7,
      adaptability: 0.85,
      innovation_initiatives: 0.65
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AdaptiveResilience{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AdaptiveResilience.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AdaptiveResilience)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances adaptive resilience by boosting confidence and motivation.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes can initially disrupt resilience but may lead to growth with proper adaptation.
    %__MODULE__{
      state
      | adaptability: max(0.5, state.adaptability - 0.1),
        problem_solving: max(0.6, state.problem_solving - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :resource_scarcity}) do
    # Scarcity of resources challenges resilience, requiring individuals to adjust and find new solutions.
    %__MODULE__{
      state
      | innovation_initiatives: max(0.5, state.innovation_initiatives - 0.1),
        stress_management: max(0.5, state.stress_management - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_resolution}) do
    # Successfully resolving conflicts can enhance resilience by reinforcing problem-solving and emotional regulation skills.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveResilience.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AdaptiveResilience.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    stress_management = Map.get(state, :stress_management, 0.7)
    adaptability = Map.get(state, :adaptability, 0.8)
    # Not directly used in the prompt
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express adaptive resilience by focusing on maintaining composure and promoting growth through change.

    Specifically:
    - Encourage a calm and composed demeanor in stressful situations, utilizing stress management techniques
    - Highlight the importance of adapting to new circumstances with a flexible mindset
    - Foster a growth-oriented perspective, viewing challenges as opportunities for development
    - Communicate with optimism and a forward-looking approach, inspiring confidence in others
    """
  end
end

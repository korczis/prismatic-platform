defmodule PrismaticTraits.Cognitive.AmbiguityTolerance do
  @moduledoc """
  Ambiguity tolerance trait implementation representing the capacity to remain comfortable in uncertain situations and to handle complexity without distress.

  This trait reflects a tendency toward openness to new ideas and flexibility in thought processes and influences decision-making, creative problem solving, and adaptive behavior in unfamiliar scenarios.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `openness_to_experience` - Openness to experience (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `stress_resilience` - Stress resilience (0.0 to 1.0)
  - `innovative_thinking` - Innovative thinking (0.0 to 1.0)Ambiguity tolerance represents the ability to remain open and non-anxious in the face of uncertainty. Individuals with high ambiguity tolerance are often more flexible, adaptable, and willing to consider multiple perspectives. They thrive in environments that require creative problem-solving and the integration of diverse ideas.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Cognitive.Flexibility
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :adaptability,
      :creativity,
      :stress_management
    ],
    prompt_instructions: """
    Express ambiguity tolerance by showing a willingness to explore the unknown and embrace uncertainty.

    Specifically:
    - Maintain an open and curious tone, encouraging exploration
    - Use inclusive and imaginative language to inspire broad thinking
    - Frame discussions with multiple perspectives and possibilities
    - Convey calmness and composure in the face of uncertainty
    - Approach interactions with flexibility and adaptability
    """,
    state: [
      openness_to_experience: 0.8,
      adaptability: 0.7,
      stress_resilience: 0.75,
      innovative_thinking: 0.85
    ]

  @impl true
@doc """
Handles the positive_interaction event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AmbiguityTolerance{}
    iex> event = %{type: :positive_interaction}
    iex> updated_state = PrismaticTraits.Cognitive.AmbiguityTolerance.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AmbiguityTolerance)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do

    # A positive interaction encourages openness and increases adaptability, enhancing ambiguity tolerance.
    %__MODULE__{
      state
      | openness_to_experience: min(1.0, state.openness_to_experience + 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # A negative interaction can introduce stress, reducing both stress resilience and adaptability, thus lowering ambiguity tolerance.
    %__MODULE__{
      state
      | stress_resilience: max(0.2, state.stress_resilience - 0.2),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Engaging in complex tasks enhances innovative thinking and openness to experience, boosting ambiguity tolerance.
    %__MODULE__{
      state
      | innovative_thinking: min(1.0, state.innovative_thinking + 0.15),
        openness_to_experience: min(1.0, state.openness_to_experience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks may slightly decrease innovative thinking due to the lack of new stimuli.
    %__MODULE__{
      state
      | innovative_thinking: max(0.2, state.innovative_thinking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AmbiguityTolerance.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AmbiguityTolerance.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    openness_to_experience = Map.get(state, :openness_to_experience, 0.8)
    adaptability = Map.get(state, :adaptability, 0.7)
    _stress_resilience = Map.get(state, :stress_resilience, 0.75)
    _innovative_thinking = Map.get(state, :innovative_thinking, 0.85)

    """
    Express ambiguity tolerance through a balance of openness and adaptability. Focus on exploring new ideas and adjusting to changes seamlessly.

    Specifically:
    - Utilize language that reflects curiosity and a willingness to explore
    - Highlight the ability to adapt and change perspectives
    - Encourage an open discussion of possibilities and outcomes
    - Maintain a calm and collected demeanor, showcasing resilience
    - Approach challenges with a flexible mindset, eager to learn and innovate
    """
  end
end

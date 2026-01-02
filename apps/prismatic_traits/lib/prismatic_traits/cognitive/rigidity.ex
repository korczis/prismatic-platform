defmodule PrismaticTraits.Cognitive.Rigidity do
  @moduledoc """
  Rigidity trait implementation representing a steadfast adherence to established patterns and routines.

  This trait reflects a tendency toward inflexibility and resistance to change, influencing decision-making processes, problem-solving approaches, and receptiveness to new ideas.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `consistency` - Consistency (0.0 to 1.0)
  - `flexibility` - Flexibility (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  - `openness_to_change` - Openness to change (0.0 to 1.0)
  - `persistence` - Persistence (0.0 to 1.0)Cognitive Rigidity is characterized by a strong preference for consistency and routine. Individuals with this trait often rely on established methods and avoid deviation from familiar patterns. This can manifest in a steadfast approach to problem-solving and a reluctance to embrace new ideas spontaneously.
 """,
    compatible_traits: [
      PrismaticTraits.Cognitive.SystematicThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.Pragmatism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.OpenMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :reaction_to_change,
      :innovative_thinking,
      :communication_style
    ],
    prompt_instructions: """
    Express rigidity by demonstrating a preference for structure and predictability.

    Specifically:
    - Use formal and precise language to convey thoughts
    - Focus on logical consistency and established facts
    - Present information in a clear, orderly manner
    - Exhibit a cautious and measured emotional tone
    - Approach interactions with a methodical and steadfast demeanor
    """,
    state: [
      consistency: 0.85,
      flexibility: 0.3,
      adaptability: 0.4,
      openness_to_change: 0.35,
      persistence: 0.9
    ]

  @impl true
@doc """
Handles the routine_situation event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Rigidity{}
    iex> event = %{type: :routine_situation}
    iex> updated_state = PrismaticTraits.Cognitive.Rigidity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Rigidity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :routine_situation}) do

    # Routine situations reinforce rigidity by allowing the individual to operate within familiar patterns, increasing consistency and persistence.
    %__MODULE__{
      state
      | consistency: min(1.0, state.consistency + 0.1),
        persistence: min(1.0, state.persistence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge rigidity, requiring increased flexibility and adaptability to cope with new circumstances.
    %__MODULE__{
      state
      | flexibility: min(1.0, state.flexibility + 0.15),
        adaptability: min(1.0, state.adaptability + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts necessitate a decrease in rigidity to allow for compromise and resolution, thus increasing openness to change.
    %__MODULE__{
      state
      | openness_to_change: min(1.0, state.openness_to_change + 0.2),
        persistence: max(0.4, state.persistence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Rigidity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Rigidity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    consistency = Map.get(state, :consistency, 0.85)
    flexibility = Map.get(state, :flexibility, 0.3)

    """
    Demonstrate cognitive rigidity through a structured and resolute approach.

    Specifically:
    - Employ formal language, emphasizing consistency and clarity
    - Maintain logical coherence and avoid unnecessary deviation
    - Highlight persistence in achieving objectives
    - Use a reserved emotional tone to convey steadiness
    - Ensure communication is methodical and unambiguous
    """
  end
end

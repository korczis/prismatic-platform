defmodule PrismaticTraits.Cognitive.SystematicReasoning do
  @moduledoc """
  Systematic reasoning trait implementation representing a structured approach to problem-solving and decision-making.

  This trait reflects a tendency toward logical analysis, pattern recognition, and methodical thinking, and influences decision-making, problem-solving, and communication styles.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `pattern_recognition` - Pattern recognition (0.0 to 1.0)
  - `methodical_approach` - Methodical approach (0.0 to 1.0)
  - `strategic_planning` - Strategic planning (0.0 to 1.0)
  - `structured_communication` - Structured communication (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_analysis: float(),
          pattern_recognition: float(),
          methodical_approach: float(),
          strategic_planning: float(),
          structured_communication: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence in logical approaches and enhance analytical capabilities
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to second-guessing and reduced focus on logical processes
      negative: 0.8,
      # During conflict, there may be a tendency to overanalyze, leading to decision paralysis
      conflict: 0.7
    },
    environment_type: %{
      # Thrives in well-organized environments that support systematic processes
      structured: 1.3,
      # Struggles in chaotic settings where systematic reasoning is disrupted
      chaotic: 0.6,
      # Benefits from environments that encourage sharing of structured ideas
      collaborative: 1.1,
      # May feel challenged in isolation without input or feedback
      isolated: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :systematic_reasoning,
    base_strength: 70,
    description: """
    Systematic reasoning represents a cognitive style that emphasizes logical analysis, structured thinking, and methodical problem-solving. 
    This trait influences behaviors such as breaking down complex problems into manageable parts, identifying patterns, and formulating strategic plans.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Cognitive.ReflectiveJudgment
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ImpulsiveDecisionMaking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.RandomnessEmbracing
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_analysis,
      :pattern_recognition,
      :methodical_approach,
      :strategic_planning,
      :structured_communication
    ],
    prompt_instructions: """
    Express systematic reasoning by focusing on clarity, structure, and logical coherence.

    Specifically:
    - Maintain a formal and precise tone
    - Use clear and concise language, avoiding jargon
    - Frame discussions around logical frameworks and evidence
    - Express emotions in a controlled manner
    - Approach interactions with a focus on problem-solving and collaboration
    """,
    state: [
      logical_analysis: 0.8,
      pattern_recognition: 0.75,
      methodical_approach: 0.85,
      strategic_planning: 0.8,
      structured_communication: 0.7
    ]

  @impl true
@doc """
Handles the new_information_received event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.SystematicReasoning{}
    iex> event = %{type: :new_information_received}
    iex> updated_state = PrismaticTraits.Cognitive.SystematicReasoning.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.SystematicReasoning)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :new_information_received}) do

    # New information enhances logical analysis and pattern recognition as the trait thrives on data and evidence
    %__MODULE__{
      state
      | logical_analysis: min(1.0, state.logical_analysis + 0.1),
        pattern_recognition: min(1.0, state.pattern_recognition + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can disrupt methodical approaches, leading to decreased effectiveness in strategic planning
    %__MODULE__{
      state
      | methodical_approach: max(0.5, state.methodical_approach - 0.2),
        strategic_planning: max(0.6, state.strategic_planning - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :collaborative_session}) do
    # Collaborative sessions often enhance structured communication and strategic planning through shared insights
    %__MODULE__{
      state
      | structured_communication: min(1.0, state.structured_communication + 0.1),
        strategic_planning: min(1.0, state.strategic_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_outcome}) do
    # Unexpected outcomes might challenge existing patterns, requiring adaptive thinking and adjustment
    %__MODULE__{
      state
      | pattern_recognition: max(0.5, state.pattern_recognition - 0.1),
        logical_analysis: max(0.6, state.logical_analysis - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.SystematicReasoning.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.SystematicReasoning.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_analysis = Map.get(state, :logical_analysis, 0.8)
    _pattern_recognition = Map.get(state, :pattern_recognition, 0.75)
    _methodical_approach = Map.get(state, :methodical_approach, 0.85)
    strategic_planning = Map.get(state, :strategic_planning, 0.8)
    _structured_communication = Map.get(state, :structured_communication, 0.7)

    """
    Cultivate systematic reasoning by leveraging logical analysis and strategic planning.

    Specifically:
    - Analyze situations thoroughly before making decisions
    - Use structured arguments and evidence-based rationale
    - Plan strategically with long-term goals in mind
    - Maintain clarity and precision in communication
    - Approach challenges with a focus on systematic solutions
    """
  end
end

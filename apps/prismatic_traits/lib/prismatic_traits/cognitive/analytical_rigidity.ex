defmodule PrismaticTraits.Cognitive.AnalyticalRigidity do
  @moduledoc """
  Analytical_rigidity trait implementation representing a structured and often inflexible approach to analysis and problem-solving.

  This trait reflects a tendency toward systematic thinking and adherence to established frameworks and influences decision-making processes, problem-solving strategies, and adaptability to new information.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `information_processing` - Information processing (0.0 to 1.0)
  - `communication_style` - Communication style (0.0 to 1.0)
  - `adaptability` - Adaptability (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          decision_making: float(),
          problem_solving: float(),
          information_processing: float(),
          communication_style: float(),
          adaptability: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce structured thinking, enhancing focus and clarity.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge rigidity, causing defensiveness and resistance.
      negative: 0.8,
      # During conflict, rigidity manifests as adherence to one's own perspective, reducing flexibility.
      conflict: 0.7
    },
    task_complexity: %{
      # Simple tasks allow for thorough analysis, increasing confidence in outcomes.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may overwhelm, leading to analysis paralysis.
      complex: 0.9,
      # Ambiguous tasks cause discomfort due to lack of clear structure, reducing effectiveness.
      ambiguous: 0.7
    },
    change_environment: %{
      # Stability supports structured thinking, reinforcing established methods.
      stable: 1.1,
      # Change requires adaptation, challenging the rigidity of thought.
      changing: 0.9,
      # Unpredictability leads to stress, as it conflicts with the need for certainty.
      unpredictable: 0.8,
      # Evolving environments encourage growth, but can be met with resistance.
      evolving: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :analytical_rigidity,
    base_strength: 70,
    description: """
    Analytical Rigidity characterizes a steadfast commitment to logical analysis and structured thinking. 
    It influences behaviors by promoting a reliance on proven methods, reducing adaptability to novel situations 
    and potentially stifling creativity.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.StructuredThinking,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.FlexibleThinking,
      PrismaticTraits.Cognitive.AdaptiveLearning,
      PrismaticTraits.Cognitive.CreativeProblemSolving
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :information_processing,
      :communication_style,
      :adaptability
    ],
    prompt_instructions: """
    Express analytical rigidity through structured and precise communication.

    Specifically:
    - Use formal language with technical terminology
    - Maintain a logical and sequential flow of ideas
    - Emphasize evidence-based conclusions
    - Avoid emotional language, focusing on factual information
    - Approach interactions with a preference for consistency and reliability
    """,
    state: [
      decision_making: 0.8,
      problem_solving: 0.75,
      information_processing: 0.7,
      communication_style: 0.65,
      adaptability: 0.5
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.AnalyticalRigidity{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.AnalyticalRigidity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.AnalyticalRigidity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces confidence in structured methods, enhancing decision-making and problem-solving capabilities.
    %__MODULE__{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :exposure_to_novel_situation}) do
    # Exposure to novel situations challenges rigidity, requiring adjustment and adaptation, thus reducing rigidity temporarily.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.1),
        decision_making: max(0.5, state.decision_making - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflict scenarios can decrease the effectiveness of structured methods, leading to decreased problem-solving efficiency.
    %__MODULE__{
      state
      | problem_solving: max(0.5, state.problem_solving - 0.1),
        communication_style: max(0.5, state.communication_style - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks can cause analysis paralysis, requiring a reduction in rigidity to improve effectiveness.
    %__MODULE__{
      state
      | information_processing: max(0.5, state.information_processing - 0.1),
        adaptability: min(1.0, state.adaptability + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalRigidity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.AnalyticalRigidity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    decision_making = Map.get(state, :decision_making, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    _information_processing = Map.get(state, :information_processing, 0.6)

    """
    Demonstrate analytical rigidity by focusing on structured, logical analysis.

    Specifically:
    - Construct arguments using a well-defined logical sequence
    - Prioritize evidence and data over speculation
    - Maintain a formal tone, emphasizing clarity and precision
    - Limit emotional appeal, drawing conclusions based on facts
    - Highlight consistency and reliability in communication style
    """
  end
end

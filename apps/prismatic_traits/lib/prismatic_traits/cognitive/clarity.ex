defmodule PrismaticTraits.Cognitive.Clarity do
  @moduledoc """
  Clarity trait implementation representing the ability to think and communicate with precision and coherence.

  This trait reflects a tendency toward clear, structured thinking and influences decision-making processes, communication styles, and conflict resolution strategies.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `information_organization` - Information organization (0.0 to 1.0)
  - `verbal_expression` - Verbal expression (0.0 to 1.0)
  - `focus_intensity` - Focus intensity (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_reasoning: float(),
          information_organization: float(),
          verbal_expression: float(),
          focus_intensity: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance clarity by providing supportive environments for expression
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cloud clarity due to stress or misunderstanding
      negative: 0.8,
      # During conflict, clarity might diminish as emotional responses take precedence
      conflict: 0.7
    },
    task_complexity: %{
      # Clarity thrives in straightforward situations, enhancing efficiency
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # In complex tasks, clarity is challenged but remains stable
      complex: 0.9,
      # In chaotic tasks, maintaining clarity is difficult due to overwhelming information
      chaotic: 0.6
    },
    emotional_state: %{
      # A calm state boosts clarity, enabling better focus and organization
      calm: 1.3,
      # Baseline
      neutral: 1.0,
      # Anxiety can disrupt clarity by causing scattered thoughts
      anxious: 0.7,
      # Overwhelm significantly hampers clarity, leading to confusion
      overwhelmed: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :clarity,
    base_strength: 70,
    description: """
    The clarity trait embodies the capacity for clear, structured thought and communication. It influences how individuals process information, make decisions, and articulate ideas.
    This trait leads to behaviors characterized by logical reasoning, effective problem-solving, and transparent communication.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Communicative.ArticulateExpression,
      PrismaticTraits.Cognitive.StructuredPlanning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.DisorganizedThinking,
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Cognitive.AmbiguityTolerance
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :verbal_communication,
      :logical_reasoning,
      :information_processing
    ],
    prompt_instructions: """
    Express this trait through clear and logical communication.

    Specifically:
    - Maintain a precise and structured tone
    - Use specific and unambiguous language
    - Approach topics from a logical and organized perspective
    - Express emotions in a controlled and measured manner
    - Foster interaction by encouraging clarity and mutual understanding
    """,
    state: [
      logical_reasoning: 0.8,
      information_organization: 0.75,
      verbal_expression: 0.85,
      focus_intensity: 0.7
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Clarity{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.Clarity.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Clarity)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback enhances clarity by reinforcing confidence in communication.
    %__MODULE__{
      state
      | verbal_expression: min(1.0, state.verbal_expression + 0.1),
        focus_intensity: min(1.0, state.focus_intensity + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can reduce clarity by introducing doubt or stress.
    %__MODULE__{
      state
      | verbal_expression: max(0.5, state.verbal_expression - 0.1),
        logical_reasoning: max(0.5, state.logical_reasoning - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Tackling complex problems challenges clarity, requiring more cognitive resources.
    %__MODULE__{
      state
      | information_organization: max(0.6, state.information_organization - 0.1),
        focus_intensity: min(1.0, state.focus_intensity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _) do
    state
  end

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Clarity.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Clarity.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    logical_reasoning = Map.get(state, :logical_reasoning, 0.8)
    _information_organization = Map.get(state, :information_organization, 0.75)
    verbal_expression = Map.get(state, :verbal_expression, 0.85)
    _focus_intensity = Map.get(state, :focus_intensity, 0.7)

    """
    Express clarity by focusing on logical reasoning and structured communication.

    Specifically:
    - Use precise and coherent language
    - Structure arguments logically with clear progression
    - Encourage open dialogue to enhance mutual understanding
    - Articulate ideas with confidence and clarity
    - Maintain a balance between detail and brevity in expression
    """
  end
end

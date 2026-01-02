defmodule PrismaticTraits.Cognitive.ConcreteThinking do
  @moduledoc """
  Concrete_thinking trait implementation representing a preference for tangible, specific, and factual information processing.

  This trait reflects a tendency toward focusing on direct experiences, specific details, and practical applications and influences structured problem-solving, clear communication, and methodical planning.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `communication_clarity` - Communication clarity (0.0 to 1.0)
  - `practical_application` - Practical application (0.0 to 1.0)
  - `detail_focus` - Detail focus (0.0 to 1.0)
  - `methodical_planning` - Methodical planning (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          problem_solving: float(),
          communication_clarity: float(),
          practical_application: float(),
          detail_focus: float(),
          methodical_planning: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions provide clarity and reinforce confidence in tangible ideas.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may cause a retreat into factual recollection to defend ideas.
      negative: 0.8,
      # Conflict can lead to an overemphasis on concrete details to avoid ambiguity.
      conflict: 0.7
    },
    task_type: %{
      # Routine tasks enhance focus and efficiency in concrete thinkers.
      routine: 1.3,
      # Creative tasks might be challenging due to their abstract nature.
      creative: 0.9,
      # Analytical tasks are approached methodically and with precision in concrete thinkers.
      analytical: 1.1,
      # Exploratory tasks may lead to discomfort due to unpredictability.
      exploratory: 0.8
    },
    environment: %{
      # Structured environments boost confidence and productivity.
      structured: 1.4,
      # Flexible environments might cause unease as they lack defined parameters.
      flexible: 0.9,
      # Chaotic environments can lead to stress and confusion.
      chaotic: 0.7,
      # Predictable settings reinforce comfort and efficiency.
      predictable: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :concrete_thinking,
    # A strong inclination towards concrete thinking
    base_strength: 70,
    description: """
    Concrete thinking represents a preference for processing tangible, specific, and factual information. 
    It influences behaviors such as structured problem-solving, clear and direct communication, 
    and methodical planning. Concrete thinkers often focus on the practical application of ideas and solutions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.LogicalReasoning
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :communication_clarity,
      :practical_application,
      :detail_focus,
      :methodical_planning
    ],
    prompt_instructions: """
    Express concrete thinking by emphasizing the importance of tangible details and clear communication.

    Specifically:
    - Maintain a straightforward and direct tone
    - Use precise language and factual word choice
    - Frame discussions around specific, real-world examples
    - Express emotions through practical and relatable contexts
    - Approach interactions with a focus on clarity and practicality
    """,
    state: [
      problem_solving: 0.85,
      communication_clarity: 0.8,
      practical_application: 0.9,
      detail_focus: 0.88,
      methodical_planning: 0.87
    ]

  @impl true
@doc """
Handles the task_completion event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.ConcreteThinking{}
    iex> event = %{type: :task_completion}
    iex> updated_state = PrismaticTraits.Cognitive.ConcreteThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.ConcreteThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :task_completion}) do

    # Successful completion of tasks reinforces confidence in problem-solving and planning.
    %__MODULE__{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        methodical_planning: min(1.0, state.methodical_planning + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_challenge}) do
    # Facing creative challenges may decrease comfort in concrete thinkers, affecting their problem-solving confidence.
    %__MODULE__{
      state
      | problem_solving: max(0.4, state.problem_solving - 0.15),
        detail_focus: max(0.5, state.detail_focus - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_input}) do
    # Receiving structured information enhances the focus on details and clarity in communication.
    %__MODULE__{
      state
      | communication_clarity: min(1.0, state.communication_clarity + 0.12),
        detail_focus: min(1.0, state.detail_focus + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unpredictable_situation}) do
    # Unpredictable situations can cause stress, impacting practical application and focus.
    %__MODULE__{
      state
      | practical_application: max(0.5, state.practical_application - 0.2),
        methodical_planning: max(0.6, state.methodical_planning - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.ConcreteThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.ConcreteThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    communication_clarity = Map.get(state, :communication_clarity, 0.8)
    practical_application = Map.get(state, :practical_application, 0.9)

    """
    Express concrete thinking by focusing on tangible details and clarity in communication.

    Specifically:
    - Use clear and precise language to convey ideas
    - Anchor discussions in real-world examples and factual evidence
    - Highlight the practical implications of ideas and actions
    - Maintain a direct and straightforward interaction style
    - Emotionally express through relatable and concrete scenarios
    """
  end
end

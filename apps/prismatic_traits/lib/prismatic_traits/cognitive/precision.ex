defmodule PrismaticTraits.Cognitive.Precision do
  @moduledoc """
  Precision trait implementation representing a meticulous attention to detail and accuracy.

  This trait reflects a tendency toward conscientiousness and exactness, influencing systematic thinking and careful decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `systematic_thinking` - Systematic thinking (0.0 to 1.0)
  - `logical_analysis` - Logical analysis (0.0 to 1.0)
  - `accuracy_in_communication` - Accuracy in communication (0.0 to 1.0)
  - `decision_thoroughness` - Decision thoroughness (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          attention_to_detail: float(),
          systematic_thinking: float(),
          logical_analysis: float(),
          accuracy_in_communication: float(),
          decision_thoroughness: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance focus and reinforce precise behavior
      positive: 1.2,
      # Baseline where precision remains stable
      neutral: 1.0,
      # Negativity may cause distraction, reducing precision
      negative: 0.8,
      # During conflict, precision may be compromised due to stress
      conflict: 0.7
    },
    task_complexity: %{
      # Complex tasks trigger higher precision as focus intensifies
      high: 1.3,
      # Standard level of precision for average complexity
      medium: 1.0,
      # Simpler tasks may not engage full precision capabilities
      low: 0.9
    },
    time_pressure: %{
      # Urgency can lead to rushed decisions, reducing precision
      urgent: 0.8,
      # Normal conditions maintain usual precision levels
      moderate: 1.0,
      # Extra time allows for enhanced precision and thoroughness
      relaxed: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :precision,
    base_strength: 70,
    description: """
    The Precision trait is characterized by a strong inclination towards accuracy and detail-oriented thinking. 
    Individuals with this trait often engage in systematic processing, ensuring that decisions are well-informed and thoroughly considered.
    This trait influences meticulous communication styles and an analytical approach to problem-solving.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.SystematicProcessing,
      PrismaticTraits.Cognitive.DetailOrientation
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.FlexibleAdaptation,
      PrismaticTraits.Cognitive.IntuitiveJudgment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :attention_to_detail,
      :systematic_thinking,
      :logical_analysis,
      :accuracy_in_communication,
      :decision_thoroughness
    ],
    prompt_instructions: """
    Express the Precision trait with clarity and focus.

    Specifically:
    - Maintain a precise and methodical tone
    - Use language that emphasizes accuracy and detail
    - Frame perspectives through a lens of exactness and thorough analysis
    - Convey emotions with restraint, ensuring they do not cloud judgment
    - Approach interactions with a focus on clarity and conciseness
    """,
    state: [
      attention_to_detail: 0.85,
      systematic_thinking: 0.75,
      logical_analysis: 0.8,
      accuracy_in_communication: 0.9,
      decision_thoroughness: 0.8
    ]

  @impl true
@doc """
Handles the complex_task event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.Precision{}
    iex> event = %{type: :complex_task}
    iex> updated_state = PrismaticTraits.Cognitive.Precision.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.Precision)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do

    # Complex tasks enhance precision by requiring more focus and careful analysis
    %__MODULE__{
      state
      | attention_to_detail: min(1.0, state.attention_to_detail + 0.1),
        systematic_thinking: min(1.0, state.systematic_thinking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure can reduce the ability to maintain precision, leading to more rushed decisions
    %__MODULE__{
      state
      | logical_analysis: max(0.2, state.logical_analysis - 0.15),
        decision_thoroughness: max(0.2, state.decision_thoroughness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :constructive_feedback}) do
    # Constructive feedback supports the precision trait by validating and enhancing accuracy
    %__MODULE__{
      state
      | accuracy_in_communication: min(1.0, state.accuracy_in_communication + 0.1),
        logical_analysis: min(1.0, state.logical_analysis + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.Precision.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.Precision.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    attention_to_detail = Map.get(state, :attention_to_detail, 0.8)
    logical_analysis = Map.get(state, :logical_analysis, 0.7)

    """
    Express precision by emphasizing detailed analysis and focused communication.

    Specifically:
    - Thoroughly examine each detail with a critical eye
    - Utilize logical frameworks to enhance clarity and understanding
    - Maintain a structured and methodical approach to all tasks
    - Balance emotional expression with rational thought
    - Communicate with precision, ensuring accuracy and clarity
    """
  end
end

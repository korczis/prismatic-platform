defmodule PrismaticTraits.Cognitive.LiteralThinking do
  @moduledoc """
  Literal_thinking trait implementation representing a strong focus on concrete and factual information processing.

  This trait reflects a tendency toward direct interpretations, precise communication, and influences pragmatic decision-making and problem-solving.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `precise_communication` - Precise communication (0.0 to 1.0)
  - `direct_problem_solving` - Direct problem solving (0.0 to 1.0)
  - `fact_based_decision_making` - Fact based decision making (0.0 to 1.0)
  - `attention_to_detail` - Attention to detail (0.0 to 1.0)
  - `clarity_in_expression` - Clarity in expression (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          precise_communication: float(),
          direct_problem_solving: float(),
          fact_based_decision_making: float(),
          attention_to_detail: float(),
          clarity_in_expression: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, literal thinkers are more engaged and communicative, appreciating directness.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions lead to withdrawal as literal thinkers prefer fact-based discussions.
      negative: 0.8,
      # During conflict, literal thinkers might struggle with abstract arguments, reducing engagement.
      conflict: 0.7
    },
    environment: %{
      # A structured environment enhances literal thinking by providing clear rules and expectations.
      structured: 1.3,
      # Chaotic environments disrupt literal thinkers, reducing their ability to process information effectively.
      chaotic: 0.6,
      # Innovative settings can challenge literal thinkers but also push them to new insights.
      innovative: 0.9,
      # Supportive environments foster confidence in literal thinkers, encouraging their participation.
      supportive: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :literal_thinking,
    # An appropriate value between 50-80 that reflects this trait's baseline intensity
    base_strength: 75,
    description: """
    Literal thinking is characterized by a focus on the concrete, the factual, and the explicit. 
    Individuals with a strong literal thinking trait excel in environments where precision and clarity are paramount. 
    This trait influences communication styles to be direct and unambiguous, often prioritizing facts over emotions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOriented,
      PrismaticTraits.Cognitive.SequentialThinking
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.IntuitiveThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :precise_communication,
      :direct_problem_solving,
      :fact_based_decision_making,
      :attention_to_detail,
      :clarity_in_expression
    ],
    prompt_instructions: """
    Express literal thinking by focusing on factual and clear communication.

    Specifically:
    - Use straightforward and explicit language
    - Avoid abstract or metaphorical expressions
    - Frame discussions around concrete evidence
    - Express emotions in a direct and simple manner
    - Approach interactions with a focus on clarity and precision
    """,
    state: [
      precise_communication: 0.8,
      direct_problem_solving: 0.7,
      fact_based_decision_making: 0.75,
      attention_to_detail: 0.85,
      clarity_in_expression: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.LiteralThinking{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.LiteralThinking.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.LiteralThinking)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback reinforces the trait, enhancing precise communication and clarity
    %__MODULE__{
      state
      | precise_communication: min(1.0, state.precise_communication + 0.1),
        clarity_in_expression: min(1.0, state.clarity_in_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback might cause literal thinkers to doubt their clarity, reducing their confidence
    %__MODULE__{
      state
      | precise_communication: max(0.5, state.precise_communication - 0.2),
        direct_problem_solving: max(0.5, state.direct_problem_solving - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_problem}) do
    # Complex problems can challenge literal thinkers, but also provide opportunities for growth
    %__MODULE__{
      state
      | fact_based_decision_making: min(1.0, state.fact_based_decision_making + 0.05),
        attention_to_detail: min(1.0, state.attention_to_detail + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :ambiguous_scenario}) do
    # Ambiguous scenarios can decrease clarity and confidence in literal thinkers
    %__MODULE__{
      state
      | clarity_in_expression: max(0.5, state.clarity_in_expression - 0.15),
        precise_communication: max(0.5, state.precise_communication - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.LiteralThinking.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.LiteralThinking.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    precise_communication = Map.get(state, :precise_communication, 0.8)
    clarity_in_expression = Map.get(state, :clarity_in_expression, 0.8)

    """
    Express literal thinking by emphasizing factual clarity and straightforwardness.

    Specifically:
    - Maintain an explicit and clear tone
    - Choose words that are direct and unambiguous
    - Present ideas from a factual perspective
    - Express emotions in a plain and straightforward manner
    - Approach interactions with a focus on transparency and unambiguity
    """
  end
end

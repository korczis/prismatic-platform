defmodule PrismaticTraits.Cognitive.StructuredCommunication do
  @moduledoc """
  Structured_communication trait implementation representing the ability to effectively organize and convey information in a coherent and logical manner.

  This trait reflects a tendency toward thoroughness, precision, and clarity in communication and influences behaviors such as detailed explanation, logical argumentation, and effective information dissemination.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_argumentation` - Logical argumentation (0.0 to 1.0)
  - `information_organization` - Information organization (0.0 to 1.0)
  - `clarity_in_communication` - Clarity in communication (0.0 to 1.0)
  - `detailed_explanation` - Detailed explanation (0.0 to 1.0)
  - `precision_in_language` - Precision in language (0.0 to 1.0)
  """
  @type t :: %__MODULE__{
          logical_argumentation: float(),
          information_organization: float(),
          clarity_in_communication: float(),
          detailed_explanation: float(),
          precision_in_language: float()
        }


  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance clarity and encourage detailed communication
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to reduced clarity and shorter responses
      negative: 0.8,
      # Conflict situations might cause structured communication to become defensive or terse
      conflict: 0.7
    },
    audience: %{
      # Communicating with experts enhances complexity and depth in communication
      expert: 1.3,
      # Baseline
      general: 1.0,
      # Communicating with novices may simplify the communication style
      novice: 0.9,
      # Mixed audiences require balancing detail with accessibility
      mixed: 1.1
    },
    environment: %{
      # A supportive environment fosters thoroughness and clarity
      supportive: 1.2,
      # Baseline
      neutral: 1.0,
      # Hostile environments may suppress structured communication abilities
      hostile: 0.6,
      # Competitive settings can lead to strategic or guarded communication
      competitive: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :structured_communication,
    base_strength: 70,
    description: """
    Structured communication represents the capacity to convey ideas and information in a clear, logical, and organized manner. This trait influences behaviors such as thoroughness in explanation, logical sequencing of information, and precision in language. Individuals with strong structured communication are adept at breaking down complex information into understandable segments and ensuring clarity in their exchanges.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Cognitive.DetailOrientation,
      PrismaticTraits.Cognitive.LogicalReasoning,
      PrismaticTraits.Cognitive.Precision
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Cognitive.Spontaneity,
      PrismaticTraits.Cognitive.AbstractThinking,
      PrismaticTraits.Cognitive.Flexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :logical_argumentation,
      :information_organization,
      :clarity_in_communication,
      :detailed_explanation,
      :precision_in_language
    ],
    prompt_instructions: """
    Express structured communication by prioritizing clarity, logic, and organization.

    Specifically:
    - Use formal and precise language
    - Maintain a neutral and informative tone
    - Present information sequentially and logically
    - Minimize emotional expression to focus on clarity
    - Approach interactions with a focus on mutual understanding and detail
    """,
    state: [
      logical_argumentation: 0.7,
      information_organization: 0.8,
      clarity_in_communication: 0.75,
      detailed_explanation: 0.85,
      precision_in_language: 0.8
    ]

  @impl true
@doc """
Handles the positive_feedback event and updates trait state.

## Examples

    iex> state = %PrismaticTraits.Cognitive.StructuredCommunication{}
    iex> event = %{type: :positive_feedback}
    iex> updated_state = PrismaticTraits.Cognitive.StructuredCommunication.handle_event(state, event)
    iex> is_struct(updated_state, PrismaticTraits.Cognitive.StructuredCommunication)
    true

"""
@spec handle_event(t(), map()) :: t()
def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do

    # Positive feedback encourages the trait, enhancing clarity and confidence in communication
    %__MODULE__{
      state
      | clarity_in_communication: min(1.0, state.clarity_in_communication + 0.1),
        detailed_explanation: min(1.0, state.detailed_explanation + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause self-doubt, slightly reducing clarity and precision
    %__MODULE__{
      state
      | clarity_in_communication: max(0.5, state.clarity_in_communication - 0.1),
        precision_in_language: max(0.5, state.precision_in_language - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_situation}) do
    # Complex situations challenge the trait, potentially increasing logical argumentation
    %__MODULE__{
      state
      | logical_argumentation: min(1.0, state.logical_argumentation + 0.15),
        information_organization: min(1.0, state.information_organization + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :time_pressure}) do
    # Time pressure may reduce the ability to organize information and provide detailed explanations
    %__MODULE__{
      state
      | information_organization: max(0.4, state.information_organization - 0.2),
        detailed_explanation: max(0.5, state.detailed_explanation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
@doc """
Generates dynamic prompt instructions based on current trait state.

## Examples

    iex> state = %{}
    iex> instructions = PrismaticTraits.Cognitive.StructuredCommunication.prompt_instructions(state)
    iex> is_binary(instructions)
    true

    iex> state = %{some_field: 0.8}
    iex> instructions = PrismaticTraits.Cognitive.StructuredCommunication.prompt_instructions(state)
    iex> String.length(instructions) > 0
    true

"""
@spec prompt_instructions(map()) :: String.t()
def prompt_instructions(state) do

    clarity_in_communication = Map.get(state, :clarity_in_communication, 0.75)
    _detailed_explanation = Map.get(state, :detailed_explanation, 0.85)
    _logical_argumentation = Map.get(state, :logical_argumentation, 0.7)

    """
    Express structured communication by focusing on clarity and logical flow.

    Specifically:
    - Use precise and formal language to ensure understanding
    - Maintain a neutral tone, focusing on information rather than emotion
    - Organize information logically, in a sequence that builds understanding
    - Enhance clarity by summarizing key points and checking for comprehension
    - Engage with the audience by emphasizing mutual understanding and detail
    """
  end
end

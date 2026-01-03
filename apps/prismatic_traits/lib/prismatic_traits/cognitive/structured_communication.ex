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
  - `precision_in_language` - Precision in language (0.0 to 1.0)Structured communication represents the capacity to convey ideas and information in a clear, logical, and organized manner. This trait influences behaviors such as thoroughness in explanation, logical sequencing of information, and precision in language. Individuals with strong structured communication are adept at breaking down complex information into understandable segments and ensuring clarity in their exchanges.
  """

  use PrismaticTraits.TraitBehaviour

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
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback encourages the trait, enhancing clarity and confidence in communication
    %{
      state
      | clarity_in_communication: min(1.0, state.clarity_in_communication + 0.1),
        detailed_explanation: min(1.0, state.detailed_explanation + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback can cause self-doubt, slightly reducing clarity and precision
    %{
      state
      | clarity_in_communication: max(0.5, state.clarity_in_communication - 0.1),
        precision_in_language: max(0.5, state.precision_in_language - 0.05)
    }
  end

  def handle_event(state, %{type: :complex_situation}) do
    # Complex situations challenge the trait, potentially increasing logical argumentation
    %{
      state
      | logical_argumentation: min(1.0, state.logical_argumentation + 0.15),
        information_organization: min(1.0, state.information_organization + 0.1)
    }
  end

  def handle_event(state, %{type: :time_pressure}) do
    # Time pressure may reduce the ability to organize information and provide detailed explanations
    %{
      state
      | information_organization: max(0.4, state.information_organization - 0.2),
        detailed_explanation: max(0.5, state.detailed_explanation - 0.15)
    }
  end

  def handle_event(state, _), do: state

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

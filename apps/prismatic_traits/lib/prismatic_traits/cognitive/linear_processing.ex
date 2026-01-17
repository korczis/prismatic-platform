defmodule PrismaticTraits.Cognitive.LinearProcessing do
  @moduledoc """
  Linear_processing trait implementation representing a structured and sequential approach to cognitive tasks.

  This trait reflects a tendency toward methodical thinking, emphasizing step-by-step processes and logical progression. It influences behaviors such as structured problem-solving and a preference for clear, linear narratives.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the task_completion event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.LinearProcessing{}
      iex> event = %{type: :task_completion}
      iex> updated_state = PrismaticTraits.Cognitive.LinearProcessing.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.LinearProcessing)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :task_completion}) do
    # Completing a task boosts confidence in methodical approach, enhancing problem-solving and logical reasoning
    %{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.1),
        logical_reasoning: min(1.0, state.logical_reasoning + 0.05)
    }
  end

  def handle_event(state, %{type: :unexpected_outcome}) do
    # An unexpected outcome can challenge the predictability desired by linear processors, reducing confidence
    %{
      state
      | structured_communication: max(0.2, state.structured_communication - 0.1),
        sequential_thinking: max(0.2, state.sequential_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :information_overload}) do
    # Overload of information disrupts order, impacting detail recognition and sequential thinking
    %{
      state
      | detail_recognition: max(0.2, state.detail_recognition - 0.15),
        sequential_thinking: max(0.2, state.sequential_thinking - 0.2)
    }
  end

  def handle_event(state, %{type: :successful_planning}) do
    # Successful planning reinforces the value of a linear approach, boosting confidence in sequential thinking
    %{
      state
      | sequential_thinking: min(1.0, state.sequential_thinking + 0.1),
        problem_solving: min(1.0, state.problem_solving + 0.05)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.LinearProcessing.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.LinearProcessing.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    _logical_reasoning = Map.get(state, :logical_reasoning, 0.65)

    """
    Express linear_processing by emphasizing methodical and sequential thinking.

    Specifically:
    - Present arguments with logical progression and clarity
    - Focus on structured and detail-oriented communication
    - Maintain a calm and precise tone in addressing complex issues
    - Encourage orderly discussions that prioritize logical flow and coherence
    - Utilize methodical language that supports a linear problem-solving approach
    """
  end
end

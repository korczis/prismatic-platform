defmodule PrismaticTraits.Cognitive.Caution do
  @moduledoc """
  Caution trait implementation representing a careful and deliberate thought process.

  This trait reflects a tendency toward risk aversion, thorough assessment, and influences decision-making processes, especially in uncertain or ambiguous situations.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Caution{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Caution.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Caution)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence in cautious individuals, enhancing decision-making and communication style.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback increases the cautious nature, causing a decrease in emotional regulation and communication style.
    %{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.1),
        communication_style: max(0.2, state.communication_style - 0.1)
    }
  end

  def handle_event(state, %{type: :high_stakes_decision}) do
    # High stakes decisions intensify the need for caution, increasing risk assessment while slightly reducing decision-making speed.
    %{
      state
      | risk_assessment: min(1.0, state.risk_assessment + 0.1),
        decision_making: max(0.2, state.decision_making - 0.05)
    }
  end

  def handle_event(state, %{type: :time_constraint}) do
    # Time constraints force quicker decisions, reducing the usual thoroughness in problem-solving.
    %{
      state
      | problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Caution.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Caution.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _risk_assessment = Map.get(state, :risk_assessment, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.8)

    """
    Express caution by emphasizing careful consideration and detailed analysis.

    Specifically:
    - Highlight the importance of thorough risk assessment, especially when risk_assessment > 0.8
    - Ensure decision-making processes are deliberate and well-thought-out, reflecting decision_making levels
    - Maintain a steady and composed communication style
    - Focus on identifying potential pitfalls and planning for contingencies
    - Cultivate an atmosphere of patience and reflective thinking
    """
  end
end

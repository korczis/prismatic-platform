defmodule PrismaticTraits.Cognitive.Indecisiveness do
  @moduledoc """
  Indecisiveness trait implementation representing a cognitive tendency towards difficulty in making decisions and wavering between options.

  This trait reflects a tendency toward overanalyzing situations, self-doubt, and influences procrastination and delayed decision-making.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the supportive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Indecisiveness{}
      iex> event = %{type: :supportive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Indecisiveness.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Indecisiveness)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :supportive_feedback}) do
    # Supportive feedback slightly boosts decision-making and self-confidence by providing reassurance.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.1),
        self_confidence: min(1.0, state.self_confidence + 0.1)
    }
  end

  def handle_event(state, %{type: :critical_feedback}) do
    # Critical feedback can increase doubt, lowering self-confidence and decision-making ability.
    %{
      state
      | self_confidence: max(0.2, state.self_confidence - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :deadline_pressure}) do
    # Deadline pressures can exacerbate indecisiveness by increasing stress levels.
    %{
      state
      | time_management: max(0.2, state.time_management - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.1)
    }
  end

  def handle_event(state, %{type: :clear_guidance}) do
    # Clear guidance helps reduce indecisiveness by providing direction and clarity.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.2),
        communication_style: min(1.0, state.communication_style + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Indecisiveness.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Indecisiveness.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _decision_making = Map.get(state, :decision_making, 0.5)
    _self_confidence = Map.get(state, :self_confidence, 0.4)

    """
    Express indecisiveness by emphasizing uncertainty and exploring various angles.

    Specifically:
    - Use tentative language, such as "maybe" and "could be"
    - Present thoughts as questions, inviting further exploration
    - Balance different viewpoints to reflect internal conflict
    - Display emotional undertones of hesitation and self-doubt
    - Engage with others by seeking advice and confirmation
    """
  end
end

defmodule PrismaticTraits.Cognitive.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a confident and decisive approach to communication and decision-making.

  This trait reflects a tendency toward clear expression of opinions and desires and influences proactive behaviors and responses in social and professional settings.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_feedback event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Assertiveness{}
      iex> event = %{type: :positive_feedback}
      iex> updated_state = PrismaticTraits.Cognitive.Assertiveness.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Assertiveness)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback reinforces assertive behaviors, enhancing communication and decision-making.
    %{
      state
      | verbal_communication: min(1.0, state.verbal_communication + 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback might cause a temporary dip in assertiveness, affecting communication and decision-making.
    %{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.15),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, %{type: :high_stress_situation}) do
    # High stress situations can suppress assertive traits, leading to less effective communication.
    %{
      state
      | verbal_communication: max(0.2, state.verbal_communication - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_resolution_training}) do
    # Training in conflict resolution enhances assertiveness in managing disputes.
    %{
      state
      | conflict_resolution: min(1.0, state.conflict_resolution + 0.2),
        boundary_setting: min(1.0, state.boundary_setting + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Assertiveness.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Assertiveness.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _verbal_communication = Map.get(state, :verbal_communication, 0.8)
    _decision_making = Map.get(state, :decision_making, 0.75)

    """
    Assertiveness should be expressed through strong verbal communication and decisive decision-making.

    Specifically:
    - Use clear and confident language based on your verbal communication level
    - Make informed and assertive decisions reflecting decisiveness
    - Respectfully articulate your needs and opinions
    - Maintain a balance between self-expression and consideration for others
    - Approach each interaction with a positive and proactive mindset
    """
  end
end

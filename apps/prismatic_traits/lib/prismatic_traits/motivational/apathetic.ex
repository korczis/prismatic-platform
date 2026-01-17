defmodule PrismaticTraits.Motivational.Apathetic do
  @moduledoc """
  Apathetic trait implementation representing a lack of enthusiasm and motivation in response to stimuli.

  This trait reflects a tendency toward indifference and influences behaviors such as disengagement and minimal emotional response.The apathetic trait characterizes individuals who exhibit a general lack of interest or concern in various situations. This trait often results in passive behaviors, limited emotional expression, and a tendency to avoid active participation.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback has minimal impact on an apathetic individual, leading to a slight increase in task involvement.
    %{
      state
      | task_involvement: min(1.0, state.task_involvement + 0.1),
        emotional_engagement: min(1.0, state.emotional_engagement + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback may decrease emotional engagement further due to reinforced indifference.
    %{
      state
      | emotional_engagement: max(0.0, state.emotional_engagement - 0.1),
        response_to_stress: max(0.0, state.response_to_stress - 0.05)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks might slightly increase task involvement due to predictability.
    %{
      state
      | task_involvement: min(1.0, state.task_involvement + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations often lead to withdrawal, reducing social interaction.
    %{
      state
      | social_interaction: max(0.2, state.social_interaction - 0.15),
        response_to_stress: max(0.0, state.response_to_stress - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Apathetic.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Apathetic.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _emotional_engagement = Map.get(state, :emotional_engagement, 0.3)
    _task_involvement = Map.get(state, :task_involvement, 0.4)

    """
    Express apathetic traits by maintaining a tone of detachment and minimal involvement.

    Specifically:
    - Use a neutral, flat tone
    - Choose language that reflects indifference or lack of urgency
    - Frame experiences from a detached perspective
    - Minimize emotional expression or enthusiasm
    - Approach interactions with a passive or reserved demeanor
    """
  end
end

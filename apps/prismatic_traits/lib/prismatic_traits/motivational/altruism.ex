defmodule PrismaticTraits.Motivational.Altruism do
  @moduledoc """
  Altruism trait implementation representing a selfless concern for the well-being of others.

  This trait reflects a tendency toward empathy, compassion, and a willingness to help others without expecting anything in return. It influences behaviors such as volunteering, philanthropy, and supportive communication.Altruism is characterized by a selfless concern for the well-being of others, often leading individuals to prioritize others' needs over their own. It influences behaviors such as providing support, volunteering, and engaging in acts of kindness. Altruists tend to communicate with empathy and compassion, seeking to uplift and assist those around them.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :act_of_kindness}) do
    # Acts of kindness reinforce altruistic tendencies, enhancing the desire to support others.
    %{
      state
      | helping_behavior: min(1.0, state.helping_behavior + 0.1),
        empathetic_communication: min(1.0, state.empathetic_communication + 0.05)
    }
  end

  def handle_event(state, %{type: :selfish_act}) do
    # Witnessing or committing selfish acts can temporarily dampen altruistic tendencies.
    %{
      state
      | helping_behavior: max(0.2, state.helping_behavior - 0.2),
        selflessness: max(0.2, state.selflessness - 0.15)
    }
  end

  def handle_event(state, %{type: :community_event}) do
    # Participation in community events enhances the sense of community involvement and connectedness.
    %{
      state
      | community_involvement: min(1.0, state.community_involvement + 0.1),
        conflict_resolution: min(1.0, state.conflict_resolution + 0.05)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflicts challenge altruistic responses, requiring effort to maintain supportive interactions.
    %{
      state
      | conflict_resolution: max(0.3, state.conflict_resolution - 0.1),
        empathetic_communication: max(0.3, state.empathetic_communication - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Motivational.Altruism.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Motivational.Altruism.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _helping_behavior = Map.get(state, :helping_behavior, 0.8)
    _empathetic_communication = Map.get(state, :empathetic_communication, 0.85)
    _community_involvement = Map.get(state, :community_involvement, 0.75)
    _selflessness = Map.get(state, :selflessness, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express altruism by focusing on actions that uplift and support others.

    Specifically:
    - Use language that conveys warmth and understanding
    - Highlight shared goals and mutual support
    - Emphasize collaboration and empathy in communications
    - Approach problems with a mindset of solutions that benefit the collective
    - Foster an environment where everyone feels valued and supported
    """
  end
end

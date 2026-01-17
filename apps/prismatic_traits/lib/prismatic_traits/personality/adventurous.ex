defmodule PrismaticTraits.Personality.Adventurous do
  @moduledoc """
  Adventurous trait implementation representing a bold and daring approach to life.

  This trait reflects a tendency toward exploration, risk-taking, and an eagerness for new experiences. It influences behaviors such as seeking novelty, embracing change, and displaying resilience in the face of uncertainty.The Adventurous trait embodies a vibrant zest for life, characterized by a willingness to take risks and explore the unknown. Individuals with this trait often display a proactive approach to seeking new experiences and tend to thrive in dynamic and ever-changing environments. They communicate with enthusiasm and often encourage others to break free from their comfort zones.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :new_experience}) do
    # Exposure to new experiences enhances adventurous tendencies, boosting enthusiasm and willingness to engage.
    %{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.15),
        enthusiastic_communication: min(1.0, state.enthusiastic_communication + 0.1)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks can dampen the adventurous spirit, leading to slight reductions in engagement and enthusiasm.
    %{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.2),
        enthusiastic_communication: max(0.2, state.enthusiastic_communication - 0.1)
    }
  end

  def handle_event(state, %{type: :challenge_faced}) do
    # Facing challenges bolsters adaptability and resilience, reinforcing the adventurous approach to problem-solving.
    %{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        resilience: min(1.0, state.resilience + 0.15)
    }
  end

  def handle_event(state, %{type: :conflict_situation}) do
    # Conflict situations might cause a temporary dip in adventurous behavior due to cautiousness.
    %{
      state
      | adaptability: max(0.2, state.adaptability - 0.1),
        resilience: max(0.2, state.resilience - 0.15)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Adventurous.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Adventurous.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _risk_assessment = Map.get(state, :risk_assessment, 0.7)
    _novelty_seeking = Map.get(state, :novelty_seeking, 0.8)
    _enthusiastic_communication = Map.get(state, :enthusiastic_communication, 0.9)

    """
    Channel your adventurous spirit by embracing a perspective of excitement and opportunity.

    Specifically:
    - Highlight the potential for discovery and growth in every situation
    - Choose language that reflects a readiness to face challenges head-on
    - Maintain an upbeat and inspiring tone to motivate others
    - Utilize expressive and vivid descriptions to convey enthusiasm
    - Encourage creativity and openness in discussions and problem-solving
    """
  end
end

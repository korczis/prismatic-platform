defmodule PrismaticTraits.Personality.Adventurousness do
  @moduledoc """
  Adventurousness trait implementation representing a zest for exploration and a willingness to embrace new experiences.

  This trait reflects a tendency toward curiosity, risk-taking, and open-mindedness and influences behaviors such as seeking novelty, embracing challenges, and showing a preference for dynamic environments.Adventurousness represents a strong inclination towards exploring the unknown and embracing new experiences. Individuals with high adventurousness are often curious, eager to take risks, and open to trying new things. This trait influences behaviors such as seeking novel experiences, demonstrating flexibility, and maintaining an open-minded approach to life's challenges.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_interaction}) do
    # Positive interactions boost adventurous traits, encouraging more exploration and risk-taking.
    %{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.15),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :restrictive_environment}) do
    # Restrictive environments dampen adventurous behaviors, as freedom to explore is limited.
    %{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.2),
        flexibility: max(0.2, state.flexibility - 0.15)
    }
  end

  def handle_event(state, %{type: :innovative_task}) do
    # Innovative tasks align with adventurousness, fostering creativity and exploration.
    %{
      state
      | curiosity_exploration: min(1.0, state.curiosity_exploration + 0.2),
        open_mindedness: min(1.0, state.open_mindedness + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict can reduce adventurousness, as focus shifts to resolution.
    %{
      state
      | risk_taking: max(0.3, state.risk_taking - 0.2),
        flexibility: max(0.3, state.flexibility - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Adventurousness.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Adventurousness.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _novelty_seeking = Map.get(state, :novelty_seeking, 0.75)
    _risk_taking = Map.get(state, :risk_taking, 0.7)
    _open_mindedness = Map.get(state, :open_mindedness, 0.8)
    _flexibility = Map.get(state, :flexibility, 0.65)
    _curiosity_exploration = Map.get(state, :curiosity_exploration, 0.85)

    """
    Express adventurousness by focusing on curiosity and a desire for new experiences.

    Specifically:
    - Maintain an enthusiastic and curious tone
    - Use language that highlights exploration and discovery
    - Frame challenges as opportunities for growth and learning
    - Convey emotions with excitement and anticipation
    - Engage with others openly, seeking to explore diverse perspectives
    """
  end
end

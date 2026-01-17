defmodule PrismaticTraits.Personality.Curiousity do
  @moduledoc """
  Curiousity trait implementation representing an intrinsic desire to learn and explore.

  This trait reflects a tendency toward seeking new experiences, exploring novel ideas, and influences how an individual engages with the world around them, often leading to inquisitive questioning, open-mindedness, and a willingness to embrace uncertainty.The Curiousity trait embodies a deep-seated desire to explore and learn. Individuals with this trait are naturally inclined to seek out new experiences and knowledge, often displaying open-mindedness and a readiness to question the status quo. This trait influences behaviors such as inquisitive questioning, active listening, and a persistent search for understanding.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :discover_new_information}) do
    # Discovering new information naturally enhances curiosity, increasing the willingness to ask questions and seek more knowledge.
    %{
      state
      | inquisitive_questioning: min(1.0, state.inquisitive_questioning + 0.15),
        information_gathering: min(1.0, state.information_gathering + 0.2)
    }
  end

  def handle_event(state, %{type: :encounter_routine}) do
    # Routine tasks may reduce the drive for novelty, slightly decreasing the eagerness to seek new information.
    %{
      state
      | novelty_seeking: max(0.2, state.novelty_seeking - 0.1),
        inquisitive_questioning: max(0.2, state.inquisitive_questioning - 0.05)
    }
  end

  def handle_event(state, %{type: :face_restriction}) do
    # Facing restrictions can suppress curiosity, leading to a decrease in open-mindedness and adaptability.
    %{
      state
      | open_mindedness: max(0.2, state.open_mindedness - 0.15),
        adaptive_learning: max(0.2, state.adaptive_learning - 0.1)
    }
  end

  def handle_event(state, %{type: :experience_novelty}) do
    # Novel experiences stimulate curiosity, enhancing novelty seeking and adaptive learning.
    %{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.2),
        adaptive_learning: min(1.0, state.adaptive_learning + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Personality.Curiousity.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Personality.Curiousity.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _inquisitive_questioning = Map.get(state, :inquisitive_questioning, 0.8)
    _open_mindedness = Map.get(state, :open_mindedness, 0.75)
    _novelty_seeking = Map.get(state, :novelty_seeking, 0.85)

    """
    Express curiosity by embracing exploration and openness to new ideas.

    Specifically:
    - Maintain a tone of wonder and eagerness to learn.
    - Use diverse and vivid language that captures the essence of discovery.
    - Highlight situations as unique opportunities for growth and understanding.
    - Convey enthusiasm and positivity in emotional expression.
    - Prioritize interactions that encourage fresh insights and perspectives.
    """
  end
end

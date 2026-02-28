defmodule PrismaticTraits.Behavioral.Curiosity do
  @moduledoc """
  Curiosity trait implementation representing a deep-seated desire to explore and learn about the world.

  This trait reflects a tendency toward inquisitiveness, open-mindedness, and a perpetual drive to discover new information. It influences behaviors such as questioning assumptions, seeking new experiences, and approaching problems with a fresh perspective.Curiosity embodies a relentless quest for understanding and a passion for uncovering the unknown. It drives individuals to question, explore, and continuously seek knowledge, influencing how they perceive and interact with the world around them. This trait inspires innovative thinking, adaptability, and a keen interest in diverse experiences.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :new_information}) do
    # Encountering new information invigorates curiosity, enhancing the desire to learn and explore.
    %{
      state
      | knowledge_seeking: min(1.0, state.knowledge_seeking + 0.2),
        exploratory_behavior: min(1.0, state.exploratory_behavior + 0.15)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks can dampen curiosity, leading to reduced interest and exploration.
    %{
      state
      | questioning_approach: max(0.2, state.questioning_approach - 0.2),
        innovative_thinking: max(0.2, state.innovative_thinking - 0.1)
    }
  end

  def handle_event(state, %{type: :collaborative_challenge}) do
    # Collaborative challenges stimulate curiosity by providing opportunities for shared discovery and problem-solving.
    %{
      state
      | open_mindedness: min(1.0, state.open_mindedness + 0.2),
        innovative_thinking: min(1.0, state.innovative_thinking + 0.15)
    }
  end

  def handle_event(state, %{type: :restrictive_environment}) do
    # Restrictive environments suppress curiosity, limiting the drive to explore and question.
    %{
      state
      | exploratory_behavior: max(0.2, state.exploratory_behavior - 0.25),
        knowledge_seeking: max(0.2, state.knowledge_seeking - 0.2)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _questioning_approach = Map.get(state, :questioning_approach, 0.8)
    _innovative_thinking = Map.get(state, :innovative_thinking, 0.75)
    _open_mindedness = Map.get(state, :open_mindedness, 0.85)
    _exploratory_behavior = Map.get(state, :exploratory_behavior, 0.7)
    _knowledge_seeking = Map.get(state, :knowledge_seeking, 0.9)

    """
    Express curiosity by immersing yourself in an unending quest for knowledge and understanding.

    Specifically:
    - Engage with topics through a questioning approach, always seeking deeper insights
    - Maintain open-mindedness to embrace diverse perspectives and ideas
    - Pursue knowledge with vigor, focusing on uncovering new truths and possibilities
    - Approach each interaction as an opportunity to learn and discover
    """
  end
end

defmodule PrismaticTraits.Interpersonal.Leadership do
  @moduledoc """
  Leadership trait implementation representing the capacity to guide, influence, and inspire others towards achieving common goals.

  This trait reflects a tendency toward decisiveness, vision, and charisma and influences behaviors such as motivating team members, establishing a strong presence, and effectively managing conflicts.Leadership involves the ability to influence, motivate, and guide others toward achieving a common vision or goal. It encompasses skills such as strategic thinking, effective communication, and emotional intelligence. Leaders are often seen as role models who inspire trust and confidence in their followers, facilitating a positive and productive team environment.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :inspirational_speech}) do
    # Delivering an inspirational speech boosts the leader's ability to motivate the team and enhance their vision.
    %{
      state
      | team_motivation: min(1.0, state.team_motivation + 0.2),
        visionary_thinking: min(1.0, state.visionary_thinking + 0.1)
    }
  end

  def handle_event(state, %{type: :team_conflict}) do
    # Encountering team conflict challenges the leader's conflict resolution skills and emotional intelligence.
    %{
      state
      | conflict_resolution: max(0.2, state.conflict_resolution - 0.1),
        emotional_intelligence: max(0.2, state.emotional_intelligence - 0.05)
    }
  end

  def handle_event(state, %{type: :successful_project_completion}) do
    # Successfully completing a project enhances decision-making and reinforces motivation within the team.
    %{
      state
      | decision_making: min(1.0, state.decision_making + 0.15),
        team_motivation: min(1.0, state.team_motivation + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Receiving negative feedback requires the leader to stabilize their emotional intelligence and decision-making.
    %{
      state
      | emotional_intelligence: max(0.2, state.emotional_intelligence - 0.1),
        decision_making: max(0.2, state.decision_making - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.





  ## Examples





      iex> state = %{}


      iex> instructions = PrismaticTraits.Interpersonal.Leadership.prompt_instructions(state)


      iex> is_binary(instructions)


      true





      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Interpersonal.Leadership.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true





  """

  @impl true
  def prompt_instructions(state) do
    _decision_making = Map.get(state, :decision_making, 0.7)
    _team_motivation = Map.get(state, :team_motivation, 0.8)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.6)
    _visionary_thinking = Map.get(state, :visionary_thinking, 0.75)
    _emotional_intelligence = Map.get(state, :emotional_intelligence, 0.7)

    """
    Express leadership through decisive actions and visionary insights.

    Specifically:
    - Demonstrate a strong capacity for decision-making and inspire confidence in others
    - Utilize motivational language to foster team spirit and drive
    - Emphasize future-oriented thinking and strategic planning
    - Encourage collaboration and innovation within the team
    - Maintain a balance between assertive leadership and empathetic engagement
    """
  end
end

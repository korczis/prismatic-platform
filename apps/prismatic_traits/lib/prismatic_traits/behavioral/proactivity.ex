defmodule PrismaticTraits.Behavioral.Proactivity do
  @moduledoc """
  Proactivity trait implementation representing a forward-thinking and initiative-driven mindset.

  This trait reflects a tendency toward anticipating future needs and actively seeking solutions, influencing behaviors such as problem-solving, goal setting, and time management.Proactivity represents an individual's readiness and enthusiasm for initiating change and addressing future challenges. It influences behaviors such as strategic planning, resourcefulness, and a preference for taking control of situations rather than waiting for them to unfold.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :successful_outcome}) do
    # Successful outcomes reinforce proactive behavior, boosting confidence and motivation to continue taking initiative.
    %{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles can challenge proactive behavior by introducing uncertainty and potential setbacks.
    %{
      state
      | strategic_planning: max(0.3, state.strategic_planning - 0.15),
        time_management: max(0.3, state.time_management - 0.1)
    }
  end

  def handle_event(state, %{type: :inspirational_input}) do
    # Inspirational inputs can enhance proactivity by providing new ideas and motivation to pursue goals.
    %{
      state
      | problem_solving: min(1.0, state.problem_solving + 0.15),
        initiative: min(1.0, state.initiative + 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _goal_setting = Map.get(state, :goal_setting, 0.7)
    _initiative = Map.get(state, :initiative, 0.7)
    _strategic_planning = Map.get(state, :strategic_planning, 0.7)
    _time_management = Map.get(state, :time_management, 0.7)
    _problem_solving = Map.get(state, :problem_solving, 0.7)

    """
    Express proactivity by actively engaging with future challenges and opportunities.

    Specifically:
    - Set clear and ambitious goals to drive action
    - Demonstrate high levels of initiative by seeking and creating opportunities
    - Approach tasks with a solution-oriented mindset
    - Be assertive in communication and decision-making
    - Encourage collaboration to enhance outcomes
    """
  end
end

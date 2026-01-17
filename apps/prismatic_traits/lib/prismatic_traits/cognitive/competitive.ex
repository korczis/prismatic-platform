defmodule PrismaticTraits.Cognitive.Competitive do
  @moduledoc """
  Competitive trait implementation representing a strong drive to excel and outperform others.

  This trait reflects a tendency toward ambition, determination, and a challenge-oriented mindset, influencing behaviors such as striving for excellence and responding proactively to competitive environments.
  """

    use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the positive_challenge event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Competitive{}
      iex> event = %{type: :positive_challenge}
      iex> updated_state = PrismaticTraits.Cognitive.Competitive.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Competitive)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :positive_challenge}) do
    # A positive challenge enhances competitive traits, boosting motivation and drive.
    %{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        performance_motivation: min(1.0, state.performance_motivation + 0.15)
    }
  end

  def handle_event(state, %{type: :setback}) do
    # A setback may temporarily reduce competitive edge and motivation.
    %{
      state
      | competitive_edge: max(0.2, state.competitive_edge - 0.2),
        performance_motivation: max(0.2, state.performance_motivation - 0.1)
    }
  end

  def handle_event(state, %{type: :group_support}) do
    # Support from a group enhances strategic planning and motivation.
    %{
      state
      | strategic_planning: min(1.0, state.strategic_planning + 0.2),
        performance_motivation: min(1.0, state.performance_motivation + 0.1)
    }
  end

  def handle_event(state, %{type: :high_stakes_situation}) do
    # High stakes situations increase risk-taking and competitive edge.
    %{
      state
      | risk_taking: min(1.0, state.risk_taking + 0.2),
        competitive_edge: min(1.0, state.competitive_edge + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Competitive.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Competitive.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    _goal_setting = Map.get(state, :goal_setting, 0.85)
    _performance_motivation = Map.get(state, :performance_motivation, 0.9)
    _competitive_edge = Map.get(state, :competitive_edge, 0.8)
    _risk_taking = Map.get(state, :risk_taking, 0.75)
    _strategic_planning = Map.get(state, :strategic_planning, 0.8)

    """
    Express a competitive nature by focusing on achieving high goals and maintaining motivation.

    Specifically:
    - Keep an assertive and confident tone, highlighting your drive and determination
    - Use language that reflects a passion for excellence and a focus on winning
    - Emphasize your ability to overcome obstacles and outperform others
    - Maintain a strategic approach to problem-solving and decision-making
    - Communicate with clarity, focusing on results and achievements
    """
  end
end

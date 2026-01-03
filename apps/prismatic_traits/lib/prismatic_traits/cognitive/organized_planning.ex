defmodule PrismaticTraits.Cognitive.OrganizedPlanning do
  @moduledoc """
  Organized planning trait implementation representing the ability to strategically structure tasks and goals.

  This trait reflects a tendency toward meticulous organization, foresight, and influences behaviors such as prioritization, task management, and efficient decision-making.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `goal_setting` - Goal setting (0.0 to 1.0)
  - `task_management` - Task management (0.0 to 1.0)
  - `time_allocation` - Time allocation (0.0 to 1.0)
  - `prioritization` - Prioritization (0.0 to 1.0)
  - `resource_optimization` - Resource optimization (0.0 to 1.0)The organized planning trait embodies a strategic and methodical approach to achieving goals. It influences behaviors such as detailed scheduling, prioritization of tasks, and the ability to foresee potential challenges and opportunities. Individuals with this trait often exhibit structured communication and a preference for clarity and order.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the successful_planning_session event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.OrganizedPlanning{}
      iex> event = %{type: :successful_planning_session}
      iex> updated_state = PrismaticTraits.Cognitive.OrganizedPlanning.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.OrganizedPlanning)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :successful_planning_session}) do
    # A successful planning session enhances the ability to set goals and manage tasks
    %{
      state
      | goal_setting: min(1.0, state.goal_setting + 0.1),
        task_management: min(1.0, state.task_management + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_obstacle}) do
    # Encountering an unexpected obstacle can temporarily reduce planning efficiency
    %{
      state
      | goal_setting: max(0.3, state.goal_setting - 0.2),
        time_allocation: max(0.3, state.time_allocation - 0.1)
    }
  end

  def handle_event(state, %{type: :time_pressure_increase}) do
    # Increased time pressure can hinder the ability to allocate time effectively
    %{
      state
      | time_allocation: max(0.4, state.time_allocation - 0.2),
        resource_optimization: max(0.4, state.resource_optimization - 0.1)
    }
  end

  def handle_event(state, %{type: :collaborative_brainstorming}) do
    # Collaborative brainstorming can enhance resource optimization and task management
    %{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        resource_optimization: min(1.0, state.resource_optimization + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.OrganizedPlanning.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.OrganizedPlanning.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    goal_setting = Map.get(state, :goal_setting, 0.8)
    task_management = Map.get(state, :task_management, 0.75)

    """
    Demonstrate organized planning by articulating clear goals and structured processes.

    Specifically:
    - Focus on setting achievable, detailed objectives
    - Utilize methodical language to convey plans
    - Maintain a composed and calculated demeanor
    - Encourage systematic discussions and logical evaluations
    - Highlight the importance of structured scheduling and task prioritization
    """
  end
end

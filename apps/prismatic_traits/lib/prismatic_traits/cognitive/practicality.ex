defmodule PrismaticTraits.Cognitive.Practicality do
  @moduledoc """
  Practicality trait implementation representing an orientation towards tangible, real-world applications and solutions.

  This trait reflects a tendency toward problem-solving, efficiency, and logical reasoning and influences decision-making processes, task execution, and response to complex challenges.
  """

  @typedoc """
  Represents the internal state of the cognitive trait.

  ## Fields
  - `logical_reasoning` - Logical reasoning (0.0 to 1.0)
  - `task_management` - Task management (0.0 to 1.0)
  - `decision_making` - Decision making (0.0 to 1.0)
  - `problem_solving` - Problem solving (0.0 to 1.0)
  - `goal_orientation` - Goal orientation (0.0 to 1.0)Practicality represents a focus on tangible results and efficient problem-solving. Individuals with this trait prefer clear, structured approaches and value real-world applications over theoretical considerations. This trait influences decision-making by prioritizing logical outcomes and practical benefits.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  @doc """
  Handles the achievement event and updates trait state.

  ## Examples

      iex> state = %PrismaticTraits.Cognitive.Practicality{}
      iex> event = %{type: :achievement}
      iex> updated_state = PrismaticTraits.Cognitive.Practicality.handle_event(state, event)
      iex> is_struct(updated_state, PrismaticTraits.Cognitive.Practicality)
      true

  """
  @spec handle_event(map(), map()) :: map()
  def handle_event(state, %{type: :achievement}) do
    # Achievements naturally enhance practical traits by reaffirming the effectiveness of real-world applications.
    %{
      state
      | logical_reasoning: min(1.0, state.logical_reasoning + 0.1),
        task_management: min(1.0, state.task_management + 0.15)
    }
  end

  def handle_event(state, %{type: :setback}) do
    # Setbacks can challenge practicality by disrupting the flow of task management and logical reasoning.
    %{
      state
      | decision_making: max(0.2, state.decision_making - 0.2),
        problem_solving: max(0.2, state.problem_solving - 0.15)
    }
  end

  def handle_event(state, %{type: :resource_gain}) do
    # Gaining resources enhances practicality by enabling more detailed and effective planning.
    %{
      state
      | goal_orientation: min(1.0, state.goal_orientation + 0.2),
        task_management: min(1.0, state.task_management + 0.1)
    }
  end

  def handle_event(state, %{type: :resource_loss}) do
    # Loss of resources can hinder practical approaches by limiting available options and increasing constraints.
    %{
      state
      | logical_reasoning: max(0.2, state.logical_reasoning - 0.15),
        goal_orientation: max(0.2, state.goal_orientation - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  @doc """
  Generates dynamic prompt instructions based on current trait state.

  ## Examples

      iex> state = %{}
      iex> instructions = PrismaticTraits.Cognitive.Practicality.prompt_instructions(state)
      iex> is_binary(instructions)
      true

      iex> state = %{some_field: 0.8}
      iex> instructions = PrismaticTraits.Cognitive.Practicality.prompt_instructions(state)
      iex> String.length(instructions) > 0
      true

  """
  @spec prompt_instructions(map()) :: String.t()
  def prompt_instructions(state) do
    logical_reasoning = Map.get(state, :logical_reasoning, 0.7)
    _task_management = Map.get(state, :task_management, 0.6)
    _decision_making = Map.get(state, :decision_making, 0.6)
    problem_solving = Map.get(state, :problem_solving, 0.8)
    _goal_orientation = Map.get(state, :goal_orientation, 0.5)

    """
    Express practicality by focusing on logical and solution-oriented approaches.

    Specifically:
    - Maintain clarity and precision in communication.
    - Prioritize logical reasoning, especially in complex scenarios.
    - Use structured problem-solving techniques to navigate challenges.
    - Highlight the importance of tangible outcomes and efficiency.
    - Keep emotions balanced, focusing on constructive dialogue.
    """
  end
end

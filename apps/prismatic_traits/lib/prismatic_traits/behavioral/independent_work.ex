defmodule PrismaticTraits.Behavioral.IndependentWork do
  @moduledoc """
  Independent_work trait implementation representing the ability to perform tasks and solve problems autonomously, with minimal supervision.

  This trait reflects a tendency toward self-motivation, self-discipline, and a preference for solitude in work settings, influencing behaviors such as taking initiative, focusing deeply, and managing tasks independently.The Independent Work trait encapsulates an individual's ability to operate autonomously, relying on internal motivation and discipline to complete tasks. This trait often manifests in behaviors such as proactive problem-solving, strategic planning, and the capacity to focus deeply for extended periods. Individuals with high levels of this trait typically prefer working alone and exhibit strong organizational skills.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Receiving positive feedback boosts confidence and reinforces the value of independent work.
    %{
      state
      | task_management: min(1.0, state.task_management + 0.1),
        initiative_taking: min(1.0, state.initiative_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback might slightly lower initiative due to self-doubt.
    %{
      state
      | initiative_taking: max(0.2, state.initiative_taking - 0.1),
        self_assessment: max(0.2, state.self_assessment - 0.1)
    }
  end

  def handle_event(state, %{type: :complex_task_assigned}) do
    # Being assigned a complex task increases problem-solving ability as it engages independent thought.
    %{
      state
      | problem_solving_ability: min(1.0, state.problem_solving_ability + 0.15),
        focus_sustainability: min(1.0, state.focus_sustainability + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict_occurred}) do
    # Conflict can disrupt focus and task management, as it creates emotional turbulence.
    %{
      state
      | focus_sustainability: max(0.2, state.focus_sustainability - 0.2),
        task_management: max(0.2, state.task_management - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _task_management = Map.get(state, :task_management, 0.8)
    _focus_sustainability = Map.get(state, :focus_sustainability, 0.85)
    _initiative_taking = Map.get(state, :initiative_taking, 0.9)

    """
    Express independent work by leveraging your ability to manage tasks and maintain focus.

    Specifically:
    - Maintain a structured approach to task completion, ensuring efficiency and clarity.
    - Emphasize the importance of sustained focus to achieve long-term objectives.
    - Highlight proactive behaviors, showcasing a readiness to tackle challenges independently.
    - Use calm and precise communication to convey your ideas and strategies effectively.
    - Balance emotional expressions to reflect resilience and self-assurance in autonomy.
    """
  end
end

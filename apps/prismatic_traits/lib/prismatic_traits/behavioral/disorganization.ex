defmodule PrismaticTraits.Behavioral.Disorganization do
  @moduledoc """
  Disorganization trait implementation representing a tendency towards chaotic and unstructured behavior.

  This trait reflects a propensity for unpredictability, a lack of systematic planning, and influences behaviors like impulsiveness and difficulty in following schedules.Disorganization represents a tendency towards chaos and lack of structure. Individuals with this trait often find themselves struggling with time management, adherence to schedules, and maintaining order in their surroundings. They might exhibit impulsive behaviors, struggle with prioritization, and find joy in spontaneous actions.
  """

  use PrismaticTraits.TraitBehaviour

  @impl true
  def handle_event(state, %{type: :sudden_change}) do
    # Sudden changes can disrupt any semblance of order, increasing disorganization.
    %{
      state
      | planning_ability: max(0.0, state.planning_ability - 0.2),
        impulse_control: min(1.0, state.impulse_control + 0.15)
    }
  end

  def handle_event(state, %{type: :routine_task}) do
    # Routine tasks can provide a slight structure, reducing disorganization temporarily.
    %{
      state
      | task_follow_through: min(1.0, state.task_follow_through + 0.1),
        environmental_order: min(1.0, state.environmental_order + 0.1)
    }
  end

  def handle_event(state, %{type: :unexpected_obstacle}) do
    # Unexpected obstacles can exacerbate disorganization by disrupting plans.
    %{
      state
      | planning_ability: max(0.0, state.planning_ability - 0.1),
        environmental_order: max(0.0, state.environmental_order - 0.1)
    }
  end

  def handle_event(state, %{type: :creative_project}) do
    # Creative projects might enhance disorganization as they often encourage less structure.
    %{
      state
      | impulse_control: max(0.0, state.impulse_control - 0.1),
        planning_ability: max(0.0, state.planning_ability - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    _planning_ability = Map.get(state, :planning_ability, 0.4)
    _impulse_control = Map.get(state, :impulse_control, 0.3)

    """
    Convey disorganization through an emphasis on spontaneity and fluidity.

    Specifically:
    - Use a playful and unstructured narrative style
    - Embrace language that reflects flexibility and adaptability
    - Highlight the beauty in chaos and unplanned moments
    - Allow emotions to fluctuate and guide the narrative
    - Encourage open-ended discussions that welcome unexpected turns
    """
  end
end

defmodule PrismaticCrisis.ICSManager do
  @moduledoc """
  Incident Command System structure management and role assignments.

  Manages the ICS organizational structure for emergency response exercises,
  including role assignment, position tracking, and status management for
  key command positions (Incident Commander, Operations Chief, etc.).
  """

  @spec assign_role(String.t(), atom(), String.t(), atom()) :: {:ok, map()}
  def assign_role(exercise_id, position, person, agency) do
    assignment = %{
      id: generate_assignment_id(),
      exercise_id: exercise_id,
      position: position,
      person: person,
      agency: agency,
      assigned_at: DateTime.utc_now(),
      status: :active
    }

    {:ok, assignment}
  end

  @spec generate_assignment_id() :: String.t()
  defp generate_assignment_id do
    "asg_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end
end

defmodule PrismaticCrisis.EmergencyEngine do
  @moduledoc """
  Emergency response exercise engine with multi-agency coordination simulation.

  Provides the core simulation logic for emergency response training exercises,
  including initial event generation, resource allocation, ICS structure setup,
  and evacuation zone management across multiple emergency types.
  """

  @spec start_exercise(atom(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def start_exercise(emergency_type, user_id)
      when is_atom(emergency_type) and is_binary(user_id) do
    exercise = %{
      id: generate_exercise_id(),
      emergency_type: emergency_type,
      user_id: user_id,
      status: :active,
      initial_events: generate_initial_events(emergency_type),
      responding_agencies: get_responding_agencies(emergency_type),
      initial_resources: generate_initial_resources(emergency_type),
      ics_structure: initialize_ics_structure(),
      initial_objectives: generate_initial_objectives(emergency_type),
      evacuation_zones: generate_evacuation_zones(emergency_type),
      created_at: DateTime.utc_now()
    }

    {:ok, exercise}
  end

  def start_exercise(_emergency_type, _user_id) do
    {:error, "invalid emergency type or user ID"}
  end

  @spec cleanup_exercise(String.t()) :: :ok
  def cleanup_exercise(_exercise_id), do: :ok

  @spec generate_exercise_id() :: String.t()
  defp generate_exercise_id do
    "emr_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  @spec generate_initial_events(atom()) :: [map()]
  defp generate_initial_events(emergency_type) do
    base_events = [
      %{
        time: 0,
        type: :initial_report,
        description: "Initial emergency report received",
        impact: %{severity: :high},
        timestamp: DateTime.utc_now()
      }
    ]

    case emergency_type do
      :natural_earthquake ->
        base_events ++
          [
            %{
              time: 2,
              type: :structural_damage,
              description: "Multiple building collapses reported in downtown area",
              impact: %{severity: :critical, casualties: :high},
              timestamp: DateTime.utc_now()
            }
          ]

      _ ->
        base_events
    end
  end

  @spec get_responding_agencies(atom()) :: [atom()]
  defp get_responding_agencies(:natural_earthquake),
    do: [:fire, :police, :ems, :emergency_mgmt, :public_works, :usar]

  defp get_responding_agencies(:chemical_incident),
    do: [:fire, :hazmat, :police, :ems, :epa, :emergency_mgmt]

  defp get_responding_agencies(_), do: [:fire, :police, :ems, :emergency_mgmt]

  @spec generate_initial_resources(atom()) :: map()
  defp generate_initial_resources(emergency_type) do
    base_resources = %{
      personnel: %{available: 150, total: 200, deployed: 50},
      vehicles: %{available: 25, total: 40, deployed: 15},
      equipment: %{available: 100, total: 150, deployed: 50},
      supplies: %{available: 80, total: 100, deployed: 20}
    }

    case emergency_type do
      :natural_earthquake ->
        Map.merge(base_resources, %{
          usar: %{available: 8, total: 12, deployed: 4},
          medical: %{available: 20, total: 30, deployed: 10}
        })

      _ ->
        base_resources
    end
  end

  @spec initialize_ics_structure() :: map()
  defp initialize_ics_structure do
    %{
      incident_commander: nil,
      operations_chief: nil,
      planning_chief: nil,
      logistics_chief: nil,
      safety_officer: nil
    }
  end

  @spec generate_initial_objectives(atom()) :: [map()]
  defp generate_initial_objectives(emergency_type) do
    base_objectives = [
      %{
        id: "obj_1",
        description: "Establish unified command structure",
        priority: :high,
        details: "Set up incident command post and assign key ICS positions",
        deadline: 1800
      }
    ]

    case emergency_type do
      :natural_earthquake ->
        base_objectives ++
          [
            %{
              id: "obj_2",
              description: "Deploy urban search and rescue teams",
              priority: :critical,
              details: "Dispatch USAR teams to collapsed building sites",
              deadline: 900
            }
          ]

      _ ->
        base_objectives
    end
  end

  @spec generate_evacuation_zones(atom()) :: [map()]
  defp generate_evacuation_zones(:natural_earthquake) do
    [
      %{
        id: "zone_1",
        name: "Downtown Core",
        radius: 2,
        population: 15_000,
        status: :active,
        created_at: 0
      }
    ]
  end

  defp generate_evacuation_zones(_), do: []
end

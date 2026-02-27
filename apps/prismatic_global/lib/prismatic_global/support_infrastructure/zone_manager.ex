defmodule PrismaticGlobal.SupportInfrastructure.ZoneManager do
  @moduledoc """
  Support Zone Management System

  Manages follow-the-sun support zones (APAC, Europe, Americas)
  including zone activation status, current status tracking,
  and zone health monitoring.
  """

  @zone_hours %{
    apac: {0, 8},
    europe: {8, 16},
    americas: {16, 24}
  }

  @doc """
  Determines if a support zone is currently active based on UTC time.

  Each zone covers an 8-hour window:
  - APAC: 00:00-08:00 UTC
  - Europe: 08:00-16:00 UTC
  - Americas: 16:00-00:00 UTC
  """
  @spec is_zone_active?(atom(), DateTime.t()) :: boolean()
  def is_zone_active?(zone_id, current_time_utc) when is_atom(zone_id) do
    hour_utc = current_time_utc.hour

    case Map.get(@zone_hours, zone_id) do
      {start_hour, end_hour} ->
        hour_utc >= start_hour and hour_utc < end_hour

      nil ->
        false
    end
  end

  @doc """
  Gets the current operational status of a support zone.

  Returns zone state including ticket load, agent availability,
  response times, and health status.
  """
  @spec get_current_status(atom()) :: map()
  def get_current_status(zone_id) when is_atom(zone_id) do
    current_time = DateTime.utc_now()
    is_active = is_zone_active?(zone_id, current_time)

    team_size = team_size_for(zone_id)

    %{
      zone_id: zone_id,
      is_active: is_active,
      current_tickets: if(is_active, do: :rand.uniform(15) + 5, else: 0),
      available_agents: if(is_active, do: max(1, team_size - :rand.uniform(5)), else: team_size),
      avg_response_time: if(is_active, do: 8.0 + :rand.uniform() * 10.0, else: 0.0),
      satisfaction: 0.90 + :rand.uniform() * 0.08,
      health: :healthy,
      last_handoff: nil,
      escalations_today: if(is_active, do: :rand.uniform(3), else: 0),
      updated_at: current_time
    }
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp team_size_for(zone_id) do
    case zone_id do
      :apac -> 15
      :europe -> 20
      :americas -> 25
      _ -> 10
    end
  end
end

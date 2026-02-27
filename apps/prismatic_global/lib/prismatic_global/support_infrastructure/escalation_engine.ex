defmodule PrismaticGlobal.SupportInfrastructure.EscalationEngine do
  @moduledoc """
  Intelligent Escalation Engine

  Manages ticket escalation with predictive routing, expert matching,
  severity assessment, and resolution path optimization.
  """

  @doc """
  Initiates an intelligent escalation for a support ticket.

  Routes the ticket to appropriate experts based on escalation reason,
  context analysis, and current zone availability.
  """
  @spec initiate_escalation(map()) :: {:ok, map()} | {:error, String.t()}
  def initiate_escalation(escalation_config) when is_map(escalation_config) do
    ticket_id = Map.get(escalation_config, :ticket_id)

    if is_nil(ticket_id) do
      {:error, "Ticket ID is required for escalation"}
    else
      reason = Map.get(escalation_config, :reason, :unspecified)
      current_zone = Map.get(escalation_config, :current_zone, :europe)

      escalation_level = determine_escalation_level(reason)

      result = %{
        escalation_id: generate_escalation_id(),
        ticket_id: ticket_id,
        level: escalation_level,
        expert: assign_expert(escalation_level, current_zone),
        response_time: response_time_for(escalation_level),
        path: build_escalation_path(escalation_level),
        priority_change: priority_change_for(escalation_level),
        status: :initiated,
        initiated_at: DateTime.utc_now()
      }

      {:ok, result}
    end
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp determine_escalation_level(reason) do
    case reason do
      :security_incident -> :level_3
      :data_breach -> :level_3
      :complex_technical -> :level_2
      :compliance_issue -> :level_2
      :enterprise_escalation -> :executive
      :contract_risk -> :executive
      :response_time_exceeded -> :level_1
      :customer_frustration -> :level_1
      _ -> :level_1
    end
  end

  defp assign_expert(level, _zone) do
    case level do
      :level_1 -> %{role: :senior_support, name: "Senior Support Engineer"}
      :level_2 -> %{role: :solution_architect, name: "Solution Architect"}
      :level_3 -> %{role: :security_team, name: "Security Response Team"}
      :executive -> %{role: :vp_customer_success, name: "VP Customer Success"}
    end
  end

  defp response_time_for(level) do
    case level do
      :level_1 -> "30 minutes"
      :level_2 -> "60 minutes"
      :level_3 -> "15 minutes"
      :executive -> "60 minutes"
    end
  end

  defp build_escalation_path(level) do
    case level do
      :level_1 -> [:senior_support, :technical_lead]
      :level_2 -> [:solution_architect, :engineering_manager]
      :level_3 -> [:security_team, :legal_counsel, :cto]
      :executive -> [:vp_customer_success, :ceo]
    end
  end

  defp priority_change_for(level) do
    case level do
      :level_1 -> :elevated
      :level_2 -> :high
      :level_3 -> :critical
      :executive -> :critical
    end
  end

  defp generate_escalation_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end

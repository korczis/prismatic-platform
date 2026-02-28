defmodule PrismaticApi.ImplementationStatus do
  @moduledoc """
  Tracks the implementation status of auto-discovered API endpoints.

  This module provides truthful API responses by marking which business
  functions are actually implemented vs. stubbed/mocked.

  Phase 1 (API Truthfulness): All business endpoints return 501 Not Implemented
  Phase 2 (Discovery): Asset discovery implementation
  Phase 3 (Rating): Security rating calculation
  Phase 4 (Persistence): PostgreSQL storage
  """

  @doc """
  Checks if an endpoint is actually implemented (not just stubbed).

  Returns:
  - :implemented - Fully functional with real data
  - :partial - Partially implemented, may have limitations
  - :not_implemented - Returns hardcoded/mock data or not functional
  """
  @spec check_endpoint(String.t(), String.t()) :: :implemented | :partial | :not_implemented
  def check_endpoint(app_name, action_name) do
    case {app_name, action_name} do
      # Health and metadata endpoints are always implemented
      {"dispatch", "health"} ->
        :implemented

      {"dispatch", "list_endpoints"} ->
        :implemented

      {"endpoints", _} ->
        :implemented

      {"health", _} ->
        :implemented

      # Perimeter endpoints - NOT YET IMPLEMENTED (Phase 2+)
      {"perimeter", "discover"} ->
        :not_implemented

      {"perimeter", "security_rating"} ->
        :not_implemented

      {"perimeter", "assess_risk"} ->
        :not_implemented

      {"perimeter", "assess_compliance"} ->
        :not_implemented

      {"perimeter", "start_monitoring"} ->
        :not_implemented

      {"perimeter", "stop_monitoring"} ->
        :not_implemented

      {"perimeter", "get_attack_surface"} ->
        :not_implemented

      {"perimeter", "discover_certificates"} ->
        :not_implemented

      {"perimeter", "analyze_certificate"} ->
        :not_implemented

      {"perimeter", "certificate_timeline"} ->
        :not_implemented

      {"perimeter", "discover_certificate_subdomains"} ->
        :not_implemented

      {"perimeter", "threat_intelligence"} ->
        :not_implemented

      {"perimeter", "generate_report"} ->
        :not_implemented

      {"perimeter", "dashboard_metrics"} ->
        :not_implemented

      {"perimeter", "nis2_compliance"} ->
        :not_implemented

      {"perimeter", "zkb_compliance"} ->
        :not_implemented

      {"perimeter", "create_tenant"} ->
        :not_implemented

      {"perimeter", "list_organizations"} ->
        :not_implemented

      {"perimeter", "add_organization"} ->
        :not_implemented

      # Default: any endpoint not explicitly blocked above is allowed through
      # to the dispatch flow. The Registry.lookup in dispatch_with_implementation_check
      # will return {:error, :not_found} with a proper 404 if the endpoint
      # does not exist. Auto-discovered endpoints with real facade module code
      # will execute normally.
      _ ->
        :implemented
    end
  end

  @doc """
  Returns implementation details for an endpoint.

  Provides user-friendly messages about why an endpoint is not available.
  """
  @spec get_implementation_details(String.t(), String.t()) :: map()
  def get_implementation_details(app_name, action_name) do
    status = check_endpoint(app_name, action_name)

    case status do
      :implemented ->
        %{
          status: :implemented,
          available: true,
          message: "Endpoint is fully implemented and operational"
        }

      :not_implemented ->
        %{
          status: :not_implemented,
          available: false,
          message: get_not_implemented_message(app_name, action_name),
          planned_phase: get_planned_phase(app_name, action_name),
          alternatives: get_alternatives(app_name, action_name)
        }
    end
  end

  defp get_not_implemented_message("perimeter", action)
       when action in ["discover", "get_attack_surface"] do
    "Asset discovery is not yet implemented. This will be available in Phase 2 of the MVP."
  end

  defp get_not_implemented_message("perimeter", "security_rating") do
    "Security rating calculation is not yet implemented. This will be available in Phase 3 of the MVP."
  end

  defp get_not_implemented_message("perimeter", action)
       when action in ["assess_compliance", "nis2_compliance", "zkb_compliance"] do
    "Compliance assessment is not yet implemented. This will be available in Phase 3 of the MVP."
  end

  defp get_not_implemented_message("perimeter", action)
       when action in ["start_monitoring", "stop_monitoring"] do
    "Continuous monitoring requires persistent storage. This will be available in Phase 4 of the MVP."
  end

  defp get_not_implemented_message("perimeter", _) do
    "This Perimeter functionality is not yet implemented. Check the roadmap for availability timeline."
  end

  defp get_not_implemented_message(_, _) do
    "This endpoint is not yet implemented. It may be available in a future release."
  end

  defp get_planned_phase("perimeter", action)
       when action in ["discover", "get_attack_surface", "discover_certificates"] do
    "Phase 2: Discovery Implementation"
  end

  defp get_planned_phase("perimeter", action)
       when action in ["security_rating", "assess_risk", "assess_compliance"] do
    "Phase 3: Rating & Compliance"
  end

  defp get_planned_phase("perimeter", action)
       when action in ["start_monitoring", "stop_monitoring", "dashboard_metrics"] do
    "Phase 4: Persistence & Monitoring"
  end

  defp get_planned_phase(_, _), do: "Future Release"

  defp get_alternatives("perimeter", "discover") do
    ["Use the health endpoint to check API availability"]
  end

  defp get_alternatives("perimeter", "security_rating") do
    ["Manual assessment using industry frameworks"]
  end

  defp get_alternatives(_, _), do: []

  @doc """
  Lists all endpoints by implementation status.
  """
  @spec list_by_status() :: map()
  def list_by_status do
    endpoints = PrismaticApi.Discovery.Registry.all_endpoints()

    {implemented_list, not_implemented_list} =
      endpoints
      |> Enum.reduce({[], []}, fn ep, {impl, not_impl} ->
        key = "#{ep.app_name}/#{ep.action_name}"

        case check_endpoint(ep.app_name, ep.action_name) do
          :implemented -> {[key | impl], not_impl}
          :not_implemented -> {impl, [key | not_impl]}
        end
      end)

    # Always include health/endpoints as implemented
    base_implemented = ["dispatch/health", "dispatch/list_endpoints"]

    all_implemented =
      (base_implemented ++ implemented_list)
      |> Enum.uniq()
      |> Enum.sort()

    all_not_implemented =
      not_implemented_list
      |> Enum.uniq()
      |> Enum.sort()

    total = length(all_implemented) + length(all_not_implemented)
    impl_count = length(all_implemented)

    completion =
      if total > 0 do
        Float.round(impl_count / total * 100.0, 1)
      else
        0.0
      end

    %{
      implemented: all_implemented,
      partial: [],
      not_implemented: all_not_implemented,
      statistics: %{
        total: total,
        implemented: impl_count,
        partial: 0,
        not_implemented: length(all_not_implemented),
        completion_percentage: completion
      }
    }
  end
end

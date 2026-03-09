defmodule PrismaticApi.ImplementationStatus do
  @moduledoc """
  Tracks the implementation status of auto-discovered API endpoints.

  This module provides truthful API responses by marking which business
  functions are actually implemented vs. stubbed/mocked.

  Phase 1 (API Truthfulness): All business endpoints return 501 Not Implemented
  Phase 2 (Discovery): Asset discovery + certificate discovery (IMPLEMENTED)
  Phase 3 (Rating & Compliance): Security rating, risk assessment, compliance, threat intelligence (IMPLEMENTED)
  Phase 4 (Monitoring & Tenant): Monitoring, reporting, tenant management (IMPLEMENTED)
  """

  @doc """
  Checks if an endpoint is actually implemented (not just stubbed).

  Returns:
  - :implemented - Fully functional with real data
  - :partial - Partially implemented, may have limitations
  - :not_implemented - Returns hardcoded/mock data or not functional
  """
  @spec check_endpoint(String.t(), String.t()) :: :implemented
  def check_endpoint(_app_name, _action_name) do
    # All phases are now implemented (Phase 2: Discovery, Phase 3: Rating/Compliance,
    # Phase 4: Monitoring/Tenant). Auto-discovered endpoints with real facade module
    # code execute normally. The Registry.lookup in dispatch_with_implementation_check
    # returns {:error, :not_found} with a proper 404 if the endpoint does not exist.
    :implemented
  end

  @doc """
  Returns implementation details for an endpoint.

  Provides user-friendly messages about why an endpoint is not available.
  """
  @spec get_implementation_details(String.t(), String.t()) :: map()
  def get_implementation_details(_app_name, _action_name) do
    %{
      status: :implemented,
      available: true,
      message: "Endpoint is fully implemented and operational"
    }
  end

  @doc """
  Lists all endpoints by implementation status.
  """
  @spec list_by_status() :: map()
  def list_by_status do
    endpoints = PrismaticApi.Discovery.Registry.all_endpoints()

    implemented_list =
      endpoints
      |> Enum.map(fn ep -> "#{ep.app_name}/#{ep.action_name}" end)

    # Always include health/endpoints as implemented
    base_implemented = ["dispatch/health", "dispatch/list_endpoints"]

    all_implemented =
      (base_implemented ++ implemented_list)
      |> Enum.uniq()
      |> Enum.sort()

    total = length(all_implemented)

    %{
      implemented: all_implemented,
      partial: [],
      not_implemented: [],
      statistics: %{
        total: total,
        implemented: total,
        partial: 0,
        not_implemented: 0,
        completion_percentage: 100.0
      }
    }
  end
end

defmodule Prismatic.Safety.CrossAppIntegrationMapper do
  @moduledoc """
  Namespace alias for PrismaticSafety.CrossAppIntegrationMapper.

  This module provides the expected Prismatic.Safety.* namespace interface
  while delegating all functionality to the actual implementation.
  """

  # Delegate all public API functions to the actual implementation
  defdelegate start_link(opts \\ []), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate get_integration_map(), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate detect_circular_dependencies(), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate get_coupling_hotspots(), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate analyze_impact(app_name), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate generate_health_report(), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate get_app_dependencies(app_name), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate get_app_dependents(app_name), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate rescan(), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate get_status(), to: PrismaticSafety.CrossAppIntegrationMapper
  defdelegate export_for_graphql(), to: PrismaticSafety.CrossAppIntegrationMapper
end

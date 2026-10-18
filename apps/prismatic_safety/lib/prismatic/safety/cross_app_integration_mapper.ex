defmodule Prismatic.Safety.CrossAppIntegrationMapper do
  @moduledoc """
  Namespace alias for PrismaticSafety.CrossAppIntegrationMapper.

  This module provides the expected Prismatic.Safety.* namespace interface
  while delegating all functionality to the actual implementation.

  ## Never use this module as a process name

  It is not a process. `start_link/1` starts `PrismaticSafety.CrossAppIntegrationMapper`,
  which registers under its own name, so
  `Process.whereis(Prismatic.Safety.CrossAppIntegrationMapper)` is always `nil` whether
  or not the mapper runs. Look the process up as
  `Process.whereis(PrismaticSafety.CrossAppIntegrationMapper)`.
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

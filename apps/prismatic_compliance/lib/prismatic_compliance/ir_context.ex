defmodule PrismaticCompliance.IRContext do
  @moduledoc """
  Behavior for accessing IR/PVM data layer in a unified, testable way.

  This module provides a clean abstraction over the underlying IR (Intelligence Report)
  and PVM (Process Virtual Machine) systems, allowing compliance modules to access
  investigation data without tight coupling to internal IR/PVM implementations.

  All compliance modules (Monitoring, Incidents, Risk, Compliance) should interact
  with IR/PVM data exclusively through this interface to maintain testability and
  architectural separation.
  """

  @doc """
  Retrieves investigation metadata by investigation ID.

  Returns investigation summary including status, type, target, timestamps,
  and basic metadata needed for compliance evaluation.
  """
  @callback get_investigation(investigation_id :: String.t()) ::
              {:ok, map()} | {:error, :not_found} | {:error, term()}

  @doc """
  Lists investigations matching the given criteria.

  Supports filtering by status, type, date range, target type, etc.
  Used for monitoring checks that need to analyze multiple investigations.
  """
  @callback list_investigations(criteria :: map()) :: {:ok, [map()]} | {:error, term()}

  @doc """
  Retrieves artifacts associated with an investigation.

  Returns structured data about evidence, documents, analysis results,
  and other artifacts collected during the investigation process.
  """
  @callback get_investigation_artifacts(investigation_id :: String.t()) ::
              {:ok, [map()]} | {:error, term()}

  @doc """
  Retrieves PVM execution data for an investigation.

  Returns workflow execution metadata, step completion status, performance metrics,
  and execution history needed for compliance monitoring and incident analysis.
  """
  @callback get_pvm_execution_data(investigation_id :: String.t()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Checks health status of IR/PVM systems.

  Returns system health indicators including service availability, performance metrics,
  data freshness, and any detected anomalies. Used by monitoring checks.
  """
  @callback get_system_health() :: {:ok, map()} | {:error, term()}

  @doc """
  Retrieves compliance-relevant events from the IR/PVM event stream.

  Returns events that might trigger compliance actions such as:
  - Investigation status changes
  - Critical findings discovered
  - System alerts or failures
  - Regulatory deadlines approaching
  """
  @callback get_compliance_events(since :: DateTime.t(), filters :: map()) ::
              {:ok, [map()]} | {:error, term()}

  @doc """
  Searches investigations by content or metadata.

  Performs full-text or structured search across investigations,
  supporting complex queries needed for compliance reporting and risk assessment.
  """
  @callback search_investigations(query :: String.t() | map(), opts :: keyword()) ::
              {:ok, [map()]} | {:error, term()}
end

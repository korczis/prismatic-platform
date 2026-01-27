defmodule Sparkline.Perimeter.ExternalRiskProvider do
  @moduledoc """
  Behavior defining the boundary interface for external risk assessment providers.

  This allows Sparkline to decouple from direct dependencies on other umbrella apps
  like PrismaticPerimeter while maintaining the ability to integrate with external
  risk assessment services when available.

  The default implementation uses only internal Sparkline modules.
  """

  @doc """
  Get current attack surface monitoring data for a domain.

  Returns {:ok, surface_data} or {:error, reason}
  """
  @callback get_attack_surface(domain :: String.t()) ::
              {:ok, map()} | {:error, :not_monitored | term()}

  @doc """
  Discover new attack surface for an unmonitored domain.

  Returns {:ok, surface_data} or {:error, reason}
  """
  @callback discover_attack_surface(domain :: String.t()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Query threat intelligence data for a domain.

  Returns {:ok, threat_data} or {:error, reason}
  """
  @callback query_threat_intelligence(domain :: String.t()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Assess compliance gaps for a domain against specified frameworks.

  Returns {:ok, assessment} or {:error, reason}
  """
  @callback assess_compliance(domain :: String.t(), frameworks :: list()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Assess risk for a domain with given options.

  This is used by the LiveView to get comprehensive risk assessments.

  Options:
    - include_trends: boolean - Include trend data in the assessment
    - depth: atom - Assessment depth (:basic | :comprehensive)
    - workspace_id: binary - Workspace ID for scoping

  Returns {:ok, assessment} or {:error, reason}
  """
  @callback assess_risk(domain :: String.t(), opts :: Keyword.t()) ::
              {:ok, map()} | {:error, term()}
end

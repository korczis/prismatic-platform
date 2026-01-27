defmodule Sparkline.Perimeter.DefaultRiskProvider do
  @moduledoc """
  Default implementation of ExternalRiskProvider behavior using only internal Sparkline modules.

  This provider ensures Sparkline can operate independently without requiring external
  umbrella app dependencies. It provides sensible defaults and uses internal risk
  assessment capabilities.
  """

  @behaviour Sparkline.Perimeter.ExternalRiskProvider

  alias Sparkline.Perimeter.RiskCache
  alias Sparkline.Perimeter.UnifiedScorer

  require Logger

  # Import internal modules for risk assessment
  @impl true
  def get_attack_surface(domain) do
    # Use internal assessment data if available
    case RiskCache.get(domain) do
      {:ok, cached} when is_map(cached) ->
        # Extract attack surface data from cached assessment
        surface_data = Map.get(cached, :attack_surface, %{})
        {:ok, surface_data}

      _ ->
        # Return not monitored if no cached data
        {:error, :not_monitored}
    end
  end

  @impl true
  def discover_attack_surface(domain) do
    # Use internal discovery - return basic structure
    # In a real implementation, this could trigger internal discovery processes
    {:ok,
     %{
       domain: domain,
       discovered_at: DateTime.utc_now(),
       endpoints: [],
       technologies: [],
       vulnerabilities: [],
       status: :discovered
     }}
  end

  @impl true
  def query_threat_intelligence(domain) do
    # Return empty threat intelligence data as default
    # Internal implementation could aggregate from internal sources
    {:ok,
     %{
       domain: domain,
       queried_at: DateTime.utc_now(),
       threats: [],
       reputation_score: 100,
       malware_detected: false,
       phishing_detected: false,
       status: :clean
     }}
  end

  @impl true
  def assess_compliance(domain, frameworks) do
    # Return basic compliance assessment
    # Internal implementation could use internal compliance checkers
    {:ok,
     %{
       domain: domain,
       frameworks: frameworks,
       assessed_at: DateTime.utc_now(),
       gaps: [],
       compliance_score: 100,
       status: :compliant
     }}
  end

  @impl true
  def assess_risk(domain, opts \\ []) do
    # Delegate to the internal UnifiedScorer for risk assessment
    # This maintains existing functionality while removing external dependency
    UnifiedScorer.assess(domain, opts)
  rescue
    error ->
      Logger.warning("[DefaultRiskProvider] Risk assessment failed: #{inspect(error)}")
      {:error, :assessment_failed}
  end
end

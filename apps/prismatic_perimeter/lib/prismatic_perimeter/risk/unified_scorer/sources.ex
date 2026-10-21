defmodule PrismaticPerimeter.Risk.UnifiedScorer.Sources do
  @moduledoc """
  Data-source seam for `PrismaticPerimeter.Risk.UnifiedScorer`.

  The scorer reads three inputs per domain: the attack surface, threat
  intelligence and a compliance assessment. This module declares them as a
  behaviour so a scorer instance can be started with another implementation
  (`UnifiedScorer.start_link(sources: MyFixtureSources)`), which makes the
  whole `assess/calculate_risk/get_trend/compare` path testable on fixture
  data.

  This module is also the default implementation. Its functions wrap the
  production calls unchanged:

  - `attack_surface/1` - `AttackSurface.Monitor.get_current/1`, falling back to
    `AttackSurface.Monitor.discover/1` for a domain that is not monitored yet
  - `threat_intel/1` - `ThreatIntelligence.Aggregator.query/1`
  - `compliance/2` - `Compliance.Assessor.assess/2`

  Every callback returns `{:ok, map}` or `{:error, reason}`. An implementation
  must not turn an error into an empty map: the scorer treats a successful
  result as measured data.

  ## Known gaps in the default implementation

  The default implementation passes through what the wrapped modules return,
  and two of them do not meet that contract yet. Until they do, a scorer on the
  default sources can read an unmeasured input as a clean one:

  - `ThreatIntelligence.Aggregator.query/1` turns a VirusTotal error or missing
    API key, and a ThreatFox error or rate limit, into an empty `{:ok, ...}`
    feed result, so a feed outage reads as "no IOCs".
  - `AttackSurface.Monitor.discover/1` returns `{:ok, surface}` after a failed
    DNS discovery (empty records tagged `dns_error`), with `services: []` when
    the NetworkPipeline is not running or fails, and with a hard-coded
    `vulnerabilities: []`.

  `Compliance.Assessor.assess/2` returns `{:error, reason}` on failure, and the
  scorer also rejects an assessment that reports a framework as
  `:not_assessed`. The assessor evaluates its controls against the same
  `AttackSurface.Monitor` surface, though, so it inherits the discovery gaps
  above. Making the scorer treat an unmeasured factor as unknown rather than
  as zero risk is tracked in #1262.
  """

  alias PrismaticPerimeter.AttackSurface
  alias PrismaticPerimeter.Compliance
  alias PrismaticPerimeter.ThreatIntelligence

  @doc "Returns the attack surface of `domain`."
  @callback attack_surface(domain :: String.t()) :: {:ok, map()} | {:error, term()}

  @doc "Returns the threat intelligence gathered for `domain`."
  @callback threat_intel(domain :: String.t()) :: {:ok, map()} | {:error, term()}

  @doc """
  Returns the compliance assessment of `domain` against `frameworks`, in the
  shape `Compliance.Assessor.assess/2` produces (`:frameworks` with
  `:requirements`, and `:findings`).
  """
  @callback compliance(domain :: String.t(), frameworks :: [atom()]) ::
              {:ok, map()} | {:error, term()}

  @doc "Default `c:attack_surface/1`: the monitored surface, or a fresh discovery."
  @spec attack_surface(String.t()) :: {:ok, map()} | {:error, term()}
  def attack_surface(domain) do
    case AttackSurface.Monitor.get_current(domain) do
      {:ok, surface} -> {:ok, surface}
      {:error, :not_monitored} -> AttackSurface.Monitor.discover(domain)
      error -> error
    end
  end

  @doc "Default `c:threat_intel/1`: the threat-intelligence aggregator."
  @spec threat_intel(String.t()) :: {:ok, map()} | {:error, term()}
  def threat_intel(domain) do
    ThreatIntelligence.Aggregator.query(domain)
  end

  @doc "Default `c:compliance/2`: the compliance assessor."
  @spec compliance(String.t(), [atom()]) :: {:ok, map()} | {:error, term()}
  def compliance(domain, frameworks) do
    Compliance.Assessor.assess(domain, frameworks)
  end
end

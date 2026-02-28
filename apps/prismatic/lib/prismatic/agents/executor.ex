defmodule Prismatic.Agents.Executor do
  @moduledoc """
  Real OSINT agent executor that routes to actual external API integrations.

  This module replaces the MockAgents fallback in OsintCollector, providing
  real data from external OSINT sources like HaveIBeenPwned, domain WHOIS,
  email validation services, and more.

  ## Architecture

  The executor routes requests to specialized service modules:

  - `EmailIntelligence` - Email breach data (HIBP), validation, domain info
  - `OsintEngines` - Multi-source OSINT aggregation
  - `RiskAssessment` - Risk scoring and threat analysis

  ## Configuration

  API keys are loaded from environment variables:

  - `HIBP_API_KEY` - HaveIBeenPwned API key
  - `HUNTER_API_KEY` - Hunter.io API key (email verification)
  - `EMAILREP_API_KEY` - EmailRep.io API key

  ## Examples

      # Execute email intelligence agent
      {:ok, result} = Executor.execute("email-intelligence-specialist", %{
        identifier: "test@example.com"
      })

      # Result includes real breach data
      %{
        agent_id: "email_intelligence_specialist",
        source: "haveibeenpwned",
        data: %{
          breaches: [...],  # Real breach data
          validation: %{...},
          domain_info: %{...}
        }
      }
  """

  require Logger

  alias Prismatic.Agents.Osint.{
    CzechBusiness,
    EmailIntelligence,
    IpIntelligence,
    OsintEngines,
    PersonIntelligence,
    PhoneIntelligence,
    RiskAssessment
  }

  @type agent_id :: String.t()
  @type params :: map()
  @type result :: {:ok, map()} | {:error, term()}

  @doc """
  Execute an OSINT agent with the given parameters.

  Routes the request to the appropriate service module based on agent_id.

  ## Parameters

    - `agent_id` - Agent identifier (string with dashes)
    - `params` - Map containing at least `:identifier` key

  ## Returns

    - `{:ok, result}` - Map with agent_id, data, confidence, source
    - `{:error, reason}` - Error tuple on failure

  ## Examples

      iex> Executor.execute("email-intelligence-specialist", %{identifier: "test@example.com"})
      {:ok, %{agent_id: "email_intelligence_specialist", ...}}
  """
  @spec execute(agent_id(), params()) :: result()
  def execute(agent_id, params) when is_binary(agent_id) and is_map(params) do
    identifier = Map.get(params, :identifier)

    Logger.info("Executing real OSINT agent",
      agent_id: agent_id,
      identifier: identifier
    )

    start_time = System.monotonic_time(:millisecond)

    result =
      case normalize_agent_id(agent_id) do
        :email_intelligence_specialist ->
          EmailIntelligence.execute(identifier, params)

        :osint_engines_specialist ->
          OsintEngines.execute(identifier, params)

        :risk_intelligence_commander ->
          RiskAssessment.execute(identifier, params)

        :identity_intelligence_commander ->
          # Identity verification uses email intelligence + risk assessment
          execute_identity_intelligence(identifier, params)

        :czech_business_intelligence_specialist ->
          # Czech business registry - could integrate ARES API
          execute_czech_business_intelligence(identifier, params)

        :google_hacking_specialist ->
          # Google dorking - execute search queries
          OsintEngines.execute_google_dorks(identifier, params)

        :web_crawler_specialist ->
          # Web crawling - fetch and analyze web pages
          OsintEngines.execute_web_crawl(identifier, params)

        :pattern_analysis_specialist ->
          # Pattern analysis - aggregate and analyze collected data
          RiskAssessment.execute_pattern_analysis(identifier, params)

        :phone_intelligence_specialist ->
          # Phone number intelligence
          PhoneIntelligence.execute(identifier, params)

        :ip_intelligence_specialist ->
          # IP address intelligence with geolocation
          IpIntelligence.execute(identifier, params)

        :person_intelligence_specialist ->
          # Person/name intelligence
          PersonIntelligence.execute(identifier, params)

        :domain_intelligence_specialist ->
          # Domain intelligence - uses OsintEngines for DNS/domain analysis
          OsintEngines.execute(identifier, params)

        :url_intelligence_specialist ->
          # URL intelligence - web crawling
          OsintEngines.execute_web_crawl(identifier, params)

        unknown ->
          Logger.warning("Unknown agent type: #{inspect(unknown)}")
          {:error, {:unknown_agent, agent_id}}
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    Logger.info("OSINT agent execution completed",
      agent_id: agent_id,
      duration_ms: duration_ms,
      success: match?({:ok, _}, result)
    )

    result
  end

  def execute(agent_id, _params) do
    {:error, {:invalid_agent_id, agent_id}}
  end

  @doc """
  Check if an agent is available for execution.

  Currently all agents are available if their API keys are configured.
  """
  @spec available?(agent_id()) :: boolean()
  def available?(agent_id) when is_binary(agent_id) do
    case normalize_agent_id(agent_id) do
      :email_intelligence_specialist ->
        EmailIntelligence.configured?()

      :osint_engines_specialist ->
        OsintEngines.configured?()

      :risk_intelligence_commander ->
        # Doesn't require external API
        true

      :identity_intelligence_commander ->
        EmailIntelligence.configured?()

      :czech_business_intelligence_specialist ->
        # Public API
        true

      _ ->
        # Default to available
        true
    end
  end

  def available?(_), do: false

  # Private helpers

  # Whitelist of valid agent atoms to prevent memory leak from String.to_atom
  @valid_agent_atoms ~w(
    email_intelligence_specialist
    osint_engines_specialist
    risk_intelligence_commander
    identity_intelligence_commander
    czech_business_intelligence_specialist
    google_hacking_specialist
    web_crawler_specialist
    pattern_analysis_specialist
    phone_intelligence_specialist
    ip_intelligence_specialist
    person_intelligence_specialist
    domain_intelligence_specialist
    url_intelligence_specialist
  )a

  @spec normalize_agent_id(String.t()) :: atom()
  defp normalize_agent_id(agent_id) do
    normalized =
      agent_id
      |> String.replace("-", "_")

    # Safe: Only convert to atom if in whitelist, otherwise return unknown
    case Enum.find(@valid_agent_atoms, fn atom -> Atom.to_string(atom) == normalized end) do
      nil -> :unknown_agent
      atom -> atom
    end
  end

  @spec execute_identity_intelligence(String.t(), map()) :: result()
  defp execute_identity_intelligence(identifier, params) do
    # Combine email intelligence with risk assessment for identity verification
    with {:ok, email_data} <- EmailIntelligence.execute(identifier, params),
         {:ok, risk_data} <- RiskAssessment.execute(identifier, params) do
      {:ok,
       %{
         agent_id: "identity_intelligence_commander",
         artifact_type: :analysis,
         confidence: calculate_combined_confidence(email_data, risk_data),
         data: %{
           identifier: identifier,
           identity_confidence: calculate_identity_confidence(email_data),
           verification_sources: extract_verification_sources(email_data),
           correlations: extract_correlations(email_data, risk_data),
           consistency_score: calculate_consistency_score(email_data, risk_data),
           anomalies: detect_anomalies(email_data, risk_data)
         },
         source: "identity_verification",
         metadata: %{
           real_data: true,
           sources: ["email_intelligence", "risk_assessment"],
           generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }
       }}
    else
      {:error, reason} -> {:error, {:identity_verification_failed, reason}}
    end
  end

  @spec execute_czech_business_intelligence(String.t(), map()) :: result()
  defp execute_czech_business_intelligence(ico, params) do
    # Real ARES API integration via CzechBusiness module
    CzechBusiness.execute(ico, params)
  end

  defp calculate_combined_confidence(email_data, risk_data) do
    email_conf = Map.get(email_data, :confidence, 0.5)
    risk_conf = Map.get(risk_data, :confidence, 0.5)
    Float.round((email_conf + risk_conf) / 2, 2)
  end

  defp calculate_identity_confidence(email_data) do
    data = Map.get(email_data, :data, %{})

    scores = [
      if(get_in(data, [:validation, :valid_format]), do: 0.2, else: 0),
      if(get_in(data, [:validation, :mx_records]), do: 0.3, else: 0),
      if(get_in(data, [:validation, :smtp_valid]), do: 0.3, else: 0),
      if(not Enum.empty?(Map.get(data, :breaches, [])), do: 0.2, else: 0.1)
    ]

    Enum.sum(scores) |> Float.round(2)
  end

  defp extract_verification_sources(email_data) do
    data = Map.get(email_data, :data, %{})
    sources = []

    sources =
      if Map.has_key?(data, :breaches),
        do: [%{source: "breach_databases", verified: true, confidence: 0.9} | sources],
        else: sources

    sources =
      if Map.has_key?(data, :validation),
        do: [%{source: "email_validation", verified: true, confidence: 0.85} | sources],
        else: sources

    sources =
      if Map.has_key?(data, :domain_info),
        do: [%{source: "domain_whois", verified: true, confidence: 0.8} | sources],
        else: sources

    sources
  end

  defp extract_correlations(email_data, _risk_data) do
    data = Map.get(email_data, :data, %{})

    correlations = []

    correlations =
      if Map.has_key?(data, :validation) and Map.has_key?(data, :domain_info) do
        [
          %{
            type: "email_domain",
            match: true,
            confidence: 0.9,
            source: "cross_validation"
          }
          | correlations
        ]
      else
        correlations
      end

    correlations
  end

  defp calculate_consistency_score(email_data, risk_data) do
    # Calculate consistency based on data alignment
    email_conf = Map.get(email_data, :confidence, 0.5)
    risk_conf = Map.get(risk_data, :confidence, 0.5)

    # Higher consistency if confidences are similar
    diff = abs(email_conf - risk_conf)
    Float.round(1.0 - diff, 2)
  end

  defp detect_anomalies(email_data, risk_data) do
    anomalies = []

    # Check for high breach count with low risk score
    data = Map.get(email_data, :data, %{})
    breaches = Map.get(data, :breaches, [])
    risk_level = get_in(risk_data, [:data, :risk_level])

    if Enum.count(breaches) > 5 and risk_level in ["low", :low] do
      [%{type: "risk_mismatch", description: "High breach count but low risk score"} | anomalies]
    else
      anomalies
    end
  end
end

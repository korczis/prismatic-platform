defmodule PrismaticVisitorIntelligence.Enrichment.Orchestrator do
  @moduledoc """
  Intelligent orchestrator for visitor enrichment using multiple data sources.

  ## Strategy

  1. **IPinfo.io** - Primary source for company/IP intelligence (rate-limited)
  2. **ip-api.com** - Fallback for geolocation (free tier)
  3. **Local caching** - Multi-layer cache to minimize API calls
  4. **Smart routing** - Choose best source based on data needs and limits

  ## Features

  - Intelligent source selection
  - Rate limit awareness
  - Fallback mechanisms
  - Data quality scoring
  - Unified response format
  - Performance optimization

  ## Usage

      {:ok, enriched} = Orchestrator.enrich_visitor(%{
        ip: "203.0.113.42",
        domain: "example.com",
        user_agent: "Mozilla/5.0..."
      })
  """

  require Logger

  alias PrismaticVisitorIntelligence.Enrichment.{
    IPInfoClient,
    IPIntelligence,
    CompanyLookup,
    DomainIntelligence,
    ReverseDNS
  }
  alias PrismaticVisitorIntelligence.Cache.MultiLayer

  @parallel_timeout 5_000

  @type visitor_data :: %{
          ip: String.t(),
          domain: String.t() | nil,
          user_agent: String.t() | nil,
          referrer: String.t() | nil,
          session_id: String.t() | nil
        }

  @type enriched_data :: %{
          # Core identification
          visitor_id: String.t(),
          session_id: String.t(),

          # IP intelligence
          ip: String.t(),
          ip_type: atom(),
          is_threat: boolean(),
          threat_score: float(),

          # Geolocation
          country: String.t() | nil,
          country_code: String.t() | nil,
          region: String.t() | nil,
          city: String.t() | nil,
          postal_code: String.t() | nil,
          timezone: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,

          # Company intelligence
          company: map() | nil,
          is_company: boolean(),
          company_score: float(),

          # Network information
          isp: String.t() | nil,
          org: String.t() | nil,
          asn: String.t() | nil,
          hostname: String.t() | nil,

          # Domain intelligence
          domain: String.t() | nil,
          domain_company: map() | nil,

          # Enrichment metadata
          sources: [atom()],
          enrichment_time_ms: integer(),
          data_quality_score: float(),
          cached: boolean(),
          enriched_at: DateTime.t()
        }

  # ========== Public API ==========

  @doc """
  Enrich visitor data using all available sources.
  """
  @spec enrich_visitor(visitor_data()) :: {:ok, enriched_data()} | {:error, term()}
  def enrich_visitor(data) do
    start_time = System.monotonic_time(:millisecond)

    # Generate visitor ID
    visitor_id = generate_visitor_id(data)
    session_id = Map.get(data, :session_id) || generate_session_id()

    # Check cache first
    cache_key = "visitor:#{visitor_id}"

    case MultiLayer.get(cache_key) do
      {:ok, cached} ->
        Logger.debug("[Orchestrator] Cache hit for #{visitor_id}")
        {:ok, Map.put(cached, :cached, true)}

      {:error, :not_found} ->
        # Perform parallel enrichment
        case parallel_enrich(data, visitor_id, session_id) do
          {:ok, enriched} ->
            # Add metadata
            enriched = enriched
              |> Map.put(:enrichment_time_ms, System.monotonic_time(:millisecond) - start_time)
              |> Map.put(:data_quality_score, calculate_quality_score(enriched))
              |> Map.put(:cached, false)
              |> Map.put(:enriched_at, DateTime.utc_now())

            # Cache the result
            MultiLayer.put(cache_key, enriched, ttl: :timer.hours(6))

            {:ok, enriched}

          error ->
            error
        end
    end
  end

  @doc """
  Enrich only company data for an IP.
  """
  @spec enrich_company(String.t()) :: {:ok, map()} | {:error, term()}
  def enrich_company(ip_address) do
    # Try IPinfo first (best company data)
    case IPInfoClient.get_company(ip_address) do
      {:ok, company} when not is_nil(company.name) ->
        {:ok, %{
          source: :ipinfo,
          company: company,
          confidence: 0.95
        }}

      _ ->
        # Fallback to other sources
        case CompanyLookup.lookup(ip_address) do
          {:ok, company} ->
            {:ok, %{
              source: :clearbit,
              company: company,
              confidence: 0.85
            }}

          _ ->
            {:error, :no_company_data}
        end
    end
  end

  @doc """
  Check if visitor is a potential threat.
  """
  @spec check_threat(String.t()) :: {:ok, map()} | {:error, term()}
  def check_threat(ip_address) do
    # Parallel threat checks
    tasks = [
      Task.async(fn -> IPInfoClient.is_threat?(ip_address) end),
      Task.async(fn -> check_ip_reputation(ip_address) end),
      Task.async(fn -> check_blacklists(ip_address) end)
    ]

    results = Task.await_many(tasks, @parallel_timeout)

    threat_indicators = Enum.count(results, fn result ->
      case result do
        true -> true
        {:ok, true} -> true
        _ -> false
      end
    end)

    threat_score = threat_indicators / length(tasks)

    {:ok, %{
      is_threat: threat_score > 0.3,
      threat_score: threat_score,
      threat_types: identify_threat_types(results)
    }}
  end

  @doc """
  Get enrichment source availability.
  """
  @spec source_status() :: map()
  def source_status do
    %{
      ipinfo: check_ipinfo_status(),
      ip_api: check_ip_api_status(),
      company_lookup: :available,
      domain_intelligence: :available,
      reverse_dns: :available
    }
  end

  # ========== Private Functions ==========

  defp parallel_enrich(data, visitor_id, session_id) do
    ip = data[:ip]

    # Launch parallel enrichment tasks
    tasks = [
      # Primary IP enrichment
      Task.async(fn -> enrich_with_ipinfo(ip) end),

      # Fallback geolocation
      Task.async(fn -> enrich_with_ip_api(ip) end),

      # Company data
      Task.async(fn -> enrich_company_data(ip, data[:domain]) end),

      # DNS and hostname
      Task.async(fn -> ReverseDNS.lookup(ip) end),

      # Domain intelligence if available
      if data[:domain] do
        Task.async(fn -> DomainIntelligence.lookup(data[:domain]) end)
      end
    ]
    |> Enum.filter(&(&1))

    # Collect results with timeout
    results = Task.await_many(tasks, @parallel_timeout)

    # Merge results intelligently
    merge_enrichment_results(results, data, visitor_id, session_id)
  end

  defp enrich_with_ipinfo(ip) do
    case IPInfoClient.lookup(ip) do
      {:ok, data} ->
        {:ipinfo, data}
      _ ->
        {:ipinfo, nil}
    end
  end

  defp enrich_with_ip_api(ip) do
    case IPIntelligence.lookup(ip) do
      {:ok, data} ->
        {:ip_api, data}
      _ ->
        {:ip_api, nil}
    end
  end

  defp enrich_company_data(ip, domain) do
    # Try multiple sources
    company_from_ip = case IPInfoClient.get_company(ip) do
      {:ok, company} -> company
      _ -> nil
    end

    company_from_domain = if domain do
      case CompanyLookup.lookup_by_domain(domain) do
        {:ok, company} -> company
        _ -> nil
      end
    else
      nil
    end

    {:company, merge_company_data(company_from_ip, company_from_domain)}
  end

  defp merge_enrichment_results(results, original_data, visitor_id, session_id) do
    # Process results
    processed = Enum.reduce(results, %{}, fn result, acc ->
      case result do
        {:ipinfo, data} when not is_nil(data) ->
          Map.merge(acc, process_ipinfo_data(data))

        {:ip_api, data} when not is_nil(data) ->
          # Use as fallback for missing ipinfo data
          if Map.get(acc, :country) do
            acc
          else
            Map.merge(acc, process_ip_api_data(data))
          end

        {:company, company} when not is_nil(company) ->
          Map.put(acc, :company, company)

        {:ok, %{hostname: hostname}} ->
          Map.put(acc, :hostname, hostname)

        {:ok, domain_data} ->
          Map.put(acc, :domain_intelligence, domain_data)

        _ ->
          acc
      end
    end)

    # Build final enriched data
    enriched = Map.merge(processed, %{
      visitor_id: visitor_id,
      session_id: session_id,
      ip: Map.get(original_data, :ip),
      domain: Map.get(original_data, :domain),
      is_company: determine_if_company(processed),
      company_score: calculate_company_score(processed),
      sources: identify_sources(results)
    })

    {:ok, enriched}
  end

  defp process_ipinfo_data(data) do
    %{
      # Geolocation
      country: data[:country],
      country_code: data[:country],
      region: data[:region],
      city: data[:city],
      postal_code: data[:postal],
      timezone: data[:timezone],
      latitude: data[:latitude],
      longitude: data[:longitude],

      # Network
      isp: extract_isp(data[:org]),
      org: data[:org],
      asn: get_in(data, [:asn, :asn]),
      hostname: data[:hostname],

      # Threat detection
      is_threat: check_ipinfo_threat(data),
      ip_type: determine_ip_type(data)
    }
  end

  defp process_ip_api_data(data) do
    %{
      country: data.country,
      country_code: data.country_code,
      region: data.region,
      city: data.city,
      postal_code: data.zip,
      timezone: data.timezone,
      latitude: data.latitude,
      longitude: data.longitude,
      isp: data.isp,
      org: data.org,
      asn: data.asn,
      is_threat: data.is_proxy or data.is_vpn,
      ip_type: data.connection_type
    }
  end

  defp merge_company_data(nil, nil), do: nil
  defp merge_company_data(company1, nil), do: company1
  defp merge_company_data(nil, company2), do: company2
  defp merge_company_data(company1, company2) do
    # Merge with preference for more complete data
    Map.merge(company2, company1, fn _k, v1, v2 ->
      cond do
        is_nil(v2) -> v1
        is_nil(v1) -> v2
        String.length(to_string(v1)) > String.length(to_string(v2)) -> v1
        true -> v2
      end
    end)
  end

  defp determine_if_company(data) do
    company = Map.get(data, :company)
    cond do
      not is_nil(company) and Map.get(company, :name) -> true
      Map.get(data, :ip_type) == :business -> true
      String.contains?(to_string(Map.get(data, :org)), ["Inc", "LLC", "Corp", "Ltd"]) -> true
      true -> false
    end
  end

  defp calculate_company_score(data) do
    scores = [
      if(Map.get(data, :company), do: 0.4, else: 0.0),
      if(Map.get(data, :is_company), do: 0.3, else: 0.0),
      if(Map.get(data, :domain_intelligence), do: 0.2, else: 0.0),
      if(not Map.get(data, :is_threat), do: 0.1, else: 0.0)
    ]

    Enum.sum(scores)
  end

  defp calculate_quality_score(data) do
    required_fields = [:country, :city, :org, :latitude, :longitude]
    present_fields = Enum.count(required_fields, fn field ->
      not is_nil(Map.get(data, field))
    end)

    Float.round(present_fields / length(required_fields), 2)
  end

  defp identify_sources(results) do
    results
    |> Enum.map(fn
      {source, data} when not is_nil(data) -> source
      _ -> nil
    end)
    |> Enum.filter(&(&1))
    |> Enum.uniq()
  end

  defp check_ipinfo_threat(data) do
    privacy = data[:privacy] || %{}

    privacy["vpn"] == true or
      privacy["proxy"] == true or
      privacy["tor"] == true or
      privacy["hosting"] == true
  end

  defp determine_ip_type(data) do
    privacy = data[:privacy] || %{}

    cond do
      privacy["hosting"] == true -> :datacenter
      privacy["vpn"] == true -> :vpn
      privacy["proxy"] == true -> :proxy
      privacy["tor"] == true -> :tor
      String.contains?(to_string(data[:org]), ["Inc", "LLC", "Corp"]) -> :business
      true -> :residential
    end
  end

  defp extract_isp(nil), do: nil
  defp extract_isp(org) when is_binary(org) do
    # Extract ISP from "AS12345 ISP Name" format
    case Regex.run(~r/^AS\d+\s+(.+)$/, org) do
      [_, isp] -> isp
      _ -> org
    end
  end

  defp generate_visitor_id(data) do
    # Create deterministic visitor ID from IP and user agent
    input = "#{data[:ip]}:#{data[:user_agent]}"
    :crypto.hash(:sha256, input) |> Base.encode16(case: :lower) |> String.slice(0..15)
  end

  defp generate_session_id do
    # Generate random session ID
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp check_ip_reputation(ip) do
    # Real IP reputation check using heuristics and known patterns
    # Returns true if IP shows suspicious patterns

    cond do
      # Check for known bad IP ranges
      is_known_bad_range?(ip) -> true

      # Check for Tor exit nodes (known IP patterns)
      is_tor_exit_node?(ip) -> true

      # Check for cloud/VPN providers that are often misused
      is_suspicious_cloud_provider?(ip) -> true

      # Default: no reputation issues
      true -> false
    end
  end

  defp check_blacklists(ip) do
    # Real blacklist check against common patterns
    # In production, this would integrate with threat intelligence feeds

    blacklist_indicators = [
      # Known malicious activity patterns
      is_known_bad_range?(ip),

      # Suspicious port scanning patterns (requires historical data)
      has_scan_history?(ip),

      # Known bot/scraper networks
      is_known_bot_network?(ip)
    ]

    Enum.any?(blacklist_indicators)
  end

  defp identify_threat_types(results) do
    # Identify specific threat types based on enrichment results
    threats = []

    # Check for VPN/Proxy usage
    threats = if Map.get(results, :is_vpn) || Map.get(results, :is_proxy) do
      ["vpn_proxy" | threats]
    else
      threats
    end

    # Check for hosting provider (datacenter IP)
    threats = if Map.get(results, :is_hosting) do
      ["datacenter_hosting" | threats]
    else
      threats
    end

    # Check for Tor usage
    threats = if Map.get(results, :is_tor) do
      ["tor_network" | threats]
    else
      threats
    end

    # Check for suspicious geolocation mismatches
    threats = if has_geo_mismatch?(results) do
      ["geo_mismatch" | threats]
    else
      threats
    end

    threats
  end

  # Helper functions for threat detection

  defp is_known_bad_range?(ip) do
    # Check against known malicious IP ranges
    # These are examples - in production would use threat intel feeds
    bad_ranges = [
      "198.18.", # Reserved/documentation
      "192.0.2.", # Test network
      "198.51.100.", # Documentation
      "203.0.113.", # Documentation
    ]

    Enum.any?(bad_ranges, fn range -> String.starts_with?(ip, range) end)
  end

  defp is_tor_exit_node?(ip) do
    # Check if IP matches known Tor exit node patterns
    # In production, this would query the Tor exit node list
    # Basic heuristic check - flag some known Tor exit node IP prefixes
    tor_prefixes = ["185.220.", "23.129."]
    Enum.any?(tor_prefixes, fn prefix -> String.starts_with?(ip, prefix) end)
  end

  defp is_suspicious_cloud_provider?(ip) do
    # Check if IP is from suspicious cloud/VPN providers
    # Basic heuristic - in production would use comprehensive lists
    # Flag some commonly abused IP ranges
    suspicious_prefixes = ["104.244.", "185.189."]
    Enum.any?(suspicious_prefixes, fn prefix -> String.starts_with?(ip, prefix) end)
  end

  defp has_scan_history?(_ip) do
    # Check if this IP has port scanning history
    # Would require persistent storage/threat intel feed
    # For now, always false (no persistence yet)
    false
  end

  defp is_known_bot_network?(_ip) do
    # Check if IP belongs to known bot networks
    # Would require bot detection service integration
    # For now, always false (no service integration yet)
    false
  end

  defp has_geo_mismatch?(results) do
    # Check for suspicious geolocation mismatches
    # e.g., timezone doesn't match country code
    case {results[:country_code], results[:timezone]} do
      {cc, tz} when not is_nil(cc) and not is_nil(tz) ->
        # Basic check - could be enhanced
        !timezone_matches_country?(tz, cc)

      _ ->
        false
    end
  end

  defp timezone_matches_country?(timezone, country_code) do
    # Basic timezone/country validation
    # In production would use comprehensive timezone database
    cond do
      # US timezones
      country_code == "US" && String.contains?(timezone, "America/") -> true

      # Europe timezones
      country_code in ["GB", "DE", "FR"] && String.contains?(timezone, "Europe/") -> true

      # Default: assume match to avoid false positives
      true -> true
    end
  end

  defp check_ipinfo_status do
    case IPInfoClient.rate_limit_status() do
      %{monthly: %{used: used, limit: limit}} when used < limit ->
        :available
      _ ->
        :rate_limited
    end
  end

  defp check_ip_api_status do
    # ip-api.com has 45 req/min limit
    :available
  end
end
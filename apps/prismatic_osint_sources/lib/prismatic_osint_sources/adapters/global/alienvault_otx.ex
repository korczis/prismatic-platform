defmodule PrismaticOsintSources.Adapters.Global.AlienVaultOTX do
  @moduledoc """
  AlienVault Open Threat Exchange (OTX) OSINT adapter.

  Provides threat intelligence data from the world's largest open threat
  intelligence community. Supports IP, domain, URL, file hash, and CVE lookups.

  ## Features

  - **Pulse Intelligence**: Access to community-shared threat intelligence
  - **Indicator Analysis**: IP, domain, URL, file hash analysis
  - **CVE Lookup**: Vulnerability information and related indicators
  - **Geolocation**: IP geolocation data
  - **Malware Analysis**: File hash reputation and analysis

  ## API Documentation

  - https://otx.alienvault.com/api
  - Rate Limits: 1000 requests/hour for free tier

  ## Usage

      {:ok, state} = AlienVaultOTX.init(api_key: "***REMOVED***")
      {:ok, findings} = AlienVaultOTX.run("8.8.8.8", state)

  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-alienvault-otx",
    name: "AlienVault OTX",
    description: "Open threat exchange for collaborative threat intelligence",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "IOC Value",
        required: true,
        placeholder: "domain, IP, or hash"
      }
    ],
    requires_auth: true,
    auth_env_var: "OTX_API_KEY",
    tags: ["global", "threat", "intelligence", "otx", "alienvault"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://otx.alienvault.com/api/v1"
  @default_timeout 30_000

  # Indicator types supported by OTX
  @indicator_types %{
    ipv4: "IPv4",
    ipv6: "IPv6",
    domain: "domain",
    hostname: "hostname",
    url: "url",
    md5: "file",
    sha1: "file",
    sha256: "file",
    cve: "cve"
  }

  # Section endpoints for different indicator types
  @sections %{
    ipv4: ["general", "reputation", "geo", "malware", "url_list", "passive_dns"],
    domain: ["general", "geo", "malware", "url_list", "passive_dns", "whois"],
    url: ["general", "url_list"],
    file: ["general", "analysis"],
    cve: ["general"]
  }

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :alienvault_otx

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ALIENVAULT_OTX_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("alienvault_otx"),
           {:ok, indicator_type, query} <- parse_subject(subject),
           {:ok, data} <- fetch_indicator_data(indicator_type, query, state) do
        findings = build_findings(indicator_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Query Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ipv4?(subject) -> {:ok, :ipv4, subject}
      valid_ipv6?(subject) -> {:ok, :ipv6, subject}
      valid_md5?(subject) -> {:ok, :md5, subject}
      valid_sha1?(subject) -> {:ok, :sha1, subject}
      valid_sha256?(subject) -> {:ok, :sha256, subject}
      valid_cve?(subject) -> {:ok, :cve, subject}
      valid_url?(subject) -> {:ok, :url, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_indicator}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ipv4, ip}
  defp parse_subject(%{ipv6: ip}), do: {:ok, :ipv6, ip}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{url: url}), do: {:ok, :url, url}
  defp parse_subject(%{hash: hash}), do: detect_hash_type(hash)
  defp parse_subject(%{md5: hash}), do: {:ok, :md5, hash}
  defp parse_subject(%{sha1: hash}), do: {:ok, :sha1, hash}
  defp parse_subject(%{sha256: hash}), do: {:ok, :sha256, hash}
  defp parse_subject(%{cve: cve}), do: {:ok, :cve, cve}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # API Requests
  # ============================================================================

  @spec fetch_indicator_data(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp fetch_indicator_data(indicator_type, query, state) do
    endpoint_type = get_endpoint_type(indicator_type)
    sections = Map.get(@sections, endpoint_type, ["general"])

    # Fetch data from all relevant sections
    results =
      Enum.reduce_while(sections, {:ok, %{}}, fn section, {:ok, acc} ->
        case fetch_section(indicator_type, query, section, state) do
          {:ok, data} -> {:cont, {:ok, Map.put(acc, section, data)}}
          {:error, :not_found} -> {:cont, {:ok, acc}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case results do
      {:ok, data} when map_size(data) > 0 -> {:ok, data}
      {:ok, _} -> {:error, :no_data}
      error -> error
    end
  end

  @spec fetch_section(atom(), String.t(), String.t(), state()) ::
          {:ok, map()} | {:error, term()}
  defp fetch_section(indicator_type, query, section, state) do
    with_circuit_breaker(
      fn ->
        endpoint_type = get_endpoint_type(indicator_type)
        indicator_name = Map.get(@indicator_types, indicator_type, "IPv4")

        url =
          case endpoint_type do
            :file -> "#{state.base_url}/indicators/file/#{query}/#{section}"
            :cve -> "#{state.base_url}/indicators/cve/#{query}/#{section}"
            _ -> "#{state.base_url}/indicators/#{indicator_name}/#{query}/#{section}"
          end

        headers = [
          {"X-OTX-API-KEY", state.api_key},
          {"Accept", "application/json"},
          {"User-Agent", "PrismaticOSINT/1.0"}
        ]

        case :httpc.request(
               :get,
               {String.to_charlist(url), headers},
               [timeout: state.timeout],
               []
             ) do
          {:ok, {{_, 200, _}, _headers, body}} ->
            {:ok, Jason.decode!(List.to_string(body))}

          {:ok, {{_, 404, _}, _, _}} ->
            {:error, :not_found}

          {:ok, {{_, 429, _}, _, _}} ->
            {:error, :rate_limited}

          {:ok, {{_, status, _}, _, body}} ->
            Logger.warning("AlienVault OTX API error: #{status} - #{body}")
            {:error, {:api_error, status}}

          {:error, reason} ->
            Logger.error("AlienVault OTX HTTP error: #{inspect(reason)}")
            {:error, {:http_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec get_endpoint_type(atom()) :: atom()
  defp get_endpoint_type(:md5), do: :file
  defp get_endpoint_type(:sha1), do: :file
  defp get_endpoint_type(:sha256), do: :file
  defp get_endpoint_type(:cve), do: :cve
  defp get_endpoint_type(:ipv4), do: :ipv4
  defp get_endpoint_type(:ipv6), do: :ipv4
  defp get_endpoint_type(:domain), do: :domain
  defp get_endpoint_type(:hostname), do: :domain
  defp get_endpoint_type(:url), do: :url
  defp get_endpoint_type(other), do: other

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(indicator_type, query, data) do
    findings = []

    findings = findings ++ build_general_finding(indicator_type, query, data)
    findings = findings ++ build_reputation_findings(query, data)
    findings = findings ++ build_geo_findings(query, data)
    findings = findings ++ build_malware_findings(query, data)
    findings = findings ++ build_dns_findings(query, data)
    findings = findings ++ build_pulse_findings(query, data)

    findings
  end

  @spec build_general_finding(atom(), String.t(), map()) :: [Finding.t()]
  defp build_general_finding(indicator_type, query, data) do
    general = Map.get(data, "general", %{})

    if map_size(general) > 0 do
      pulse_count = Map.get(general, "pulse_info", %{}) |> Map.get("count", 0)
      validation = Map.get(general, "validation", [])

      risk_level = calculate_risk_level(pulse_count, validation)

      [
        Finding.new(
          title: "AlienVault OTX: #{format_indicator_type(indicator_type)} Intelligence",
          snippet: build_general_snippet(general, pulse_count),
          category: :technical,
          risk_level: risk_level,
          confidence: calculate_confidence(pulse_count),
          source_type: :tech_analysis,
          source_ref: "https://otx.alienvault.com/indicator/#{indicator_type}/#{query}",
          metadata: %{
            provider: "alienvault_otx",
            indicator_type: indicator_type,
            indicator: query,
            pulse_count: pulse_count,
            validation: validation,
            sections: Map.get(general, "sections", []),
            type: Map.get(general, "type", "unknown"),
            type_title: Map.get(general, "type_title", "Unknown")
          }
        )
      ]
    else
      []
    end
  end

  @spec build_reputation_findings(String.t(), map()) :: [Finding.t()]
  defp build_reputation_findings(query, data) do
    reputation = Map.get(data, "reputation", %{})

    if map_size(reputation) > 0 do
      reputation_score = Map.get(reputation, "reputation", 0)
      activities = Map.get(reputation, "activities", [])

      risk_level =
        cond do
          reputation_score > 50 -> :critical
          reputation_score > 20 -> :high
          reputation_score > 5 -> :medium
          true -> :low
        end

      [
        Finding.new(
          title: "AlienVault OTX: Reputation Score #{reputation_score}",
          snippet: build_reputation_snippet(reputation, activities),
          category: :reputation,
          risk_level: risk_level,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://otx.alienvault.com",
          metadata: %{
            provider: "alienvault_otx",
            indicator: query,
            reputation_score: reputation_score,
            activities: Enum.take(activities, 10),
            first_seen: Map.get(reputation, "first_seen"),
            last_seen: Map.get(reputation, "last_seen")
          }
        )
      ]
    else
      []
    end
  end

  @spec build_geo_findings(String.t(), map()) :: [Finding.t()]
  defp build_geo_findings(query, data) do
    geo = Map.get(data, "geo", %{})

    if map_size(geo) > 0 do
      country = Map.get(geo, "country_name", "Unknown")
      city = Map.get(geo, "city", "Unknown")
      asn = Map.get(geo, "asn", "Unknown")

      [
        Finding.new(
          title: "AlienVault OTX: Geolocation - #{country}",
          snippet: "Location: #{city}, #{country} | ASN: #{asn}",
          category: :technical,
          risk_level: :low,
          confidence: 0.9,
          source_type: :tech_analysis,
          source_ref: "https://otx.alienvault.com",
          metadata: %{
            provider: "alienvault_otx",
            indicator: query,
            country_code: Map.get(geo, "country_code"),
            country_name: country,
            city: city,
            region: Map.get(geo, "region"),
            latitude: Map.get(geo, "latitude"),
            longitude: Map.get(geo, "longitude"),
            asn: asn,
            area_code: Map.get(geo, "area_code"),
            continent_code: Map.get(geo, "continent_code")
          }
        )
      ]
    else
      []
    end
  end

  @spec build_malware_findings(String.t(), map()) :: [Finding.t()]
  defp build_malware_findings(query, data) do
    malware = Map.get(data, "malware", %{})
    samples = Map.get(malware, "data", [])

    case samples do
      [_ | _] ->
        [
          Finding.new(
            title: "AlienVault OTX: #{length(samples)} Malware Sample(s) Associated",
            snippet: build_malware_snippet(samples),
            category: :technical,
            risk_level: :critical,
            confidence: 0.95,
            source_type: :tech_analysis,
            source_ref: "https://otx.alienvault.com",
            metadata: %{
              provider: "alienvault_otx",
              indicator: query,
              malware_count: length(samples),
              samples:
                Enum.take(samples, 5)
                |> Enum.map(fn s ->
                  %{
                    hash: Map.get(s, "hash"),
                    detections: Map.get(s, "detections", %{}),
                    date: Map.get(s, "date")
                  }
                end)
            }
          )
        ]

      [] ->
        []
    end
  end

  @spec build_dns_findings(String.t(), map()) :: [Finding.t()]
  defp build_dns_findings(query, data) do
    dns = Map.get(data, "passive_dns", %{})
    records = Map.get(dns, "passive_dns", [])

    case records do
      [_ | _] ->
        [
          Finding.new(
            title: "AlienVault OTX: #{length(records)} Passive DNS Record(s)",
            snippet: build_dns_snippet(records),
            category: :technical,
            risk_level: :low,
            confidence: 0.9,
            source_type: :tech_analysis,
            source_ref: "https://otx.alienvault.com",
            metadata: %{
              provider: "alienvault_otx",
              indicator: query,
              dns_count: length(records),
              records:
                Enum.take(records, 10)
                |> Enum.map(fn r ->
                  %{
                    hostname: Map.get(r, "hostname"),
                    address: Map.get(r, "address"),
                    record_type: Map.get(r, "record_type"),
                    first_seen: Map.get(r, "first"),
                    last_seen: Map.get(r, "last")
                  }
                end)
            }
          )
        ]

      [] ->
        []
    end
  end

  @spec build_pulse_findings(String.t(), map()) :: [Finding.t()]
  defp build_pulse_findings(query, data) do
    general = Map.get(data, "general", %{})
    pulse_info = Map.get(general, "pulse_info", %{})
    pulses = Map.get(pulse_info, "pulses", [])

    Enum.take(pulses, 5)
    |> Enum.map(fn pulse ->
      tags = Map.get(pulse, "tags", [])
      targeted_countries = Map.get(pulse, "targeted_countries", [])
      malware_families = Map.get(pulse, "malware_families", [])

      risk_level =
        cond do
          match?([_ | _], malware_families) -> :high
          "malware" in tags or "apt" in tags -> :high
          match?([_, _, _, _ | _], tags) -> :medium
          true -> :low
        end

      Finding.new(
        title: "OTX Pulse: #{Map.get(pulse, "name", "Unknown Pulse")}",
        snippet: build_pulse_snippet(pulse),
        category: :technical,
        risk_level: risk_level,
        confidence: calculate_pulse_confidence(pulse),
        source_type: :tech_analysis,
        source_ref: "https://otx.alienvault.com/pulse/#{Map.get(pulse, "id")}",
        metadata: %{
          provider: "alienvault_otx",
          indicator: query,
          pulse_id: Map.get(pulse, "id"),
          pulse_name: Map.get(pulse, "name"),
          author: Map.get(pulse, "author_name"),
          created: Map.get(pulse, "created"),
          modified: Map.get(pulse, "modified"),
          tags: tags,
          targeted_countries: targeted_countries,
          malware_families: malware_families,
          indicator_count: Map.get(pulse, "indicator_count", 0),
          subscriber_count: Map.get(pulse, "subscriber_count", 0)
        }
      )
    end)
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_general_snippet(map(), integer()) :: String.t()
  defp build_general_snippet(general, pulse_count) do
    type = Map.get(general, "type_title", "Unknown")
    sections = Map.get(general, "sections", []) |> Enum.join(", ")

    """
    Type: #{type}
    Referenced in #{pulse_count} threat pulse(s)
    Available sections: #{sections}
    """
    |> String.trim()
  end

  @spec build_reputation_snippet(map(), list()) :: String.t()
  defp build_reputation_snippet(reputation, activities) do
    score = Map.get(reputation, "reputation", 0)
    first_seen = Map.get(reputation, "first_seen", "Unknown")
    last_seen = Map.get(reputation, "last_seen", "Unknown")

    activity_summary =
      activities
      |> Enum.take(3)
      |> Enum.map(&Map.get(&1, "name", "Unknown"))
      |> Enum.join(", ")

    """
    Reputation Score: #{score}/100
    First Seen: #{first_seen} | Last Seen: #{last_seen}
    Activities: #{if activity_summary == "", do: "None detected", else: activity_summary}
    """
    |> String.trim()
  end

  @spec build_malware_snippet(list()) :: String.t()
  defp build_malware_snippet(samples) do
    sample_info =
      samples
      |> Enum.take(3)
      |> Enum.map(fn s ->
        hash = Map.get(s, "hash", "Unknown") |> String.slice(0, 16)
        date = Map.get(s, "date", "Unknown")
        "#{hash}... (#{date})"
      end)
      |> Enum.join(", ")

    "#{length(samples)} malware sample(s) associated: #{sample_info}"
  end

  @spec build_dns_snippet(list()) :: String.t()
  defp build_dns_snippet(records) do
    record_info =
      records
      |> Enum.take(3)
      |> Enum.map(fn r ->
        hostname = Map.get(r, "hostname", "Unknown")
        "#{hostname}"
      end)
      |> Enum.join(", ")

    "#{length(records)} DNS record(s): #{record_info}"
  end

  @spec build_pulse_snippet(map()) :: String.t()
  defp build_pulse_snippet(pulse) do
    description = Map.get(pulse, "description", "") |> String.slice(0, 200)
    tags = Map.get(pulse, "tags", []) |> Enum.take(5) |> Enum.join(", ")
    author = Map.get(pulse, "author_name", "Unknown")

    """
    #{description}#{if String.length(description) >= 200, do: "...", else: ""}
    Tags: #{if tags == "", do: "None", else: tags}
    Author: #{author}
    """
    |> String.trim()
  end

  # ============================================================================
  # Risk & Confidence Calculations
  # ============================================================================

  @spec calculate_risk_level(integer(), list()) :: atom()
  defp calculate_risk_level(pulse_count, validation) do
    has_validation_issues = match?([_ | _], validation)

    cond do
      pulse_count > 50 or has_validation_issues -> :critical
      pulse_count > 20 -> :high
      pulse_count > 5 -> :medium
      true -> :low
    end
  end

  @spec calculate_confidence(integer()) :: float()
  defp calculate_confidence(pulse_count) do
    cond do
      pulse_count > 100 -> 0.99
      pulse_count > 50 -> 0.95
      pulse_count > 20 -> 0.90
      pulse_count > 5 -> 0.80
      pulse_count > 0 -> 0.70
      true -> 0.50
    end
  end

  @spec calculate_pulse_confidence(map()) :: float()
  defp calculate_pulse_confidence(pulse) do
    subscriber_count = Map.get(pulse, "subscriber_count", 0)
    indicator_count = Map.get(pulse, "indicator_count", 0)

    base = 0.7

    subscriber_bonus =
      cond do
        subscriber_count > 1000 -> 0.15
        subscriber_count > 100 -> 0.10
        subscriber_count > 10 -> 0.05
        true -> 0.0
      end

    indicator_bonus =
      cond do
        indicator_count > 100 -> 0.10
        indicator_count > 20 -> 0.05
        true -> 0.0
      end

    min(base + subscriber_bonus + indicator_bonus, 0.99)
  end

  # ============================================================================
  # Validation Helpers
  # ============================================================================

  @spec valid_ipv4?(String.t()) :: boolean()
  defp valid_ipv4?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, {_, _, _, _}} -> true
      _ -> false
    end
  end

  @spec valid_ipv6?(String.t()) :: boolean()
  defp valid_ipv6?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, {_, _, _, _, _, _, _, _}} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

  @spec valid_md5?(String.t()) :: boolean()
  defp valid_md5?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32}$/)
  end

  @spec valid_sha1?(String.t()) :: boolean()
  defp valid_sha1?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{40}$/)
  end

  @spec valid_sha256?(String.t()) :: boolean()
  defp valid_sha256?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{64}$/)
  end

  @spec valid_cve?(String.t()) :: boolean()
  defp valid_cve?(string) do
    String.match?(string, ~r/^CVE-\d{4}-\d{4,}$/i)
  end

  @spec detect_hash_type(String.t()) :: {:ok, atom(), String.t()} | {:error, :invalid_hash}
  defp detect_hash_type(hash) do
    cond do
      valid_md5?(hash) -> {:ok, :md5, hash}
      valid_sha1?(hash) -> {:ok, :sha1, hash}
      valid_sha256?(hash) -> {:ok, :sha256, hash}
      true -> {:error, :invalid_hash}
    end
  end

  @spec format_indicator_type(atom()) :: String.t()
  defp format_indicator_type(:ipv4), do: "IPv4"
  defp format_indicator_type(:ipv6), do: "IPv6"
  defp format_indicator_type(:domain), do: "Domain"
  defp format_indicator_type(:url), do: "URL"
  defp format_indicator_type(:md5), do: "MD5 Hash"
  defp format_indicator_type(:sha1), do: "SHA1 Hash"
  defp format_indicator_type(:sha256), do: "SHA256 Hash"
  defp format_indicator_type(:cve), do: "CVE"
  defp format_indicator_type(other), do: to_string(other)

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :alienvault_otx, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

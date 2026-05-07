defmodule PrismaticOsintSources.Adapters.Global.GreyNoise do
  @moduledoc """
  GreyNoise OSINT provider for internet noise and threat intelligence.

  GreyNoise identifies IP addresses generating internet background noise:
  - Mass scanning
  - Search engines
  - Botnets
  - Vulnerability scanners
  - Worms

  ## Configuration

      config :prismatic_osint_sources, :greynoise,
        api_key: System.get_env("GREYNOISE_API_KEY"),
        base_url: "https://api.greynoise.io/v3",
        timeout: 30_000

  ## API Endpoints Used

  - `/community/{ip}` - Community API (free)
  - `/v2/noise/context/{ip}` - Full IP context
  - `/v2/noise/quick/{ip}` - Quick check
  - `/v2/riot/{ip}` - RIOT (Rule It OuT) common services

  ## Rate Limits

  - Community: 50 requests/day
  - Enterprise: Based on subscription

  ## Usage

      {:ok, state} = GreyNoise.init(api_key: "***REMOVED***")
      {:ok, findings} = GreyNoise.run("1.2.3.4", state)
      {:ok, findings} = GreyNoise.run(%{ip: "1.2.3.4"}, state)
      {:ok, findings} = GreyNoise.run(%{quick: "1.2.3.4"}, state)
      {:ok, findings} = GreyNoise.run(%{riot: "8.8.8.8"}, state)

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-greynoise",
    name: "GreyNoise",
    category: :global,
    description: "Internet-wide scanner and noise intelligence service",
    api_style: :provider,
    input_fields: [
      %{name: :query, type: :ip, label: "IP Address", placeholder: "8.8.8.8", required: true}
    ],
    requires_auth: true,
    auth_env_var: "GREYNOISE_API_KEY",
    tags: ["global", "ip", "noise", "scanning", "greynoise"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://api.greynoise.io"
  @default_timeout 30_000
  @source_name "greynoise"

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)

    state = %{
      api_key: api_key,
      base_url: Keyword.get(opts, :base_url, @base_url),
      timeout: Keyword.get(opts, :timeout, @default_timeout)
    }

    {:ok, state}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        case determine_query_type(subject) do
          {:community, ip} -> community_lookup(ip, state)
          {:context, ip} -> context_lookup(ip, state)
          {:quick, ip} -> quick_lookup(ip, state)
          {:riot, ip} -> riot_lookup(ip, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :greynoise

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:community, String.t()}
          | {:context, String.t()}
          | {:quick, String.t()}
          | {:riot, String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    if valid_ip?(subject) do
      {:community, subject}
    else
      {:error, :invalid_ip}
    end
  end

  defp determine_query_type(%{ip: ip}) when is_binary(ip), do: {:community, ip}
  defp determine_query_type(%{community: ip}) when is_binary(ip), do: {:community, ip}
  defp determine_query_type(%{context: ip}) when is_binary(ip), do: {:context, ip}
  defp determine_query_type(%{quick: ip}) when is_binary(ip), do: {:quick, ip}
  defp determine_query_type(%{riot: ip}) when is_binary(ip), do: {:riot, ip}
  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec community_lookup(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp community_lookup(ip, state) do
    url = "#{state.base_url}/v3/community/#{ip}"

    case make_request(url, state) do
      {:ok, data} ->
        findings = parse_community_response(data, ip)
        {:ok, findings}

      {:error, :not_found} ->
        {:ok, [create_not_seen_finding(ip)]}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec context_lookup(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp context_lookup(ip, state) do
    if is_nil(state.api_key) or state.api_key == "" do
      {:error, :missing_api_key}
    else
      url = "#{state.base_url}/v2/noise/context/#{ip}"

      case make_authenticated_request(url, state) do
        {:ok, data} ->
          findings = parse_context_response(data, ip)
          {:ok, findings}

        {:error, :not_found} ->
          {:ok, [create_not_seen_finding(ip)]}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @spec quick_lookup(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp quick_lookup(ip, state) do
    if is_nil(state.api_key) or state.api_key == "" do
      {:error, :missing_api_key}
    else
      url = "#{state.base_url}/v2/noise/quick/#{ip}"

      case make_authenticated_request(url, state) do
        {:ok, data} ->
          findings = parse_quick_response(data, ip)
          {:ok, findings}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @spec riot_lookup(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp riot_lookup(ip, state) do
    if is_nil(state.api_key) or state.api_key == "" do
      {:error, :missing_api_key}
    else
      url = "#{state.base_url}/v2/riot/#{ip}"

      case make_authenticated_request(url, state) do
        {:ok, data} ->
          findings = parse_riot_response(data, ip)
          {:ok, findings}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @spec parse_community_response(map(), String.t()) :: [Finding.t()]
  defp parse_community_response(data, ip) do
    noise = Map.get(data, "noise", false)
    riot = Map.get(data, "riot", false)
    classification = Map.get(data, "classification", "unknown")
    name = Map.get(data, "name", "Unknown")
    link = Map.get(data, "link", "https://viz.greynoise.io/ip/#{ip}")
    last_seen = Map.get(data, "last_seen")
    message = Map.get(data, "message", "")

    [
      Finding.new(
        title: "GreyNoise Analysis: #{ip}",
        snippet: build_community_snippet(data),
        category: :technical,
        risk_level: assess_community_risk(noise, riot, classification),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: link,
        metadata: %{
          provider: "greynoise",
          ip: ip,
          noise: noise,
          riot: riot,
          classification: classification,
          name: name,
          last_seen: last_seen,
          message: message
        }
      )
    ]
  end

  @spec parse_context_response(map(), String.t()) :: [Finding.t()]
  defp parse_context_response(data, ip) do
    seen = Map.get(data, "seen", false)

    if not seen do
      [create_not_seen_finding(ip)]
    else
      classification = Map.get(data, "classification", "unknown")
      actor = Map.get(data, "actor", "unknown")
      first_seen = Map.get(data, "first_seen")
      last_seen = Map.get(data, "last_seen")
      tags = Map.get(data, "tags", [])
      cve = Map.get(data, "cve", [])
      metadata = Map.get(data, "metadata", %{})
      raw_data = Map.get(data, "raw_data", %{})

      main_finding =
        Finding.new(
          title: "GreyNoise Context: #{ip}",
          snippet: build_context_snippet(data),
          category: :technical,
          risk_level: assess_context_risk(classification, tags, cve),
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://viz.greynoise.io/ip/#{ip}",
          metadata: %{
            provider: "greynoise",
            ip: ip,
            seen: seen,
            classification: classification,
            actor: actor,
            first_seen: first_seen,
            last_seen: last_seen,
            tags: tags,
            cve: cve,
            spoofable: Map.get(data, "spoofable"),
            vpn: Map.get(data, "vpn"),
            vpn_service: Map.get(data, "vpn_service"),
            bot: Map.get(data, "bot"),
            tor: Map.get(metadata, "tor"),
            os: Map.get(metadata, "os"),
            city: Map.get(metadata, "city"),
            country: Map.get(metadata, "country"),
            country_code: Map.get(metadata, "country_code"),
            asn: Map.get(metadata, "asn"),
            organization: Map.get(metadata, "organization"),
            rdns: Map.get(metadata, "rdns"),
            scan_ports: get_in(raw_data, ["scan", Access.all(), "port"]) || [],
            web_paths: get_in(raw_data, ["web", "paths"]) || [],
            ja3_fingerprints: get_in(raw_data, ["ja3", Access.all(), "fingerprint"]) || []
          }
        )

      # CVE findings
      cve_findings =
        cve
        |> Enum.take(5)
        |> Enum.map(fn cve_id ->
          Finding.new(
            title: "GreyNoise CVE Activity: #{cve_id}",
            snippet: "IP #{ip} observed exploiting #{cve_id}",
            category: :technical,
            risk_level: :critical,
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://nvd.nist.gov/vuln/detail/#{cve_id}",
            metadata: %{
              provider: "greynoise",
              ip: ip,
              cve: cve_id,
              classification: classification
            }
          )
        end)

      # Tag findings
      tag_findings =
        tags
        |> Enum.take(5)
        |> Enum.map(fn tag ->
          Finding.new(
            title: "GreyNoise Activity Tag: #{tag}",
            snippet: "IP #{ip} tagged with #{tag}",
            category: :technical,
            risk_level: assess_tag_risk(tag),
            confidence: 0.88,
            source_type: :tech_analysis,
            source_ref: "https://viz.greynoise.io/ip/#{ip}",
            metadata: %{
              provider: "greynoise",
              ip: ip,
              tag: tag,
              classification: classification
            }
          )
        end)

      [main_finding | cve_findings ++ tag_findings]
    end
  end

  @spec parse_quick_response(map(), String.t()) :: [Finding.t()]
  defp parse_quick_response(data, ip) do
    noise = Map.get(data, "noise", false)
    riot = Map.get(data, "riot", false)
    code = Map.get(data, "code", "")

    [
      Finding.new(
        title: "GreyNoise Quick Check: #{ip}",
        snippet: build_quick_snippet(noise, riot, code),
        category: :technical,
        risk_level: assess_quick_risk(noise, riot),
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://viz.greynoise.io/ip/#{ip}",
        metadata: %{
          provider: "greynoise",
          ip: ip,
          noise: noise,
          riot: riot,
          code: code
        }
      )
    ]
  end

  @spec parse_riot_response(map(), String.t()) :: [Finding.t()]
  defp parse_riot_response(data, ip) do
    riot = Map.get(data, "riot", false)
    name = Map.get(data, "name", "Unknown")
    category = Map.get(data, "category", "unknown")
    trust_level = Map.get(data, "trust_level", "unknown")
    description = Map.get(data, "description", "")
    explanation = Map.get(data, "explanation", "")
    last_updated = Map.get(data, "last_updated")
    reference = Map.get(data, "reference", "")

    [
      Finding.new(
        title: "GreyNoise RIOT: #{ip}",
        snippet: build_riot_snippet(data),
        category: :technical,
        risk_level: if(riot, do: :low, else: :medium),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://viz.greynoise.io/ip/#{ip}",
        metadata: %{
          provider: "greynoise",
          ip: ip,
          riot: riot,
          name: name,
          category: category,
          trust_level: trust_level,
          description: description,
          explanation: explanation,
          last_updated: last_updated,
          reference: reference
        }
      )
    ]
  end

  @spec create_not_seen_finding(String.t()) :: Finding.t()
  defp create_not_seen_finding(ip) do
    Finding.new(
      title: "GreyNoise: IP Not Observed",
      snippet: "IP #{ip} has not been observed generating internet noise",
      category: :technical,
      risk_level: :low,
      confidence: 0.90,
      source_type: :tech_analysis,
      source_ref: "https://viz.greynoise.io/ip/#{ip}",
      metadata: %{
        provider: "greynoise",
        ip: ip,
        seen: false,
        noise: false
      }
    )
  end

  @spec build_community_snippet(map()) :: String.t()
  defp build_community_snippet(data) do
    noise = Map.get(data, "noise", false)
    riot = Map.get(data, "riot", false)
    classification = Map.get(data, "classification", "unknown")
    name = Map.get(data, "name", "Unknown")

    parts =
      [
        if(noise, do: "NOISE", else: "NOT NOISE"),
        if(riot, do: "RIOT (Benign Service)", else: nil),
        "Classification: #{classification}",
        if(name != "Unknown", do: "Name: #{name}", else: nil)
      ]
      |> Enum.reject(&is_nil/1)

    Enum.join(parts, " | ")
  end

  @spec build_context_snippet(map()) :: String.t()
  defp build_context_snippet(data) do
    classification = Map.get(data, "classification", "unknown")
    actor = Map.get(data, "actor", "unknown")
    tags = Map.get(data, "tags", [])
    cve = Map.get(data, "cve", [])
    metadata = Map.get(data, "metadata", %{})
    country = Map.get(metadata, "country", "Unknown")

    parts =
      [
        "Class: #{classification}",
        if(actor != "unknown", do: "Actor: #{actor}", else: nil),
        "Country: #{country}",
        if(match?([_ | _], tags), do: "Tags: #{length(tags)}", else: nil),
        if(match?([_ | _], cve), do: "CVEs: #{length(cve)}", else: nil)
      ]
      |> Enum.reject(&is_nil/1)

    Enum.join(parts, " | ")
  end

  @spec build_quick_snippet(boolean(), boolean(), String.t()) :: String.t()
  defp build_quick_snippet(noise, riot, code) do
    status =
      cond do
        riot -> "Benign Service (RIOT)"
        noise -> "Internet Scanner/Noise"
        true -> "Not observed in GreyNoise"
      end

    "#{status} (Code: #{code})"
  end

  @spec build_riot_snippet(map()) :: String.t()
  defp build_riot_snippet(data) do
    riot = Map.get(data, "riot", false)
    name = Map.get(data, "name", "Unknown")
    category = Map.get(data, "category", "unknown")
    trust_level = Map.get(data, "trust_level", "unknown")

    if riot do
      "✓ RIOT: #{name} (#{category}) | Trust: #{trust_level}"
    else
      "Not a known benign service"
    end
  end

  @spec assess_community_risk(boolean(), boolean(), String.t()) ::
          :low | :medium | :high | :critical
  defp assess_community_risk(noise, riot, classification) do
    cond do
      riot -> :low
      classification == "malicious" -> :critical
      classification == "benign" -> :low
      noise -> :medium
      true -> :low
    end
  end

  @spec assess_context_risk(String.t(), [String.t()], [String.t()]) ::
          :low | :medium | :high | :critical
  defp assess_context_risk(classification, tags, cve) do
    has_exploit_tags =
      Enum.any?(tags, fn tag ->
        String.contains?(String.downcase(tag), ["exploit", "attack", "malware", "botnet"])
      end)

    cond do
      classification == "malicious" and match?([_ | _], cve) -> :critical
      classification == "malicious" -> :high
      has_exploit_tags -> :high
      match?([_ | _], cve) -> :high
      length(tags) > 5 -> :medium
      classification == "unknown" -> :medium
      true -> :low
    end
  end

  @spec assess_quick_risk(boolean(), boolean()) :: :low | :medium | :high | :critical
  defp assess_quick_risk(noise, riot) do
    cond do
      riot -> :low
      noise -> :medium
      true -> :low
    end
  end

  @spec assess_tag_risk(String.t()) :: :low | :medium | :high | :critical
  defp assess_tag_risk(tag) do
    tag_lower = String.downcase(tag)

    cond do
      String.contains?(tag_lower, ["exploit", "attack", "malware"]) -> :critical
      String.contains?(tag_lower, ["botnet", "worm", "ransomware"]) -> :critical
      String.contains?(tag_lower, ["scanner", "bruteforce"]) -> :high
      String.contains?(tag_lower, ["crawler", "spider"]) -> :medium
      true -> :low
    end
  end

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec make_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp make_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec make_authenticated_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp make_authenticated_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {"key", state.api_key},
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 401}} ->
            {:error, :invalid_credentials}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :greynoise, [])
    |> Keyword.get(key)
  end

  @spec emit_telemetry({:ok, [Finding.t()]} | {:error, term()}, integer()) :: :ok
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
      Map.merge(metadata, %{provider: :greynoise, result: status})
    )

    :ok
  end
end

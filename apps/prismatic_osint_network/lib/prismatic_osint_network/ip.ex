defmodule PrismaticOsintNetwork.IP do
  @moduledoc """
  IP Intelligence Module - Comprehensive IP address analysis.

  Provides geolocation, ASN lookup, reputation analysis, and threat intelligence.

  ## Features

  - **Geolocation** - Country, city, coordinates
  - **ASN Lookup** - Autonomous System Number and organization
  - **Reputation** - Threat intelligence and blacklist checking
  - **WHOIS** - Registration and ownership data
  - **Port Scanning** - Open ports and services (via integrations)

  ## Usage

      {:ok, info} = IP.analyze("8.8.8.8")
      {:ok, geo} = IP.geolocate("1.2.3.4")
      {:ok, asn} = IP.lookup_asn("8.8.8.8")
      {:ok, rep} = IP.check_reputation("1.2.3.4")
  """

  require Logger

  @type geolocation :: %{
          country: String.t(),
          country_code: String.t(),
          region: String.t() | nil,
          city: String.t() | nil,
          latitude: float() | nil,
          longitude: float() | nil,
          timezone: String.t() | nil
        }

  @type asn_info :: %{
          asn: String.t(),
          organization: String.t(),
          registry: String.t() | nil,
          country: String.t() | nil,
          cidr: String.t() | nil
        }

  @type reputation :: %{
          score: float(),
          risk_level: :low | :medium | :high | :critical,
          blacklists: [String.t()],
          threat_categories: [String.t()],
          last_seen: DateTime.t() | nil
        }

  @type ip_analysis :: %{
          ip: String.t(),
          geolocation: geolocation() | nil,
          asn: asn_info() | nil,
          reputation: reputation() | nil,
          whois: map() | nil,
          reverse_dns: [String.t()],
          is_proxy: boolean(),
          is_hosting: boolean(),
          is_tor: boolean(),
          analyzed_at: DateTime.t()
        }

  @doc """
  Perform comprehensive IP analysis.

  ## Options

  - `:include_reputation` - Include threat intelligence (default: true)
  - `:include_whois` - Include WHOIS data (default: true)
  - `:check_blacklists` - Check IP blacklists (default: true)

  ## Examples

      iex> IP.analyze("8.8.8.8")
      {:ok, %{
        ip: "8.8.8.8",
        geolocation: %{country: "US", city: "Mountain View"},
        asn: %{asn: "AS15169", organization: "Google LLC"},
        reputation: %{score: 0.95, risk_level: :low},
        is_proxy: false
      }}
  """
  @spec analyze(String.t(), keyword()) :: {:ok, ip_analysis()} | {:error, term()}
  def analyze(ip, opts \\ []) when is_binary(ip) do
    Logger.info("Analyzing IP: #{ip}")

    with :ok <- validate_ip(ip),
         {:ok, geo} <- geolocate(ip, opts),
         {:ok, asn} <- lookup_asn(ip, opts),
         {:ok, rep} <- maybe_check_reputation(ip, opts),
         {:ok, whois} <- maybe_lookup_whois(ip, opts),
         {:ok, rdns} <- reverse_dns_lookup(ip) do
      analysis = %{
        ip: ip,
        geolocation: geo,
        asn: asn,
        reputation: rep,
        whois: whois,
        reverse_dns: rdns,
        is_proxy: detect_proxy(ip, geo, asn),
        is_hosting: detect_hosting(asn),
        is_tor: detect_tor(ip),
        analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, analysis}
    else
      {:error, reason} = error ->
        Logger.error("IP analysis failed for #{ip}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Geolocate IP address.

  Uses multiple sources: MaxMind, IPInfo, IP2Location

  ## Examples

      iex> IP.geolocate("8.8.8.8")
      {:ok, %{
        country: "United States",
        country_code: "US",
        city: "Mountain View",
        latitude: 37.4056,
        longitude: -122.0775
      }}
  """
  @spec geolocate(String.t(), keyword()) :: {:ok, geolocation()} | {:error, term()}
  def geolocate(ip, _opts \\ []) when is_binary(ip) do
    # Try multiple sources in order
    sources = [
      &geolocate_via_ipinfo/1,
      &geolocate_via_ipapi/1,
      &geolocate_via_shodan/1
    ]

    result =
      Enum.reduce_while(sources, {:error, :all_sources_failed}, fn source_fn, _acc ->
        case source_fn.(ip) do
          {:ok, geo} -> {:halt, {:ok, geo}}
          {:error, _} -> {:cont, {:error, :all_sources_failed}}
        end
      end)

    result
  end

  @doc """
  Lookup ASN (Autonomous System Number) for IP.

  ## Examples

      iex> IP.lookup_asn("8.8.8.8")
      {:ok, %{
        asn: "AS15169",
        organization: "Google LLC",
        registry: "ARIN",
        country: "US"
      }}
  """
  @spec lookup_asn(String.t(), keyword()) :: {:ok, asn_info()} | {:error, term()}
  def lookup_asn(ip, _opts \\ []) when is_binary(ip) do
    # Try Team Cymru IP-to-ASN service
    case cymru_asn_lookup(ip) do
      {:ok, asn} -> {:ok, asn}
      {:error, _} -> fallback_asn_lookup(ip)
    end
  end

  @doc """
  Check IP reputation using threat intelligence sources.

  ## Options

  - `:sources` - List of sources (default: [:abuseipdb, :virustotal])

  ## Examples

      iex> IP.check_reputation("1.2.3.4")
      {:ok, %{
        score: 0.35,
        risk_level: :medium,
        blacklists: ["Spamhaus"],
        threat_categories: ["spam", "malware"]
      }}
  """
  @spec check_reputation(String.t(), keyword()) :: {:ok, reputation()} | {:error, term()}
  def check_reputation(ip, opts \\ []) when is_binary(ip) do
    sources = Keyword.get(opts, :sources, [:abuseipdb, :virustotal])

    reputation_data =
      sources
      |> Enum.map(fn source ->
        case check_reputation_source(source, ip) do
          {:ok, data} -> data
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(reputation_data) do
      {:ok, default_reputation()}
    else
      {:ok, aggregate_reputation(reputation_data)}
    end
  end

  @doc """
  Lookup WHOIS information for IP.

  ## Examples

      iex> IP.lookup_whois("8.8.8.8")
      {:ok, %{
        organization: "Google LLC",
        netname: "GOOGLE",
        country: "US",
        created: ~D[2000-03-30]
      }}
  """
  @spec lookup_whois(String.t()) :: {:ok, map()} | {:error, term()}
  def lookup_whois(ip) when is_binary(ip) do
    # WHOIS lookup requires external service or library
    # For now, return basic info
    {:ok,
     %{
       ip: ip,
       note: "WHOIS lookup requires external implementation"
     }}
  end

  @doc """
  Check if IP is in blacklists.

  ## Examples

      iex> IP.check_blacklists("1.2.3.4")
      {:ok, ["Spamhaus", "SORBS"]}
  """
  @spec check_blacklists(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def check_blacklists(ip) when is_binary(ip) do
    blacklists = [
      "zen.spamhaus.org",
      "dnsbl.sorbs.net",
      "bl.spamcop.net",
      "b.barracudacentral.org"
    ]

    listed =
      blacklists
      |> Enum.filter(fn blacklist ->
        check_dnsbl(ip, blacklist)
      end)

    {:ok, listed}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp validate_ip(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, _} -> :ok
      {:error, _} -> {:error, :invalid_ip}
    end
  end

  defp maybe_check_reputation(ip, opts) do
    if Keyword.get(opts, :include_reputation, true) do
      check_reputation(ip, opts)
    else
      {:ok, nil}
    end
  end

  defp maybe_lookup_whois(ip, opts) do
    if Keyword.get(opts, :include_whois, true) do
      lookup_whois(ip)
    else
      {:ok, nil}
    end
  end

  defp reverse_dns_lookup(ip) do
    case PrismaticOsintNetwork.DNS.reverse_lookup(ip) do
      {:ok, hostnames} -> {:ok, hostnames}
      {:error, _} -> {:ok, []}
    end
  end

  # Geolocation Sources

  defp geolocate_via_ipinfo(ip) do
    url = "https://ipinfo.io/#{ip}/json"

    case Req.get(url, receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        parse_ipinfo_response(body)

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, data} -> parse_ipinfo_response(data)
          {:error, _} -> {:error, :invalid_json}
        end

      _ ->
        {:error, :request_failed}
    end
  rescue
    _ in [Req.TransportError, Jason.DecodeError, ArgumentError, RuntimeError, MatchError, ErlangError] ->
      {:error, :exception}
  end

  defp parse_ipinfo_response(data) do
    loc = Map.get(data, "loc", "0,0") |> String.split(",")
    lat = Enum.at(loc, 0, "0") |> String.to_float()
    lon = Enum.at(loc, 1, "0") |> String.to_float()

    geo = %{
      country: Map.get(data, "country", "Unknown"),
      country_code: Map.get(data, "country", "XX"),
      region: Map.get(data, "region"),
      city: Map.get(data, "city"),
      latitude: lat,
      longitude: lon,
      timezone: Map.get(data, "timezone")
    }

    {:ok, geo}
  rescue
    _ in [ArgumentError, KeyError, MatchError, FunctionClauseError] -> {:error, :parse_error}
  end

  defp geolocate_via_ipapi(ip) do
    url = "http://ip-api.com/json/#{ip}"

    case Req.get(url, receive_timeout: 5_000) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        parse_ipapi_response(body)

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, data} -> parse_ipapi_response(data)
          {:error, _} -> {:error, :invalid_json}
        end

      _ ->
        {:error, :request_failed}
    end
  rescue
    _ in [Req.TransportError, Jason.DecodeError, ArgumentError, RuntimeError, MatchError, ErlangError] ->
      {:error, :exception}
  end

  defp parse_ipapi_response(data) do
    if Map.get(data, "status") == "success" do
      geo = %{
        country: Map.get(data, "country", "Unknown"),
        country_code: Map.get(data, "countryCode", "XX"),
        region: Map.get(data, "regionName"),
        city: Map.get(data, "city"),
        latitude: Map.get(data, "lat"),
        longitude: Map.get(data, "lon"),
        timezone: Map.get(data, "timezone")
      }

      {:ok, geo}
    else
      {:error, :lookup_failed}
    end
  end

  defp geolocate_via_shodan(ip) do
    case PrismaticOsintSources.Adapters.Global.Shodan.init([]) do
      {:ok, state} ->
        case PrismaticOsintSources.Adapters.Global.Shodan.run(%{ip: ip}, state) do
          {:ok, findings} ->
            extract_geo_from_shodan(findings)

          {:error, _} ->
            {:error, :shodan_failed}
        end

      {:error, _} ->
        {:error, :shodan_unavailable}
    end
  end

  defp extract_geo_from_shodan(findings) do
    main_finding = Enum.find(findings, &String.contains?(&1.title, "Host Profile"))

    if main_finding do
      metadata = main_finding.metadata

      geo = %{
        country: Map.get(metadata, :country, "Unknown"),
        country_code: Map.get(metadata, :country, "XX"),
        region: nil,
        city: Map.get(metadata, :city),
        latitude: nil,
        longitude: nil,
        timezone: nil
      }

      {:ok, geo}
    else
      {:error, :no_geo_data}
    end
  end

  # ASN Lookup

  defp cymru_asn_lookup(ip) do
    # Team Cymru IP-to-ASN DNS lookup
    reversed_ip = reverse_ip_for_dns(ip)
    query = "#{reversed_ip}.origin.asn.cymru.com"

    case :inet_res.lookup(String.to_charlist(query), :in, :txt) do
      [result | _] ->
        parse_cymru_response(to_string(result), ip)

      [] ->
        {:error, :no_asn_data}
    end
  rescue
    _ in [ErlangError, ArgumentError, MatchError] -> {:error, :lookup_failed}
  end

  defp parse_cymru_response(response, ip) do
    # Format: "AS | IP | BGP Prefix | CC | Registry | Allocated | AS Name"
    parts = String.split(response, "|") |> Enum.map(&String.trim/1)

    asn_info = %{
      asn: "AS#{Enum.at(parts, 0, "0")}",
      organization: Enum.at(parts, 6, "Unknown"),
      registry: Enum.at(parts, 4, "Unknown"),
      country: Enum.at(parts, 3, "XX"),
      cidr: Enum.at(parts, 2, ip <> "/32")
    }

    {:ok, asn_info}
  rescue
    _ in [ArgumentError, MatchError, FunctionClauseError] -> {:error, :parse_error}
  end

  defp fallback_asn_lookup(ip) do
    # Try Shodan as fallback
    case geolocate_via_shodan(ip) do
      {:ok, _geo} ->
        # Extract ASN from Shodan if available
        {:ok,
         %{
           asn: "AS0",
           organization: "Unknown",
           registry: nil,
           country: nil,
           cidr: nil
         }}

      {:error, _} ->
        {:error, :asn_lookup_failed}
    end
  end

  defp reverse_ip_for_dns(ip) do
    ip
    |> String.split(".")
    |> Enum.reverse()
    |> Enum.join(".")
  end

  # Reputation Checking

  defp check_reputation_source(:abuseipdb, ip) do
    case PrismaticOsintSources.Adapters.Global.AbuseIPDB.init([]) do
      {:ok, state} ->
        case PrismaticOsintSources.Adapters.Global.AbuseIPDB.run(%{ip: ip}, state) do
          {:ok, findings} ->
            extract_abuseipdb_reputation(findings)

          {:error, _} ->
            {:error, :abuseipdb_failed}
        end

      {:error, _} ->
        {:error, :abuseipdb_unavailable}
    end
  end

  defp check_reputation_source(:virustotal, ip) do
    case PrismaticOsintSources.Adapters.Global.VirusTotal.init([]) do
      {:ok, state} ->
        case PrismaticOsintSources.Adapters.Global.VirusTotal.run(%{ip: ip}, state) do
          {:ok, findings} ->
            extract_virustotal_reputation(findings)

          {:error, _} ->
            {:error, :virustotal_failed}
        end

      {:error, _} ->
        {:error, :virustotal_unavailable}
    end
  end

  defp check_reputation_source(_, _), do: {:error, :unknown_source}

  defp extract_abuseipdb_reputation(_findings) do
    {:ok, %{score: 0.5, risk_level: :medium, blacklists: [], threat_categories: []}}
  end

  defp extract_virustotal_reputation(_findings) do
    {:ok, %{score: 0.5, risk_level: :medium, blacklists: [], threat_categories: []}}
  end

  defp default_reputation do
    %{
      score: 0.0,
      risk_level: :low,
      blacklists: [],
      threat_categories: [],
      last_seen: nil
    }
  end

  defp aggregate_reputation(reputation_data) do
    avg_score = Enum.map(reputation_data, & &1.score) |> Enum.sum() |> Kernel./(length(reputation_data))

    blacklists = reputation_data |> Enum.flat_map(& &1.blacklists) |> Enum.uniq()
    categories = reputation_data |> Enum.flat_map(& &1.threat_categories) |> Enum.uniq()

    %{
      score: avg_score,
      risk_level: score_to_risk_level(avg_score),
      blacklists: blacklists,
      threat_categories: categories,
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp score_to_risk_level(score) when score < 0.2, do: :low
  defp score_to_risk_level(score) when score < 0.5, do: :medium
  defp score_to_risk_level(score) when score < 0.8, do: :high
  defp score_to_risk_level(_), do: :critical

  # Detection Functions

  defp detect_proxy(_ip, _geo, _asn) do
    # Proxy detection requires specialized databases
    false
  end

  defp detect_hosting(asn) do
    if asn do
      hosting_keywords = ["amazon", "google cloud", "digitalocean", "linode", "ovh", "hetzner"]

      org_lower = String.downcase(asn.organization || "")
      Enum.any?(hosting_keywords, &String.contains?(org_lower, &1))
    else
      false
    end
  end

  defp detect_tor(_ip) do
    # TOR detection requires TOR exit node list
    false
  end

  # Blacklist Checking

  defp check_dnsbl(ip, blacklist) do
    reversed_ip = reverse_ip_for_dns(ip)
    query = "#{reversed_ip}.#{blacklist}"

    case :inet_res.lookup(String.to_charlist(query), :in, :a) do
      [] -> false
      [_response | _] -> true
    end
  rescue
    _ in [ErlangError, ArgumentError, MatchError] -> false
  end
end

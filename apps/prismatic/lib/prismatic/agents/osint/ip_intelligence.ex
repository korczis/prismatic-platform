defmodule Prismatic.Agents.Osint.IpIntelligence do
  @moduledoc """
  IP address intelligence OSINT agent.

  Gathers intelligence about IP addresses including:
  - Geolocation (country, city, coordinates)
  - Reverse DNS lookup
  - ASN and organization info
  - IP type detection (IPv4/IPv6, public/private)
  - Risk assessment

  ## Data Sources

  - ip-api.com (free tier, 45 req/min)
  - Local DNS resolution
  - Private IP range detection

  ## Examples

      {:ok, result} = IpIntelligence.execute("8.8.8.8", %{})
  """

  require Logger

  @ip_api_url "http://ip-api.com/json"
  @http_timeout 10_000

  @type ip :: String.t()
  @type params :: map()
  @type result :: {:ok, map()} | {:error, term()}

  # Private IP ranges (RFC 1918, RFC 4193, RFC 5737)
  @private_ranges [
    # 10.0.0.0/8
    {167_772_160, 184_549_375},
    # 172.16.0.0/12
    {2_886_729_728, 2_887_778_303},
    # 192.168.0.0/16
    {3_232_235_520, 3_232_301_055},
    # 127.0.0.0/8 (loopback)
    {2_130_706_432, 2_147_483_647},
    # 169.254.0.0/16 (link-local)
    {2_851_995_648, 2_852_061_183}
  ]

  @doc """
  Check if IP intelligence is configured.

  Uses free ip-api.com service, always available.
  """
  @spec configured?() :: boolean()
  def configured?, do: true

  @doc """
  Execute IP address intelligence gathering.

  ## Parameters

    - `ip` - IPv4 or IPv6 address
    - `params` - Additional parameters

  ## Returns

    - `{:ok, result}` - IP intelligence data
    - `{:error, reason}` - Error on failure
  """
  @spec execute(ip(), params()) :: result()
  def execute(ip, _params) when is_binary(ip) do
    Logger.info("Executing IP intelligence for: #{ip}")

    # Validate and classify IP
    case classify_ip(ip) do
      {:error, reason} ->
        return_invalid_ip(ip, reason)

      {:ok, %{type: :private} = classification} ->
        build_private_ip_response(ip, classification)

      {:ok, classification} ->
        # Public IP - fetch geolocation and additional data
        execute_public_ip_analysis(ip, classification)
    end
  rescue
    error ->
      Logger.error("IP intelligence failed: #{inspect(error)}")
      {:error, {:ip_intelligence_failed, error}}
  end

  def execute(_ip, _params) do
    {:error, :invalid_ip}
  end

  # Private functions

  @spec classify_ip(String.t()) :: {:ok, map()} | {:error, atom()}
  defp classify_ip(ip) do
    cond do
      valid_ipv4?(ip) ->
        type = if private_ipv4?(ip), do: :private, else: :public
        {:ok, %{version: :ipv4, type: type, normalized: ip}}

      valid_ipv6?(ip) ->
        # Simplified - treat all IPv6 as public for now
        type =
          if String.starts_with?(ip, "fe80:") or String.starts_with?(ip, "::1"),
            do: :private,
            else: :public

        {:ok, %{version: :ipv6, type: type, normalized: normalize_ipv6(ip)}}

      true ->
        {:error, :invalid_format}
    end
  end

  @spec valid_ipv4?(String.t()) :: boolean()
  defp valid_ipv4?(ip) do
    Regex.match?(~r/^(\d{1,3}\.){3}\d{1,3}$/, ip) and
      ip
      |> String.split(".")
      |> Enum.all?(fn octet ->
        case Integer.parse(octet) do
          {n, ""} -> n >= 0 and n <= 255
          _ -> false
        end
      end)
  end

  @spec valid_ipv6?(String.t()) :: boolean()
  defp valid_ipv6?(ip) do
    # Simplified IPv6 validation
    Regex.match?(~r/^([0-9a-fA-F]{0,4}:){2,7}[0-9a-fA-F]{0,4}$/, ip) or
      Regex.match?(~r/^::1$/, ip) or
      Regex.match?(~r/^::$/, ip)
  end

  @spec normalize_ipv6(String.t()) :: String.t()
  defp normalize_ipv6(ip), do: String.downcase(ip)

  @spec private_ipv4?(String.t()) :: boolean()
  defp private_ipv4?(ip) do
    ip_int = ip_to_integer(ip)

    Enum.any?(@private_ranges, fn {start, finish} ->
      ip_int >= start and ip_int <= finish
    end)
  end

  @spec ip_to_integer(String.t()) :: integer()
  defp ip_to_integer(ip) do
    [a, b, c, d] =
      ip
      |> String.split(".")
      |> Enum.map(&String.to_integer/1)

    a * 16_777_216 + b * 65_536 + c * 256 + d
  end

  @spec return_invalid_ip(String.t(), atom()) :: result()
  defp return_invalid_ip(ip, reason) do
    {:ok,
     %{
       agent_id: "ip_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.1,
       data: %{
         ip: ip,
         valid: false,
         error: "Invalid IP address: #{reason}"
       },
       source: "ip_intelligence",
       metadata: %{
         real_data: true,
         error: to_string(reason),
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec build_private_ip_response(String.t(), map()) :: result()
  defp build_private_ip_response(ip, classification) do
    {:ok,
     %{
       agent_id: "ip_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.9,
       data: %{
         ip: ip,
         valid: true,
         version: to_string(classification.version),
         type: "private",
         is_private: true,
         geolocation: nil,
         note: "Private IP address - no geolocation available",
         risk_assessment: %{
           level: "low",
           score: 0.1,
           factors: ["Private/internal network IP"]
         }
       },
       source: "ip_intelligence",
       metadata: %{
         real_data: true,
         ip_type: "private",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec execute_public_ip_analysis(String.t(), map()) :: result()
  defp execute_public_ip_analysis(ip, classification) do
    # Parallel execution of lookups
    tasks = [
      Task.async(fn -> {:geo, fetch_geolocation(ip)} end),
      Task.async(fn -> {:rdns, reverse_dns_lookup(ip)} end)
    ]

    results =
      Task.await_many(tasks, @http_timeout + 5_000)
      |> Map.new()

    geo_data = Map.get(results, :geo, %{})
    rdns = Map.get(results, :rdns)

    build_public_ip_response(ip, classification, geo_data, rdns)
  end

  @spec fetch_geolocation(String.t()) :: map()
  defp fetch_geolocation(ip) do
    url =
      "#{@ip_api_url}/#{ip}?fields=status,message,country,countryCode,region,regionName,city,zip,lat,lon,timezone,isp,org,as,asname,query"

    case http_get(url) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"status" => "success"} = data} ->
            %{
              country: Map.get(data, "country"),
              country_code: Map.get(data, "countryCode"),
              region: Map.get(data, "regionName"),
              city: Map.get(data, "city"),
              zip: Map.get(data, "zip"),
              latitude: Map.get(data, "lat"),
              longitude: Map.get(data, "lon"),
              timezone: Map.get(data, "timezone"),
              isp: Map.get(data, "isp"),
              org: Map.get(data, "org"),
              asn: Map.get(data, "as"),
              asn_name: Map.get(data, "asname")
            }

          {:ok, %{"status" => "fail", "message" => msg}} ->
            Logger.warning("IP geolocation failed: #{msg}")
            %{error: msg}

          _ ->
            %{}
        end

      {:error, reason} ->
        Logger.warning("IP geolocation request failed: #{inspect(reason)}")
        %{}
    end
  end

  @spec reverse_dns_lookup(String.t()) :: String.t() | nil
  defp reverse_dns_lookup(ip) do
    case parse_ip_tuple(ip) do
      {:ok, ip_tuple} ->
        case :inet.gethostbyaddr(ip_tuple) do
          {:ok, {:hostent, hostname, _, _, _, _}} ->
            to_string(hostname)

          _ ->
            nil
        end

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  @spec parse_ip_tuple(String.t()) :: {:ok, tuple()} | {:error, term()}
  defp parse_ip_tuple(ip) do
    case String.split(ip, ".") do
      [a, b, c, d] ->
        {:ok,
         {String.to_integer(a), String.to_integer(b), String.to_integer(c), String.to_integer(d)}}

      _ ->
        {:error, :invalid_format}
    end
  rescue
    _ -> {:error, :parse_error}
  end

  @spec build_public_ip_response(String.t(), map(), map(), String.t() | nil) :: result()
  defp build_public_ip_response(ip, classification, geo_data, rdns) do
    risk = assess_ip_risk(geo_data, rdns)
    confidence = calculate_confidence(geo_data)

    {:ok,
     %{
       agent_id: "ip_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: confidence,
       data: %{
         ip: ip,
         valid: true,
         version: to_string(classification.version),
         type: "public",
         is_private: false,
         reverse_dns: rdns,
         geolocation: %{
           country: Map.get(geo_data, :country),
           country_code: Map.get(geo_data, :country_code),
           region: Map.get(geo_data, :region),
           city: Map.get(geo_data, :city),
           postal_code: Map.get(geo_data, :zip),
           coordinates: %{
             latitude: Map.get(geo_data, :latitude),
             longitude: Map.get(geo_data, :longitude)
           },
           timezone: Map.get(geo_data, :timezone)
         },
         network: %{
           isp: Map.get(geo_data, :isp),
           organization: Map.get(geo_data, :org),
           asn: Map.get(geo_data, :asn),
           asn_name: Map.get(geo_data, :asn_name)
         },
         risk_assessment: risk
       },
       source: "ip_intelligence",
       metadata: %{
         real_data: true,
         geolocation_source: "ip-api.com",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec assess_ip_risk(map(), String.t() | nil) :: map()
  defp assess_ip_risk(geo_data, rdns) do
    risk_factors = []

    # No reverse DNS can be suspicious
    risk_factors =
      if is_nil(rdns),
        do: ["No reverse DNS record" | risk_factors],
        else: risk_factors

    # VPN/Proxy detection hints from org name
    org = Map.get(geo_data, :org, "") || ""
    org_lower = String.downcase(org)

    risk_factors =
      if String.contains?(org_lower, "vpn") or String.contains?(org_lower, "proxy") or
           String.contains?(org_lower, "hosting"),
         do: ["Potential VPN/Proxy/Hosting provider" | risk_factors],
         else: risk_factors

    # Unknown country
    risk_factors =
      if is_nil(Map.get(geo_data, :country)),
        do: ["Unknown geolocation" | risk_factors],
        else: risk_factors

    risk_factors_count = Enum.count(risk_factors)

    risk_level =
      cond do
        risk_factors_count >= 2 -> "medium"
        risk_factors_count == 1 -> "low"
        true -> "minimal"
      end

    risk_score =
      cond do
        risk_level == "medium" -> 0.5
        risk_level == "low" -> 0.25
        true -> 0.1
      end

    %{
      level: risk_level,
      score: risk_score,
      factors: risk_factors
    }
  end

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(geo_data) do
    scores = [
      if(Map.get(geo_data, :country), do: 0.3, else: 0),
      if(Map.get(geo_data, :city), do: 0.2, else: 0),
      if(Map.get(geo_data, :isp), do: 0.2, else: 0),
      if(Map.get(geo_data, :latitude), do: 0.2, else: 0),
      # Base score
      0.1
    ]

    Enum.sum(scores) |> Float.round(2)
  end

  @spec http_get(String.t()) :: {:ok, map()} | {:error, term()}
  defp http_get(url) do
    # Ensure inets is started
    :inets.start()
    :ssl.start()

    url_charlist = String.to_charlist(url)

    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticPlatform-OSINT/1.0"}
    ]

    http_options = [timeout: @http_timeout]

    case :httpc.request(:get, {url_charlist, headers}, http_options, []) do
      {:ok, {{_, status, _}, _resp_headers, body}} ->
        {:ok, %{status: status, body: to_string(body)}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error -> {:error, error}
  end
end

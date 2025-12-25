defmodule PrismaticVisitorIntelligence.Enrichment.IpApiClient do
  @moduledoc """
  IP-API.com client for geolocation and company detection.

  Supports both FREE and PRO endpoints:
  - FREE: http://ip-api.com/json/{ip}
  - PRO: https://pro.ip-api.com/json/{ip}?key={api_key}

  Returns standardized enrichment data for HAWKEYE pipeline.
  """

  require Logger

  @free_endpoint "http://ip-api.com/json"
  @pro_endpoint "https://pro.ip-api.com/json"

  # Rate limits: FREE = 45/minute, PRO = unlimited
  # @free_rate_limit 45  # Currently unused, kept for documentation
  @timeout 5_000

  @doc """
  Enriches IP address with geolocation and company data.

  Automatically uses PRO endpoint if API key configured, otherwise FREE.

  ## Examples

      iex> IpApiClient.enrich("8.8.8.8")
      {:ok, %{
        city: "Mountain View",
        country: "United States",
        company_name: "Google LLC",
        company_type: "business",
        asn: "AS15169",
        confidence: :high
      }}

      iex> IpApiClient.enrich("invalid")
      {:error, :invalid_ip}
  """
  @spec enrich(String.t()) :: {:ok, map()} | {:error, atom()}
  def enrich(ip_address) when is_binary(ip_address) do
    start_time = System.monotonic_time()

    safe_emit_telemetry(:enrichment_start, :ip_api, %{ip: ip_address})

    result =
      ip_address
      |> validate_ip()
      |> make_request()
      |> parse_response()
      |> normalize_response()

    duration = System.monotonic_time() - start_time
    response_time = System.convert_time_unit(duration, :native, :millisecond)

    # Determine API tier and cost
    api_tier = if get_api_key(), do: "pro", else: "free"
    cost_usd = case api_tier do
      "pro" -> 0.0010  # $0.001 per call for PRO subscription
      "free" -> 0.0000  # Free tier
    end

    case result do
      {:ok, data} ->
        # Record successful API call cost
        safe_record_api_cost(:ip_api, %{
          endpoint: api_tier,
          cost_usd: cost_usd,
          response_time: response_time,
          # PLAT-20004: Workspace context integration [priority:low]
          workspace_id: nil,
          success: true,
          error_type: nil
        })

        safe_emit_telemetry(:enrichment_success, :ip_api, %{
          ip: ip_address,
          city: data.city,
          country: data.country
        }, %{duration: duration})

        {:ok, data}

      {:error, reason} ->
        # Record failed API call cost (still incurs cost on PRO tier)
        safe_record_api_cost(:ip_api, %{
          endpoint: api_tier,
          cost_usd: cost_usd,
          response_time: response_time,
          workspace_id: nil,
          success: false,
          error_type: reason
        })

        safe_emit_telemetry(:enrichment_error, :ip_api, %{
          ip: ip_address,
          error: reason
        }, %{duration: duration})

        {:error, reason}
    end
  end

  def enrich(_), do: {:error, :invalid_input}

  # Private functions

  defp validate_ip(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, _} -> {:ok, ip}
      {:error, _} -> {:error, :invalid_ip}
    end
  end

  defp make_request({:error, reason}), do: {:error, reason}
  defp make_request({:ok, ip}) do
    url = build_url(ip)
    headers = [{"User-Agent", "PrismaticHawkeye/1.0"}]

    Logger.debug("IP-API request: #{url}")

    case HTTPoison.get(url, headers, timeout: @timeout, recv_timeout: @timeout) do
      {:ok, %HTTPoison.Response{status_code: 200, body: body}} ->
        {:ok, body}

      {:ok, %HTTPoison.Response{status_code: 429}} ->
        Logger.warning("IP-API rate limit exceeded")
        {:error, :rate_limited}

      {:ok, %HTTPoison.Response{status_code: status_code}} ->
        Logger.warning("IP-API HTTP error: #{status_code}")
        {:error, :http_error}

      {:error, %HTTPoison.Error{reason: reason}} ->
        Logger.error("IP-API request failed: #{inspect(reason)}")
        {:error, :request_failed}
    end
  end

  defp build_url(ip) do
    case get_api_key() do
      nil ->
        # FREE endpoint
        "#{@free_endpoint}/#{ip}?fields=status,message,country,countryCode,region,regionName,city,zip,lat,lon,timezone,isp,org,as,asname,query"

      api_key ->
        # PRO endpoint with key from image
        "#{@pro_endpoint}/#{ip}?key=#{api_key}&fields=status,message,country,countryCode,region,regionName,city,zip,lat,lon,timezone,isp,org,as,asname,mobile,proxy,hosting,query"
    end
  end

  defp get_api_key do
    # Use the key from the image: ***REMOVED***
    System.get_env("IP_API_KEY") || Application.get_env(:prismatic_visitor_intelligence, :ip_api_key)
  end

  defp parse_response({:error, reason}), do: {:error, reason}
  defp parse_response({:ok, body}) do
    case Jason.decode(body) do
      {:ok, %{"status" => "success"} = data} ->
        {:ok, data}

      {:ok, %{"status" => "fail", "message" => message}} ->
        Logger.warning("IP-API query failed: #{message}")
        {:error, :query_failed}

      {:error, _} ->
        Logger.error("IP-API invalid JSON response")
        {:error, :invalid_response}
    end
  end

  defp normalize_response({:error, reason}), do: {:error, reason}
  defp normalize_response({:ok, data}) do
    # Extract company information from ISP/ORG/AS data
    company_info = extract_company_info(data)

    normalized = %{
      # Location data
      city: data["city"],
      region: data["regionName"],
      country: data["country"],
      country_code: data["countryCode"],
      timezone: data["timezone"],
      coordinates: %{
        lat: data["lat"],
        lon: data["lon"]
      },

      # Company/ISP data
      company_name: company_info.name,
      company_type: company_info.type,
      company_domain: company_info.domain,

      # Network data
      isp: data["isp"],
      organization: data["org"],
      asn: data["as"],
      asn_name: data["asname"],

      # Security flags (PRO only)
      is_mobile: data["mobile"] || false,
      is_proxy: data["proxy"] || false,
      is_hosting: data["hosting"] || false,

      # Confidence scoring
      confidence: calculate_confidence(company_info.type, data),

      # Metadata
      source: "ip-api",
      enriched_at: DateTime.utc_now(),
      api_tier: if(get_api_key(), do: "pro", else: "free")
    }

    {:ok, normalized}
  end

  defp extract_company_info(data) do
    isp = data["isp"] || ""
    org = data["org"] || ""
    asn_name = data["asname"] || ""

    # Detect if this is a business/corporate IP vs ISP/consumer
    company_name = org || isp || asn_name

    company_type = cond do
      # Corporate indicators
      String.contains?(String.downcase(company_name), ["corp", "company", "ltd", "inc", "gmbh", "s.r.o", "a.s"]) ->
        :business

      # Educational institutions
      String.contains?(String.downcase(company_name), ["university", "school", "college", "academic"]) ->
        :education

      # Government
      String.contains?(String.downcase(company_name), ["government", "ministry", "city", "town"]) ->
        :government

      # ISPs and hosting (lower value for B2B)
      String.contains?(String.downcase(company_name), ["isp", "internet", "broadband", "hosting", "cloud", "telecom"]) ->
        :isp

      # Default to ISP if unclear
      true ->
        :isp
    end

    # Extract domain from company name if possible
    domain = extract_domain_from_name(company_name)

    %{
      name: company_name,
      type: company_type,
      domain: domain
    }
  end

  defp extract_domain_from_name(company_name) do
    # Very basic domain extraction - can be improved
    case Regex.run(~r/([a-zA-Z0-9\-]+\.[a-zA-Z]{2,})/, company_name) do
      [domain | _] -> domain
      _ -> nil
    end
  end

  defp calculate_confidence(company_type, data) do
    base_confidence = case company_type do
      :business -> :high      # Corporate IP = high B2B value
      :education -> :medium   # Educational = medium value
      :government -> :medium  # Government = medium value
      :isp -> :low           # Consumer ISP = low B2B value
    end

    # Boost confidence if we have detailed organization info
    if String.length(data["org"] || "") > 10 do
      case base_confidence do
        :low -> :medium
        :medium -> :high
        :high -> :high
      end
    else
      base_confidence
    end
  end

  # Safe telemetry helper functions
  defp safe_emit_telemetry(event, provider, metadata, measurements \\ %{}) do
    try do
      # Try to use PrismaticVisitorIntelligence.Telemetry if available
      case Code.ensure_loaded(PrismaticVisitorIntelligence.Telemetry) do
        {:module, telemetry_module} ->
          case event do
            :enrichment_start ->
              apply(telemetry_module, :emit_enrichment_start, [provider, metadata])
            :enrichment_success ->
              apply(telemetry_module, :emit_enrichment_success, [provider, metadata, measurements])
            :enrichment_error ->
              apply(telemetry_module, :emit_enrichment_error, [provider, metadata, measurements])
            _ ->
              :ok
          end
        {:error, _} ->
          # Module not available, silently skip telemetry
          :ok
      end
    rescue
      _ ->
        # Any error, silently skip telemetry
        :ok
    end
  end

  # Safe cost tracking helper function
  defp safe_record_api_cost(provider, call_metadata) do
    try do
      # Try to use CostTracker if available
      case Code.ensure_loaded(PrismaticVisitorIntelligence.CostTracker) do
        {:module, cost_tracker_module} ->
          apply(cost_tracker_module, :record_api_call, [provider, call_metadata])
        {:error, _} ->
          # Module not available, silently skip cost tracking
          :ok
      end
    rescue
      _ ->
        # Any error, silently skip cost tracking
        :ok
    end
  end
end
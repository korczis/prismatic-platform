defmodule PrismaticOsintSources.Adapters.Global.Pulsedive do
  @moduledoc """
  Pulsedive OSINT adapter for threat intelligence.

  Pulsedive is a free threat intelligence platform that provides
  community-driven threat data and indicator analysis.

  ## Features

  - **Indicator Analysis**: IP, domain, URL, hash analysis
  - **Threat Intelligence**: Links to known threats
  - **Risk Assessment**: Risk scores and categories
  - **Feed Integration**: Access to threat feeds

  ## API Documentation

  - https://pulsedive.com/api/
  - Rate Limits: 30 requests/minute for free tier

  ## Usage

      {:ok, state} = Pulsedive.init(api_key: "***REMOVED***")
      {:ok, findings} = Pulsedive.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://pulsedive.com/api"
  @default_timeout 30_000

  # Risk levels from Pulsedive
  @risk_levels %{
    "unknown" => :low,
    "none" => :low,
    "low" => :low,
    "medium" => :medium,
    "high" => :high,
    "critical" => :critical
  }

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :pulsedive

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("PULSEDIVE_API_KEY")

    {:ok,
     %{
       api_key: api_key,
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("pulsedive"),
           {:ok, indicator} <- extract_indicator(subject),
           {:ok, data} <- get_indicator_info(indicator, state) do
        findings = build_findings(indicator, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get indicator information by value.
  """
  @spec get_indicator(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets indicator given indicator and given state.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_indicator(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_indicator(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_indicator(arg_3, %{})
    {:ok, result}
  """
  def get_indicator(indicator, state) do
    get_indicator_info(indicator, state)
  end

  @doc """
  Get indicator information by ID.
  """
  @spec get_indicator_by_id(integer(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets indicator by id given indicator id and given state.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_indicator_by_id("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_indicator_by_id("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_indicator_by_id("id_3", %{})
    {:ok, result}
  """
  def get_indicator_by_id(indicator_id, state) do
    url = build_url(state, "/info.php", %{"iid" => indicator_id, "pretty" => 1})

    make_request(url, state)
  end

  @doc """
  Get threat information by ID.
  """
  @spec get_threat(integer(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets threat given threat id and given state.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_threat("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_threat("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_threat("id_3", %{})
    {:ok, result}
  """
  def get_threat(threat_id, state) do
    url = build_url(state, "/info.php", %{"tid" => threat_id, "pretty" => 1})

    make_request(url, state)
  end

  @doc """
  Search for indicators.
  """
  @spec search(String.t(), state(), keyword()) :: {:ok, list()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.search(arg_1, %{}, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.search(arg_2, %{}, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.search(arg_3, %{}, arg_3)
    result
  """
  def search(query, state, opts \\ []) do
    params = %{
      "q" => query,
      "limit" => Keyword.get(opts, :limit, 100),
      "pretty" => 1
    }

    url = build_url(state, "/search.php", params)

    case make_request(url, state) do
      {:ok, data} -> {:ok, Map.get(data, "results", [])}
      error -> error
    end
  end

  @doc """
  Get feed data.
  """
  @spec get_feed(String.t(), state()) :: {:ok, list()} | {:error, term()}
  @doc """
  Gets feed given feed id and given state.

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_feed("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_feed("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Pulsedive.get_feed("id_3", %{})
    {:ok, result}
  """
  def get_feed(feed_id, state) do
    url = build_url(state, "/info.php", %{"fid" => feed_id, "pretty" => 1})

    make_request(url, state)
  end

  # ============================================================================
  # Internal API Functions
  # ============================================================================

  @spec get_indicator_info(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_indicator_info(indicator, state) do
    params = %{
      "indicator" => indicator,
      "pretty" => 1
    }

    url = build_url(state, "/info.php", params)

    make_request(url, state)
  end

  @spec build_url(state(), String.t(), map()) :: String.t()
  defp build_url(state, path, params) do
    params_with_key =
      if state.api_key do
        Map.put(params, "key", state.api_key)
      else
        params
      end

    query = URI.encode_query(params_with_key)
    "#{state.base_url}#{path}?#{query}"
  end

  @spec make_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp make_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        if Map.get(data, "error") do
          {:error, Map.get(data, "error")}
        else
          {:ok, data}
        end

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Pulsedive API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Pulsedive HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_indicator(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_indicator(subject) when is_binary(subject), do: {:ok, subject}
  defp extract_indicator(%{ip: ip}), do: {:ok, ip}
  defp extract_indicator(%{domain: domain}), do: {:ok, domain}
  defp extract_indicator(%{url: url}), do: {:ok, url}
  defp extract_indicator(%{hash: hash}), do: {:ok, hash}
  defp extract_indicator(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(indicator, data) do
    findings = []

    findings = findings ++ build_main_finding(indicator, data)
    findings = findings ++ build_threat_findings(indicator, data)
    findings = findings ++ build_property_findings(indicator, data)
    findings = findings ++ build_link_findings(indicator, data)

    findings
  end

  @spec build_main_finding(String.t(), map()) :: [Finding.t()]
  defp build_main_finding(indicator, data) do
    risk = Map.get(data, "risk", "unknown")
    risk_level = Map.get(@risk_levels, risk, :low)
    indicator_type = Map.get(data, "type", "unknown")
    summary = Map.get(data, "summary", %{})

    [
      Finding.new(
        title: "Pulsedive: #{indicator} - Risk: #{String.upcase(risk)}",
        snippet: build_main_snippet(data, summary),
        category: :reputation,
        risk_level: risk_level,
        confidence: calculate_confidence(data),
        source_type: :tech_analysis,
        source_ref: "https://pulsedive.com/indicator/?ioc=#{URI.encode(indicator)}",
        metadata: %{
          provider: "pulsedive",
          indicator: indicator,
          indicator_id: Map.get(data, "iid"),
          indicator_type: indicator_type,
          risk: risk,
          risk_recommended: Map.get(data, "risk_recommended"),
          manualrisk: Map.get(data, "manualrisk", 0),
          retired: Map.get(data, "retired"),
          stamp_added: Map.get(data, "stamp_added"),
          stamp_updated: Map.get(data, "stamp_updated"),
          stamp_seen: Map.get(data, "stamp_seen"),
          summary: summary
        }
      )
    ]
  end

  @spec build_threat_findings(String.t(), map()) :: [Finding.t()]
  defp build_threat_findings(indicator, data) do
    threats = Map.get(data, "threats", [])

    case threats do
      [_ | _] ->
        Enum.take(threats, 5)
        |> Enum.map(fn threat ->
          threat_name = Map.get(threat, "name", "Unknown Threat")
          threat_risk = Map.get(threat, "risk", "unknown")
          threat_risk_level = Map.get(@risk_levels, threat_risk, :medium)

          Finding.new(
            title: "Pulsedive Threat: #{threat_name}",
            snippet: build_threat_snippet(threat),
            category: :technical,
            risk_level: threat_risk_level,
            confidence: 0.85,
            source_type: :tech_analysis,
            source_ref: "https://pulsedive.com/threat/?tid=#{Map.get(threat, "tid")}",
            metadata: %{
              provider: "pulsedive",
              indicator: indicator,
              threat_id: Map.get(threat, "tid"),
              threat_name: threat_name,
              threat_category: Map.get(threat, "category"),
              threat_risk: threat_risk,
              stamp_linked: Map.get(threat, "stamp_linked")
            }
          )
        end)

      [] ->
        []
    end
  end

  @spec build_property_findings(String.t(), map()) :: [Finding.t()]
  defp build_property_findings(indicator, data) do
    properties = Map.get(data, "properties", %{})

    if map_size(properties) > 0 do
      # Extract key properties for findings
      geo = Map.get(properties, "geo", %{})
      dns = Map.get(properties, "dns", %{})
      technology = Map.get(properties, "technology", [])
      protocols = Map.get(properties, "protocols", [])

      geo_finding =
        if map_size(geo) > 0 do
          [
            Finding.new(
              title: "Pulsedive: Geolocation Data",
              snippet: build_geo_snippet(geo),
              category: :technical,
              risk_level: :low,
              confidence: 0.90,
              source_type: :tech_analysis,
              source_ref: "https://pulsedive.com/indicator/?ioc=#{URI.encode(indicator)}",
              metadata: %{
                provider: "pulsedive",
                indicator: indicator,
                country: Map.get(geo, "country"),
                country_code: Map.get(geo, "countrycode"),
                city: Map.get(geo, "city"),
                region: Map.get(geo, "region"),
                org: Map.get(geo, "org"),
                isp: Map.get(geo, "isp"),
                asn: Map.get(geo, "asn"),
                latitude: Map.get(geo, "lat"),
                longitude: Map.get(geo, "lon")
              }
            )
          ]
        else
          []
        end

      tech_finding =
        case technology do
          [_ | _] ->
            [
              Finding.new(
                title: "Pulsedive: #{length(technology)} Technologies Detected",
                snippet: "Technologies: #{Enum.join(technology, ", ")}",
                category: :technical,
                risk_level: :low,
                confidence: 0.85,
                source_type: :tech_analysis,
                source_ref: "https://pulsedive.com/indicator/?ioc=#{URI.encode(indicator)}",
                metadata: %{
                  provider: "pulsedive",
                  indicator: indicator,
                  technologies: technology,
                  protocols: protocols,
                  dns: dns
                }
              )
            ]

          [] ->
            []
        end

      geo_finding ++ tech_finding
    else
      []
    end
  end

  @spec build_link_findings(String.t(), map()) :: [Finding.t()]
  defp build_link_findings(indicator, data) do
    linked = Map.get(data, "linked", [])

    case linked do
      [_ | _] = links ->
        link_count = length(links)
        sample_links = Enum.take(links, 5)

        [
          Finding.new(
            title: "Pulsedive: #{link_count} Linked Indicator(s)",
            snippet: build_links_snippet(sample_links),
            category: :relationships,
            risk_level: if(link_count > 10, do: :medium, else: :low),
            confidence: 0.80,
            source_type: :tech_analysis,
            source_ref: "https://pulsedive.com/indicator/?ioc=#{URI.encode(indicator)}",
            metadata: %{
              provider: "pulsedive",
              indicator: indicator,
              linked_count: link_count,
              linked_sample:
                Enum.map(sample_links, fn l ->
                  %{
                    indicator: Map.get(l, "indicator"),
                    type: Map.get(l, "type"),
                    risk: Map.get(l, "risk")
                  }
                end)
            }
          )
        ]

      [] ->
        []
    end
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_main_snippet(map(), map()) :: String.t()
  defp build_main_snippet(data, summary) do
    risk = Map.get(data, "risk", "unknown")
    indicator_type = Map.get(data, "type", "unknown")
    threat_count = length(Map.get(data, "threats", []))
    linked_count = length(Map.get(data, "linked", []))

    properties = Map.get(summary, "properties", %{})
    attributes = Map.get(properties, "attribute", [])

    attr_str =
      case attributes do
        [_ | _] -> Enum.take(attributes, 3) |> Enum.join(", ")
        [] -> "None"
      end

    """
    Type: #{indicator_type} | Risk: #{String.upcase(risk)}
    Threats: #{threat_count} | Linked Indicators: #{linked_count}
    Attributes: #{attr_str}
    """
    |> String.trim()
  end

  @spec build_threat_snippet(map()) :: String.t()
  defp build_threat_snippet(threat) do
    category = Map.get(threat, "category", "Unknown")
    risk = Map.get(threat, "risk", "unknown")
    linked = Map.get(threat, "stamp_linked", "Unknown")

    """
    Category: #{category} | Risk: #{String.upcase(risk)}
    Linked: #{linked}
    """
    |> String.trim()
  end

  @spec build_geo_snippet(map()) :: String.t()
  defp build_geo_snippet(geo) do
    country = Map.get(geo, "country", "Unknown")
    city = Map.get(geo, "city", "Unknown")
    org = Map.get(geo, "org", "Unknown")
    asn = Map.get(geo, "asn", "Unknown")

    "Location: #{city}, #{country} | Org: #{org} | ASN: #{asn}"
  end

  @spec build_links_snippet(list()) :: String.t()
  defp build_links_snippet(links) do
    links
    |> Enum.take(5)
    |> Enum.map(fn l ->
      indicator = Map.get(l, "indicator", "Unknown")
      type = Map.get(l, "type", "unknown")
      risk = Map.get(l, "risk", "unknown")
      "#{indicator} (#{type}, #{risk})"
    end)
    |> Enum.join(", ")
  end

  # ============================================================================
  # Confidence Calculation
  # ============================================================================

  @spec calculate_confidence(map()) :: float()
  defp calculate_confidence(data) do
    risk = Map.get(data, "risk", "unknown")
    threat_count = length(Map.get(data, "threats", []))
    manual_risk = Map.get(data, "manualrisk", 0)

    base =
      case risk do
        "critical" -> 0.95
        "high" -> 0.90
        "medium" -> 0.80
        "low" -> 0.70
        _ -> 0.60
      end

    threat_bonus = min(threat_count * 0.02, 0.05)
    manual_bonus = if manual_risk > 0, do: 0.05, else: 0.0

    min(base + threat_bonus + manual_bonus, 0.99)
  end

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
      %{provider: :pulsedive, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

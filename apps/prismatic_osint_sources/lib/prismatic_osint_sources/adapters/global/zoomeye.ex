defmodule PrismaticOsintSources.Adapters.Global.ZoomEye do
  @moduledoc """
  ZoomEye OSINT adapter for cyberspace search.

  ZoomEye is a Chinese cyberspace search engine that provides
  comprehensive host and web component discovery.

  ## Features

  - **Host Search**: Devices, open ports, services
  - **Web Search**: Web applications, components
  - **Component Detection**: Technology fingerprinting
  - **Banner Grabbing**: Service banners and versions
  - **Statistics**: Aggregate data insights

  ## API Documentation

  - https://www.zoomeye.org/doc
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = ZoomEye.init(api_key: "your-key")
      {:ok, findings} = ZoomEye.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.zoomeye.org"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :zoomeye

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ZOOMEYE_API_KEY")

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
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("zoomeye"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- lookup(query_type, query, state) do
        findings = build_findings(query_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search hosts (devices).
  """
  @spec host_search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes host search.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.host_search(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.host_search(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.host_search(arg_3, [], %{})
    result
  """
  def host_search(query, opts, state) do
    page = Keyword.get(opts, :page, 1)
    facets = Keyword.get(opts, :facets, "")

    params =
      URI.encode_query(%{
        "query" => query,
        "page" => page,
        "facets" => facets
      })

    get_request("host/search?#{params}", state)
  end

  @doc """
  Search web applications.
  """
  @spec web_search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes web search.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.web_search(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.web_search(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.web_search(arg_3, [], %{})
    result
  """
  def web_search(query, opts, state) do
    page = Keyword.get(opts, :page, 1)

    params = URI.encode_query(%{"query" => query, "page" => page})
    get_request("web/search?#{params}", state)
  end

  @doc """
  Get user resource info.
  """
  @spec resources_info(state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes resources info.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.resources_info(%{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.resources_info(%{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.resources_info(%{})
    result
  """
  def resources_info(state) do
    get_request("resources-info", state)
  end

  @doc """
  Get host details by IP.
  """
  @spec host_details(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes host details.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.host_details(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.host_details(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.host_details(arg_3, %{})
    result
  """
  def host_details(ip, state) do
    host_search("ip:#{ip}", [], state)
  end

  @doc """
  Search by domain.
  """
  @spec domain_search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes domain search.

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.domain_search(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.domain_search(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ZoomEye.domain_search(arg_3, %{})
    result
  """
  def domain_search(domain, state) do
    host_search("hostname:#{domain}", [], state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    host_details(ip, state)
  end

  defp lookup(:domain, domain, state) do
    domain_search(domain, state)
  end

  defp lookup(:query, query, state) do
    host_search(query, [], state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(endpoint, state) do
    url = "#{state.base_url}/#{endpoint}"

    headers = [
      {"Accept", "application/json"},
      {"API-KEY", state.api_key},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 402, _}, _, _}} ->
        {:error, :payment_required}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("ZoomEye API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("ZoomEye HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      String.contains?(subject, ":") -> {:ok, :query, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{query: query}), do: {:ok, :query, query}
  defp parse_subject(_), do: {:error, :invalid_subject}

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]+\.[a-zA-Z]{2,}$/)
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(_type, query, data) do
    matches = Map.get(data, "matches", [])
    total = Map.get(data, "total", length(matches))
    facets = Map.get(data, "facets", %{})

    # Extract unique data
    ports =
      matches
      |> Enum.flat_map(fn m ->
        portinfo = Map.get(m, "portinfo", %{})
        List.wrap(Map.get(portinfo, "port"))
      end)
      |> Enum.uniq()
      |> Enum.sort()

    countries =
      matches
      |> Enum.flat_map(fn m ->
        geoinfo = Map.get(m, "geoinfo", %{})
        List.wrap(Map.get(geoinfo, "country", %{}) |> Map.get("names", %{}) |> Map.get("en"))
      end)
      |> Enum.filter(& &1)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(5)

    services =
      matches
      |> Enum.flat_map(fn m ->
        portinfo = Map.get(m, "portinfo", %{})
        List.wrap(Map.get(portinfo, "service"))
      end)
      |> Enum.filter(& &1)
      |> Enum.uniq()

    [
      Finding.new(
        title: "ZoomEye: \"#{truncate(query, 30)}\" - #{total} result(s)",
        snippet: build_snippet(query, total, ports, services, countries),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://www.zoomeye.org/searchResult?q=#{URI.encode(query)}",
        metadata: %{
          provider: "zoomeye",
          query: query,
          total_results: total,
          match_count: length(matches),
          ports: ports,
          services: services,
          top_countries: countries |> Enum.into(%{}),
          facets: facets,
          sample_matches:
            matches
            |> Enum.take(10)
            |> Enum.map(fn m ->
              %{
                ip: Map.get(m, "ip"),
                port: get_in(m, ["portinfo", "port"]),
                service: get_in(m, ["portinfo", "service"]),
                banner: get_in(m, ["portinfo", "banner"]) |> truncate(200),
                country: get_in(m, ["geoinfo", "country", "names", "en"])
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), integer(), [integer()], [String.t()], [{String.t(), integer()}]) ::
          String.t()
  defp build_snippet(_query, total, ports, services, countries) do
    ports_str =
      if Enum.empty?(ports) do
        "None"
      else
        ports |> Enum.take(10) |> Enum.join(", ")
      end

    services_str =
      if Enum.empty?(services) do
        "None"
      else
        services |> Enum.take(5) |> Enum.join(", ")
      end

    countries_str =
      if Enum.empty?(countries) do
        ""
      else
        "\nTop Countries: " <>
          (countries |> Enum.map(fn {c, n} -> "#{c} (#{n})" end) |> Enum.join(", "))
      end

    """
    Results: #{total}
    Ports: #{ports_str}
    Services: #{services_str}#{countries_str}
    """
    |> String.trim()
  end

  @spec truncate(String.t() | nil, integer()) :: String.t()
  defp truncate(nil, _length), do: ""

  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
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
      %{provider: :zoomeye, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

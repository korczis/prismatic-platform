defmodule PrismaticOsintSources.Adapters.Global.RIPEStat do
  @moduledoc """
  RIPEStat OSINT adapter for network intelligence.

  RIPEStat provides comprehensive IP and ASN information including
  geolocation, routing, WHOIS, and abuse contacts.

  ## Features

  - **IP Geolocation**: Country and location data
  - **ASN Lookup**: Autonomous System information
  - **Prefix Information**: Network prefix data
  - **Abuse Contacts**: Get abuse contact information
  - **Routing History**: BGP routing information

  ## API Documentation

  - https://stat.ripe.net/docs/data_api
  - Rate Limits: Fair use (no auth required)

  ## Usage

      {:ok, state} = RIPEStat.init([])
      {:ok, findings} = RIPEStat.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://stat.ripe.net/data"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :ripestat

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("ripestat"),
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
  Get geolocation for an IP.
  """
  @spec geolocation(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes geolocation.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.geolocation(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.geolocation(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.geolocation(arg_3, %{})
    result
  """
  def geolocation(ip, state) do
    get_data("maxmind-geo-lite", %{resource: ip}, state)
  end

  @doc """
  Get prefix overview for an IP or prefix.
  """
  @spec prefix_overview(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes prefix overview.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.prefix_overview(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.prefix_overview(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.prefix_overview(arg_3, %{})
    result
  """
  def prefix_overview(resource, state) do
    get_data("prefix-overview", %{resource: resource}, state)
  end

  @doc """
  Get ASN neighbours.
  """
  @spec asn_neighbours(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes asn neighbours.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.asn_neighbours(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.asn_neighbours(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.asn_neighbours(arg_3, %{})
    result
  """
  def asn_neighbours(asn, state) do
    get_data("asn-neighbours", %{resource: asn}, state)
  end

  @doc """
  Get abuse contact information.
  """
  @spec abuse_contact(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes abuse contact.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.abuse_contact(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.abuse_contact(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.abuse_contact(arg_3, %{})
    result
  """
  def abuse_contact(resource, state) do
    get_data("abuse-contact-finder", %{resource: resource}, state)
  end

  @doc """
  Get network info for an IP.
  """
  @spec network_info(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes network info.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.network_info(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.network_info(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.network_info(arg_3, %{})
    result
  """
  def network_info(ip, state) do
    get_data("network-info", %{resource: ip}, state)
  end

  @doc """
  Get routing status for a prefix.
  """
  @spec routing_status(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes routing status.

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.routing_status(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.routing_status(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.RIPEStat.routing_status(arg_3, %{})
    result
  """
  def routing_status(resource, state) do
    get_data("routing-status", %{resource: resource}, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    # Get multiple data types for comprehensive view
    with {:ok, geo_data} <- geolocation(ip, state),
         {:ok, prefix_data} <- prefix_overview(ip, state),
         {:ok, network_data} <- network_info(ip, state) do
      {:ok,
       %{
         geolocation: geo_data,
         prefix: prefix_data,
         network: network_data
       }}
    end
  end

  defp lookup(:asn, asn, state) do
    with {:ok, prefix_data} <- prefix_overview(asn, state),
         {:ok, neighbours_data} <- asn_neighbours(asn, state) do
      {:ok,
       %{
         prefix: prefix_data,
         neighbours: neighbours_data
       }}
    end
  end

  defp lookup(:prefix, prefix, state) do
    with {:ok, overview_data} <- prefix_overview(prefix, state),
         {:ok, routing_data} <- routing_status(prefix, state) do
      {:ok,
       %{
         overview: overview_data,
         routing: routing_data
       }}
    end
  end

  @spec get_data(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp get_data(endpoint, params, state) do
    query = URI.encode_query(params)
    url = "#{state.base_url}/#{endpoint}/data.json?#{query}"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        case Map.get(data, "status") do
          "ok" -> {:ok, Map.get(data, "data", %{})}
          _ -> {:error, {:api_error, Map.get(data, "status")}}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("RIPEStat API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("RIPEStat HTTP error: #{inspect(reason)}")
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
      valid_asn?(subject) -> {:ok, :asn, normalize_asn(subject)}
      valid_prefix?(subject) -> {:ok, :prefix, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{asn: asn}), do: {:ok, :asn, normalize_asn(to_string(asn))}
  defp parse_subject(%{prefix: prefix}), do: {:ok, :prefix, prefix}
  defp parse_subject(_), do: {:error, :invalid_subject}

  @spec normalize_asn(String.t()) :: String.t()
  defp normalize_asn(asn) do
    asn_num = String.replace(asn, ~r/^AS/i, "")
    "AS#{asn_num}"
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:asn, asn, data) do
    build_asn_findings(asn, data)
  end

  defp build_findings(:prefix, prefix, data) do
    build_prefix_findings(prefix, data)
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    geo = Map.get(data, :geolocation, %{})
    prefix = Map.get(data, :prefix, %{})
    network = Map.get(data, :network, %{})

    # Extract location data
    located_resources = Map.get(geo, "located_resources", [])
    location = List.first(located_resources) || %{}
    locations = Map.get(location, "locations", [])
    primary_loc = List.first(locations) || %{}

    country = Map.get(primary_loc, "country")
    city = Map.get(primary_loc, "city")

    # Extract ASN data
    asns = Map.get(prefix, "asns", [])
    primary_asn = List.first(asns) || %{}
    asn_holder = Map.get(primary_asn, "holder", "Unknown")

    # Extract prefix data
    prefix_value = Map.get(network, "prefix")
    prefix_asns = Map.get(network, "asns", [])

    [
      Finding.new(
        title: "RIPEStat: #{ip} - #{city || "Unknown"}, #{country || "Unknown"}",
        snippet: build_ip_snippet(ip, data),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://stat.ripe.net/#{ip}",
        metadata: %{
          provider: "ripestat",
          ip: ip,
          country: country,
          city: city,
          prefix: prefix_value,
          asn: primary_asn && Map.get(primary_asn, "asn"),
          asn_holder: asn_holder,
          asns: asns,
          prefix_asns: prefix_asns
        }
      )
    ]
  end

  @spec build_asn_findings(String.t(), map()) :: [Finding.t()]
  defp build_asn_findings(asn, data) do
    prefix = Map.get(data, :prefix, %{})
    neighbours = Map.get(data, :neighbours, %{})

    # Extract ASN info
    asns = Map.get(prefix, "asns", [])
    primary_asn = List.first(asns) || %{}
    holder = Map.get(primary_asn, "holder", "Unknown")

    # Extract neighbour info
    neighbour_list = Map.get(neighbours, "neighbours", [])

    [
      Finding.new(
        title: "RIPEStat: #{asn} - #{holder}",
        snippet: build_asn_snippet(asn, data),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://stat.ripe.net/#{asn}",
        metadata: %{
          provider: "ripestat",
          asn: asn,
          holder: holder,
          neighbour_count: length(neighbour_list),
          neighbours:
            Enum.take(neighbour_list, 20)
            |> Enum.map(fn n ->
              %{
                asn: Map.get(n, "asn"),
                type: Map.get(n, "type"),
                power: Map.get(n, "power")
              }
            end)
        }
      )
    ]
  end

  @spec build_prefix_findings(String.t(), map()) :: [Finding.t()]
  defp build_prefix_findings(prefix, data) do
    overview = Map.get(data, :overview, %{})
    routing = Map.get(data, :routing, %{})

    asns = Map.get(overview, "asns", [])
    primary_asn = List.first(asns) || %{}
    holder = Map.get(primary_asn, "holder", "Unknown")

    visibility = Map.get(routing, "visibility", %{})

    [
      Finding.new(
        title: "RIPEStat: Prefix #{prefix}",
        snippet: build_prefix_snippet(prefix, data),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://stat.ripe.net/#{prefix}",
        metadata: %{
          provider: "ripestat",
          prefix: prefix,
          holder: holder,
          asns: asns,
          visibility: visibility,
          is_announced: Map.get(overview, "is_less_specific", false)
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_ip_snippet(String.t(), map()) :: String.t()
  defp build_ip_snippet(_ip, data) do
    geo = Map.get(data, :geolocation, %{})
    prefix = Map.get(data, :prefix, %{})
    network = Map.get(data, :network, %{})

    located_resources = Map.get(geo, "located_resources", [])
    location = List.first(located_resources) || %{}
    locations = Map.get(location, "locations", [])
    primary_loc = List.first(locations) || %{}

    country = Map.get(primary_loc, "country", "Unknown")
    city = Map.get(primary_loc, "city", "Unknown")

    asns = Map.get(prefix, "asns", [])
    primary_asn = List.first(asns) || %{}
    asn_holder = Map.get(primary_asn, "holder", "Unknown")
    prefix_value = Map.get(network, "prefix", "Unknown")

    """
    Location: #{city}, #{country}
    Prefix: #{prefix_value}
    ASN: #{asn_holder}
    """
    |> String.trim()
  end

  @spec build_asn_snippet(String.t(), map()) :: String.t()
  defp build_asn_snippet(asn, data) do
    prefix = Map.get(data, :prefix, %{})
    neighbours = Map.get(data, :neighbours, %{})

    asns = Map.get(prefix, "asns", [])
    primary_asn = List.first(asns) || %{}
    holder = Map.get(primary_asn, "holder", "Unknown")
    neighbour_count = length(Map.get(neighbours, "neighbours", []))

    """
    #{asn} - #{holder}
    Neighbours: #{neighbour_count}
    """
    |> String.trim()
  end

  @spec build_prefix_snippet(String.t(), map()) :: String.t()
  defp build_prefix_snippet(prefix, data) do
    overview = Map.get(data, :overview, %{})
    asns = Map.get(overview, "asns", [])
    primary_asn = List.first(asns) || %{}
    holder = Map.get(primary_asn, "holder", "Unknown")

    """
    Prefix: #{prefix}
    Holder: #{holder}
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_asn?(String.t()) :: boolean()
  defp valid_asn?(string) do
    String.match?(string, ~r/^(AS)?\d+$/i)
  end

  @spec valid_prefix?(String.t()) :: boolean()
  defp valid_prefix?(string) do
    String.match?(string, ~r/^[\d\.]+\/\d+$/) or String.match?(string, ~r/^[\da-fA-F:]+\/\d+$/)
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
      %{provider: :ripestat, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

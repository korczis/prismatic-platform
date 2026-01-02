defmodule PrismaticOsintSources.Adapters.Global.BGPView do
  @moduledoc """
  BGPView OSINT adapter for BGP/ASN intelligence.

  BGPView provides comprehensive information about ASNs, IP prefixes,
  and BGP routing data. Useful for network reconnaissance and
  understanding internet infrastructure.

  ## Features

  - **ASN Lookup**: Get ASN details, prefixes, peers, upstreams, downstreams
  - **IP Lookup**: Find which ASN owns an IP address
  - **Prefix Lookup**: Get prefix details and related information
  - **IX Lookup**: Internet Exchange information

  ## API Documentation

  - https://bgpview.docs.apiary.io/
  - Rate Limits: Fair use, no authentication required

  ## Usage

      {:ok, state} = BGPView.init([])
      {:ok, findings} = BGPView.run("AS15169", state)  # Google's ASN

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.bgpview.io"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :bgpview

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.BGPView.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("bgpview"),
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
  Look up ASN information.
  """
  @spec lookup_asn(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup asn.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_asn(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_asn(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_asn(arg_3, %{})
    result
  """
  def lookup_asn(asn, state) do
    asn_num = normalize_asn(asn)
    get_request("#{state.base_url}/asn/#{asn_num}", state)
  end

  @doc """
  Get prefixes announced by an ASN.
  """
  @spec get_asn_prefixes(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets asn prefixes given asn and given state.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_prefixes(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_prefixes(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_prefixes(arg_3, %{})
    {:ok, result}
  """
  def get_asn_prefixes(asn, state) do
    asn_num = normalize_asn(asn)
    get_request("#{state.base_url}/asn/#{asn_num}/prefixes", state)
  end

  @doc """
  Get peers of an ASN.
  """
  @spec get_asn_peers(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets asn peers given asn and given state.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_peers(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_peers(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_peers(arg_3, %{})
    {:ok, result}
  """
  def get_asn_peers(asn, state) do
    asn_num = normalize_asn(asn)
    get_request("#{state.base_url}/asn/#{asn_num}/peers", state)
  end

  @doc """
  Get upstreams of an ASN.
  """
  @spec get_asn_upstreams(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets asn upstreams given asn and given state.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_upstreams(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_upstreams(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_upstreams(arg_3, %{})
    {:ok, result}
  """
  def get_asn_upstreams(asn, state) do
    asn_num = normalize_asn(asn)
    get_request("#{state.base_url}/asn/#{asn_num}/upstreams", state)
  end

  @doc """
  Get downstreams of an ASN.
  """
  @spec get_asn_downstreams(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets asn downstreams given asn and given state.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_downstreams(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_downstreams(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_downstreams(arg_3, %{})
    {:ok, result}
  """
  def get_asn_downstreams(asn, state) do
    asn_num = normalize_asn(asn)
    get_request("#{state.base_url}/asn/#{asn_num}/downstreams", state)
  end

  @doc """
  Get IXs where ASN is present.
  """
  @spec get_asn_ixs(integer() | String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets asn ixs given asn and given state.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_ixs(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_ixs(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BGPView.get_asn_ixs(arg_3, %{})
    {:ok, result}
  """
  def get_asn_ixs(asn, state) do
    asn_num = normalize_asn(asn)
    get_request("#{state.base_url}/asn/#{asn_num}/ixs", state)
  end

  @doc """
  Look up IP information.
  """
  @spec lookup_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup ip.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_ip(arg_3, %{})
    result
  """
  def lookup_ip(ip, state) do
    get_request("#{state.base_url}/ip/#{ip}", state)
  end

  @doc """
  Look up prefix information.
  """
  @spec lookup_prefix(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup prefix.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_prefix(make_ref(), %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_prefix(make_ref(), %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.lookup_prefix(make_ref(), %{})
    result
  """
  def lookup_prefix(prefix, state) do
    # Encode the prefix properly (/ becomes %2F)
    encoded = URI.encode(prefix, &(&1 != ?/))
    get_request("#{state.base_url}/prefix/#{encoded}", state)
  end

  @doc """
  Search for ASNs by name/description.
  """
  @spec search_asn(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search asn.

    iex> PrismaticOsintSources.Adapters.Global.BGPView.search_asn(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.search_asn(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BGPView.search_asn(arg_3, %{})
    result
  """
  def search_asn(query, state) do
    get_request("#{state.base_url}/search?query_term=#{URI.encode(query)}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:asn, asn, state) do
    lookup_asn(asn, state)
  end

  defp lookup(:ip, ip, state) do
    lookup_ip(ip, state)
  end

  defp lookup(:prefix, prefix, state) do
    lookup_prefix(prefix, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        case Map.get(data, "status") do
          "ok" -> {:ok, Map.get(data, "data", %{})}
          "error" -> {:error, Map.get(data, "status_message", "Unknown error")}
          _ -> {:ok, data}
        end

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("BGPView API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("BGPView HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec normalize_asn(integer() | String.t()) :: integer()
  defp normalize_asn(asn) when is_integer(asn), do: asn

  defp normalize_asn(asn) when is_binary(asn) do
    asn
    |> String.upcase()
    |> String.replace(~r/^AS/, "")
    |> String.to_integer()
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_asn?(subject) -> {:ok, :asn, subject}
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_prefix?(subject) -> {:ok, :prefix, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{asn: asn}), do: {:ok, :asn, to_string(asn)}
  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{prefix: prefix}), do: {:ok, :prefix, prefix}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:asn, asn, data) do
    build_asn_findings(asn, data)
  end

  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:prefix, prefix, data) do
    build_prefix_findings(prefix, data)
  end

  @spec build_asn_findings(String.t(), map()) :: [Finding.t()]
  defp build_asn_findings(asn, data) do
    asn_num = Map.get(data, "asn", normalize_asn(asn))
    name = Map.get(data, "name", "Unknown")
    description = Map.get(data, "description_short", "")
    country = Map.get(data, "country_code", "Unknown")
    rir = Map.get(data, "rir_allocation", %{})
    date_allocated = Map.get(rir, "date_allocated")

    # Get prefix counts from nested data if available
    ipv4_count = Map.get(data, "ipv4_prefixes", []) |> length()
    ipv6_count = Map.get(data, "ipv6_prefixes", []) |> length()

    [
      Finding.new(
        title: "BGPView: AS#{asn_num} - #{name}",
        snippet: build_asn_snippet(data),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://bgpview.io/asn/#{asn_num}",
        metadata: %{
          provider: "bgpview",
          asn: asn_num,
          name: name,
          description_short: description,
          description_full: Map.get(data, "description_full"),
          country_code: country,
          website: Map.get(data, "website"),
          email_contacts: Map.get(data, "email_contacts", []),
          abuse_contacts: Map.get(data, "abuse_contacts", []),
          looking_glass: Map.get(data, "looking_glass"),
          traffic_estimation: Map.get(data, "traffic_estimation"),
          traffic_ratio: Map.get(data, "traffic_ratio"),
          rir_name: Map.get(rir, "rir_name"),
          date_allocated: date_allocated,
          ipv4_prefix_count: ipv4_count,
          ipv6_prefix_count: ipv6_count
        }
      )
    ]
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    rir = Map.get(data, "rir_allocation", %{})
    prefixes = Map.get(data, "prefixes", [])

    prefix_info =
      case prefixes do
        [first_prefix | _] ->
          %{
            prefix: Map.get(first_prefix, "prefix"),
            name: Map.get(first_prefix, "name"),
            asn: get_in(first_prefix, ["asn", "asn"]),
            asn_name: get_in(first_prefix, ["asn", "name"]),
            asn_description: get_in(first_prefix, ["asn", "description"]),
            country: get_in(first_prefix, ["asn", "country_code"])
          }

        [] ->
          %{}
      end

    [
      Finding.new(
        title: "BGPView: IP #{ip} - #{Map.get(prefix_info, :asn_name, "Unknown")}",
        snippet: build_ip_snippet(ip, data, prefix_info),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://bgpview.io/ip/#{ip}",
        metadata: %{
          provider: "bgpview",
          ip: ip,
          ptr_record: Map.get(data, "ptr_record"),
          rir_name: Map.get(rir, "rir_name"),
          allocation_date: Map.get(rir, "date_allocated"),
          prefix: Map.get(prefix_info, :prefix),
          prefix_name: Map.get(prefix_info, :name),
          asn: Map.get(prefix_info, :asn),
          asn_name: Map.get(prefix_info, :asn_name),
          asn_description: Map.get(prefix_info, :asn_description),
          country_code: Map.get(prefix_info, :country),
          all_prefixes: Enum.take(prefixes, 5)
        }
      )
    ]
  end

  @spec build_prefix_findings(String.t(), map()) :: [Finding.t()]
  defp build_prefix_findings(prefix, data) do
    name = Map.get(data, "name", "Unknown")
    description = Map.get(data, "description_short", "")
    country = Map.get(data, "country_code", "Unknown")
    asns = Map.get(data, "asns", [])

    primary_asn =
      case asns do
        [first | _] -> first
        [] -> %{}
      end

    [
      Finding.new(
        title: "BGPView: Prefix #{prefix} - #{name}",
        snippet: build_prefix_snippet(prefix, data, primary_asn),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://bgpview.io/prefix/#{URI.encode(prefix)}",
        metadata: %{
          provider: "bgpview",
          prefix: prefix,
          name: name,
          description_short: description,
          description_full: Map.get(data, "description_full"),
          country_code: country,
          parent_prefix: Map.get(data, "parent", %{}) |> Map.get("prefix"),
          rir_name: Map.get(data, "rir_allocation", %{}) |> Map.get("rir_name"),
          date_allocated: Map.get(data, "rir_allocation", %{}) |> Map.get("date_allocated"),
          asns: Enum.take(asns, 5),
          primary_asn: Map.get(primary_asn, "asn"),
          primary_asn_name: Map.get(primary_asn, "name")
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_asn_snippet(map()) :: String.t()
  defp build_asn_snippet(data) do
    asn = Map.get(data, "asn", "Unknown")
    name = Map.get(data, "name", "Unknown")
    country = Map.get(data, "country_code", "Unknown")
    description = Map.get(data, "description_short", "") |> String.slice(0, 100)

    """
    AS#{asn} - #{name} (#{country})
    #{description}
    """
    |> String.trim()
  end

  @spec build_ip_snippet(String.t(), map(), map()) :: String.t()
  defp build_ip_snippet(ip, data, prefix_info) do
    ptr = Map.get(data, "ptr_record", "None")
    prefix = Map.get(prefix_info, :prefix, "Unknown")
    asn = Map.get(prefix_info, :asn, "Unknown")
    asn_name = Map.get(prefix_info, :asn_name, "Unknown")
    country = Map.get(prefix_info, :country, "Unknown")

    """
    IP: #{ip} | PTR: #{ptr}
    Prefix: #{prefix} | AS#{asn} - #{asn_name}
    Country: #{country}
    """
    |> String.trim()
  end

  @spec build_prefix_snippet(String.t(), map(), map()) :: String.t()
  defp build_prefix_snippet(prefix, data, primary_asn) do
    name = Map.get(data, "name", "Unknown")
    country = Map.get(data, "country_code", "Unknown")
    asn = Map.get(primary_asn, "asn", "Unknown")
    asn_name = Map.get(primary_asn, "name", "Unknown")

    """
    Prefix: #{prefix} - #{name}
    AS#{asn} - #{asn_name} (#{country})
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_asn?(String.t()) :: boolean()
  defp valid_asn?(string) do
    String.match?(string, ~r/^(AS)?\d+$/i)
  end

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_prefix?(String.t()) :: boolean()
  defp valid_prefix?(string) do
    String.match?(string, ~r/^[\d.:]+\/\d+$/)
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
      %{provider: :bgpview, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

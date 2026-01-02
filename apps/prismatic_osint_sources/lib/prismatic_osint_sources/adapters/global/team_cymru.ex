defmodule PrismaticOsintSources.Adapters.Global.TeamCymru do
  @moduledoc """
  Team Cymru OSINT adapter for IP-to-ASN mapping.

  Team Cymru provides free IP-to-ASN lookup via DNS queries,
  along with prefix and country information.

  ## Features

  - **IP to ASN Mapping**: Get ASN for any IP
  - **Prefix Information**: Network prefix (CIDR)
  - **Country Code**: Origin country
  - **ASN Name**: Organization name
  - **No Auth Required**: Free DNS-based service

  ## Service Documentation

  - https://team-cymru.com/community-services/ip-asn-mapping/
  - Rate Limits: Fair use (DNS queries)

  ## Usage

      {:ok, state} = TeamCymru.init([])
      {:ok, findings} = TeamCymru.run("8.8.8.8", state)

  ## DNS Query Format

  For IPv4: Reversed octets + ".origin.asn.cymru.com"
  Example: 8.8.8.8 → 8.8.8.8.origin.asn.cymru.com

  Response: "15169 | 8.8.8.0/24 | US | arin | 2000-03-30"

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          timeout: non_neg_integer(),
          dns_servers: [tuple()]
        }

  @default_timeout 10_000
  # Google and Cloudflare DNS
  @default_dns_servers [{{8, 8, 8, 8}, 53}, {{1, 1, 1, 1}, 53}]

  @origin_suffix ".origin.asn.cymru.com"
  @asn_suffix ".asn.cymru.com"
  @peer_suffix ".peer.asn.cymru.com"

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :team_cymru

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       timeout: Keyword.get(opts, :timeout, @default_timeout),
       dns_servers: Keyword.get(opts, :dns_servers, @default_dns_servers)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("team_cymru"),
           {:ok, ip} <- extract_ip(subject),
           {:ok, origin_data} <- lookup_origin(ip, state),
           {:ok, asn_data} <- lookup_asn_name(origin_data.asn, state) do
        findings = build_findings(ip, origin_data, asn_data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Look up origin AS for an IP.
  """
  @spec origin_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes origin lookup.

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.origin_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.origin_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.origin_lookup(arg_3, %{})
    result
  """
  def origin_lookup(ip, state) do
    lookup_origin(ip, state)
  end

  @doc """
  Look up ASN details.
  """
  @spec asn_lookup(String.t() | integer(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes asn lookup.

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.asn_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.asn_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.asn_lookup(arg_3, %{})
    result
  """
  def asn_lookup(asn, state) do
    lookup_asn_name(asn, state)
  end

  @doc """
  Look up peer ASNs for an IP.
  """
  @spec peer_lookup(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes peer lookup.

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.peer_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.peer_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TeamCymru.peer_lookup(arg_3, %{})
    result
  """
  def peer_lookup(ip, state) do
    lookup_peers(ip, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup_origin(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_origin(ip, state) do
    query = build_origin_query(ip)

    case dns_txt_lookup(query, state) do
      {:ok, txt_records} ->
        case parse_origin_response(txt_records) do
          {:ok, data} -> {:ok, data}
          :error -> {:error, :parse_error}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec lookup_asn_name(String.t() | integer(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_asn_name(asn, state) do
    asn_num = normalize_asn(asn)
    query = "AS#{asn_num}#{@asn_suffix}"

    case dns_txt_lookup(query, state) do
      {:ok, txt_records} ->
        case parse_asn_response(txt_records) do
          {:ok, data} -> {:ok, data}
          :error -> {:error, :parse_error}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec lookup_peers(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  defp lookup_peers(ip, state) do
    query = build_peer_query(ip)

    case dns_txt_lookup(query, state) do
      {:ok, txt_records} ->
        peers =
          txt_records
          |> Enum.flat_map(&parse_peer_response/1)

        {:ok, peers}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec build_origin_query(String.t()) :: String.t()
  defp build_origin_query(ip) do
    reversed = reverse_ip(ip)
    "#{reversed}#{@origin_suffix}"
  end

  @spec build_peer_query(String.t()) :: String.t()
  defp build_peer_query(ip) do
    reversed = reverse_ip(ip)
    "#{reversed}#{@peer_suffix}"
  end

  @spec reverse_ip(String.t()) :: String.t()
  defp reverse_ip(ip) do
    ip
    |> String.split(".")
    |> Enum.reverse()
    |> Enum.join(".")
  end

  @spec dns_txt_lookup(String.t(), state()) :: {:ok, [String.t()]} | {:error, term()}
  defp dns_txt_lookup(query, state) do
    query_charlist = String.to_charlist(query)

    # Try each DNS server until one succeeds
    result =
      Enum.find_value(state.dns_servers, {:error, :no_dns_response}, fn {ip, port} ->
        dns_opts = [{:nameservers, [{ip, port}]}, {:timeout, state.timeout}]

        case :inet_res.lookup(query_charlist, :in, :txt, dns_opts) do
          [] ->
            nil

          records when is_list(records) ->
            # TXT records come as charlists
            txt_strings =
              records
              |> Enum.map(fn record ->
                record
                |> Enum.map(&List.to_string/1)
                |> Enum.join("")
              end)

            {:ok, txt_strings}
        end
      end)

    result
  end

  @spec parse_origin_response([String.t()]) :: {:ok, map()} | :error
  defp parse_origin_response([first_record | _]) do
    # Format: "15169 | 8.8.8.0/24 | US | arin | 2000-03-30"
    parts = String.split(first_record, " | ")

    if length(parts) >= 3 do
      [asn_str, prefix, country_code | rest] = parts
      registry = Enum.at(rest, 0)
      allocated = Enum.at(rest, 1)

      {:ok,
       %{
         asn: String.trim(asn_str),
         prefix: String.trim(prefix),
         country_code: String.trim(country_code),
         registry: registry && String.trim(registry),
         allocated: allocated && String.trim(allocated)
       }}
    else
      :error
    end
  end

  defp parse_origin_response(_), do: :error

  @spec parse_asn_response([String.t()]) :: {:ok, map()} | :error
  defp parse_asn_response([first_record | _]) do
    # Format: "15169 | US | arin | 2000-03-30 | GOOGLE, US"
    parts = String.split(first_record, " | ")

    if length(parts) >= 5 do
      [asn_str, country_code, registry, allocated, name] = Enum.take(parts, 5)

      {:ok,
       %{
         asn: String.trim(asn_str),
         country_code: String.trim(country_code),
         registry: String.trim(registry),
         allocated: String.trim(allocated),
         name: String.trim(name)
       }}
    else
      :error
    end
  end

  defp parse_asn_response(_), do: :error

  @spec parse_peer_response(String.t()) :: [map()]
  defp parse_peer_response(record) do
    # Peer records may have multiple ASNs
    parts = String.split(record, " | ")

    if length(parts) >= 3 do
      [asn_str, prefix, country_code | _rest] = parts

      # ASN field may contain multiple ASNs separated by spaces
      asns = String.split(String.trim(asn_str))

      Enum.map(asns, fn asn ->
        %{
          asn: asn,
          prefix: String.trim(prefix),
          country_code: String.trim(country_code)
        }
      end)
    else
      []
    end
  end

  @spec normalize_asn(String.t() | integer()) :: String.t()
  defp normalize_asn(asn) when is_integer(asn), do: Integer.to_string(asn)

  defp normalize_asn(asn) when is_binary(asn) do
    asn
    |> String.upcase()
    |> String.replace(~r/^AS/, "")
    |> String.trim()
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_ip(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_ip(subject) when is_binary(subject) do
    if valid_ipv4?(subject) do
      {:ok, subject}
    else
      {:error, :invalid_ip}
    end
  end

  defp extract_ip(%{ip: ip}), do: {:ok, ip}
  defp extract_ip(_), do: {:error, :invalid_subject}

  @spec valid_ipv4?(String.t()) :: boolean()
  defp valid_ipv4?(string) do
    case :inet.parse_ipv4_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map(), map()) :: [Finding.t()]
  defp build_findings(ip, origin_data, asn_data) do
    asn = Map.get(origin_data, :asn)
    prefix = Map.get(origin_data, :prefix)
    country = Map.get(origin_data, :country_code, "Unknown")
    registry = Map.get(origin_data, :registry)
    name = Map.get(asn_data, :name, "Unknown")

    [
      Finding.new(
        title: "Team Cymru: #{ip} - AS#{asn} (#{name})",
        snippet: build_snippet(ip, origin_data, asn_data),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://team-cymru.com/",
        metadata: %{
          provider: "team_cymru",
          ip: ip,
          asn: "AS#{asn}",
          asn_number: asn,
          asn_name: name,
          prefix: prefix,
          country_code: country,
          registry: registry,
          allocated: Map.get(origin_data, :allocated)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), map(), map()) :: String.t()
  defp build_snippet(_ip, origin_data, asn_data) do
    asn = Map.get(origin_data, :asn)
    prefix = Map.get(origin_data, :prefix)
    country = Map.get(origin_data, :country_code, "Unknown")
    registry = Map.get(origin_data, :registry, "Unknown")
    name = Map.get(asn_data, :name, "Unknown")
    allocated = Map.get(origin_data, :allocated)

    allocated_str = if allocated, do: "\nAllocated: #{allocated}", else: ""

    """
    ASN: AS#{asn} - #{name}
    Prefix: #{prefix}
    Country: #{country}
    Registry: #{registry}#{allocated_str}
    """
    |> String.trim()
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
      %{provider: :team_cymru, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end

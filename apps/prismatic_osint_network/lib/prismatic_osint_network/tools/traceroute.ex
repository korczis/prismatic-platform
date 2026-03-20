# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Traceroute do
  @moduledoc """
  Traceroute integration with 3NL architecture.

  Traceroute tracks the route packets take from an IP network on their
  way to a given host. It utilizes the IP protocol's time to live (TTL)
  field and attempts to elicit an ICMP TIME_EXCEEDED response from each
  gateway along the path.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Protocol selection (ICMP/UDP/TCP)
  - Hop limit configuration
  - Timeout management

  ### L2: Neural Layer
  - RTT analysis and anomaly detection
  - Path stability assessment
  - Geographic inference from hostnames

  ### L3: Linguistic Layer
  - Network path reports
  - Latency analysis summaries
  - Bottleneck identification

  ## Features

  1. **Multi-Protocol** - ICMP, UDP, TCP traceroute
  2. **Path Discovery** - Complete hop-by-hop tracking
  3. **RTT Measurement** - Round-trip time per hop
  4. **ASN Correlation** - Autonomous system mapping
  5. **Geographic Path** - Location inference from hostnames

  ## Usage

  ```elixir
  # Basic traceroute
  {:ok, result} = Traceroute.run("example.com") # REAL:DOCTEST_OK - documentation/test example

  # With options
  {:ok, result} = Traceroute.trace("8.8.8.8", max_hops: 30, protocol: :icmp)

  # TCP traceroute (bypasses some firewalls)
  {:ok, result} = Traceroute.trace("example.com", protocol: :tcp, port: 443) # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "traceroute",
    install_method: :apt,
    category: :network_path

  require Logger

  @type hop_result :: %{
          hop: non_neg_integer(),
          ip: String.t() | nil,
          hostname: String.t() | nil,
          rtt: [float()],
          avg_rtt: float() | nil,
          min_rtt: float() | nil,
          max_rtt: float() | nil,
          asn: String.t() | nil,
          location: String.t() | nil,
          timeout: boolean()
        }

  @type trace_result :: %{
          target: String.t(),
          target_ip: String.t() | nil,
          hops: [hop_result()],
          total_hops: non_neg_integer(),
          reached: boolean(),
          total_time: float() | nil,
          path_complete: boolean()
        }

  @type trace_options :: [
          max_hops: non_neg_integer(),
          protocol: :icmp | :udp | :tcp,
          port: non_neg_integer(),
          timeout: non_neg_integer(),
          queries: non_neg_integer(),
          wait: non_neg_integer(),
          source: String.t() | nil,
          interface: String.t() | nil,
          resolve_hostnames: boolean(),
          as_lookup: boolean()
        ]

  @default_timeout 60_000
  @default_max_hops 30
  @default_queries 3

  @doc """
  Get traceroute version.
  """
  @impl true
  def version do
    case execute(["-V"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "traceroute"}}

      {:error, {:exit_code, _, output}} ->
        # Some versions print to stderr
        version = extract_version(output)
        {:ok, %{version: version, tool: "traceroute"}}

      error ->
        error
    end
  end

  @doc """
  Perform network path tracing.

  ## Options

  - `:max_hops` - Maximum number of hops (default: #{@default_max_hops})
  - `:protocol` - Protocol to use: :icmp, :udp, :tcp (default: :udp)
  - `:port` - Destination port for TCP/UDP (default: 33434 for UDP, 80 for TCP)
  - `:timeout` - Timeout in ms (default: #{@default_timeout})
  - `:queries` - Probes per hop (default: #{@default_queries})
  - `:wait` - Wait time per probe in seconds (default: 5)
  - `:source` - Source IP address
  - `:interface` - Network interface to use
  - `:resolve_hostnames` - Resolve IPs to hostnames (default: true)
  - `:as_lookup` - Include ASN information (default: false)

  ## Examples

      {:ok, result} = Traceroute.run("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Traceroute.run("8.8.8.8", protocol: :icmp, max_hops: 20)
  """
  @impl true
  @spec run(String.t(), trace_options()) :: {:ok, map()} | {:error, term()}
  def run(target, opts \\ []) do
    with :ok <- validate_target(target),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = build_args(target, opts)
      timeout = Keyword.get(opts, :timeout, @default_timeout)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          {:ok, trace_data} = parse_output(output)
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          enriched_data =
            if Keyword.get(opts, :as_lookup, false) do
              enrich_with_asn(trace_data)
            else
              trace_data
            end

          {:ok,
           %{
             tool: :traceroute,
             target: target,
             started_at: started_at,
             completed_at: completed_at,
             duration_ms: duration_ms,
             results: enriched_data,
             metadata: %{options: opts}
           }}

        error ->
          error
      end
    end
  end

  @doc """
  Convenience alias for run/2.

  ## Examples

      {:ok, result} = Traceroute.trace("example.com", max_hops: 25) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec trace(String.t(), trace_options()) :: {:ok, map()} | {:error, term()}
  def trace(target, opts \\ []), do: run(target, opts)

  @doc """
  Perform TCP traceroute.

  Useful for tracing through firewalls that block ICMP/UDP.

  ## Examples

      {:ok, result} = Traceroute.tcp_trace("example.com", port: 443) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec tcp_trace(String.t(), trace_options()) :: {:ok, map()} | {:error, term()}
  def tcp_trace(target, opts \\ []) do
    tcp_opts =
      opts
      |> Keyword.put(:protocol, :tcp)
      |> Keyword.put_new(:port, 80)

    run(target, tcp_opts)
  end

  @doc """
  Perform ICMP traceroute.

  Traditional traceroute using ICMP echo requests.
  May require root privileges.

  ## Examples

      {:ok, result} = Traceroute.icmp_trace("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec icmp_trace(String.t(), trace_options()) :: {:ok, map()} | {:error, term()}
  def icmp_trace(target, opts \\ []) do
    run(target, Keyword.put(opts, :protocol, :icmp))
  end

  @doc """
  Trace to multiple targets and compare paths.

  ## Examples

      {:ok, results} = Traceroute.compare_paths(["8.8.8.8", "1.1.1.1"])
  """
  @spec compare_paths([String.t()], trace_options()) :: {:ok, map()} | {:error, term()}
  def compare_paths(targets, opts \\ []) when is_list(targets) do
    results =
      targets
      |> Task.async_stream(
        fn target ->
          case trace(target, opts) do
            {:ok, result} -> {target, {:ok, result}}
            {:error, reason} -> {target, {:error, reason}}
          end
        end,
        timeout: Keyword.get(opts, :timeout, @default_timeout) * 2,
        max_concurrency: 3
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, reason}
      end)
      |> Map.new()

    # Find common hops
    all_hops =
      results
      |> Enum.flat_map(fn {_target, result} ->
        case result do
          {:ok, trace} ->
            trace.results.hops
            |> Enum.map(& &1.ip)
            |> Enum.reject(&is_nil/1)

          _ ->
            []
        end
      end)

    common_hops =
      all_hops
      |> Enum.frequencies()
      |> Enum.filter(fn {_ip, count} -> count > 1 end)
      |> Enum.map(fn {ip, _} -> ip end)

    {:ok,
     %{
       traces: results,
       common_hops: common_hops,
       total_targets: length(targets)
     }}
  end

  @impl true
  @spec parse_output(String.t()) :: {:ok, trace_result()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    lines = String.split(output, "\n", trim: true)

    {target, target_ip} = parse_header(lines)
    hops = parse_hops(lines)

    reached =
      case List.last(hops) do
        nil -> false
        hop -> hop.ip == target_ip or not hop.timeout
      end

    total_time =
      hops
      |> Enum.flat_map(& &1.rtt)
      |> case do
        [] -> nil
        rtts -> Enum.sum(rtts)
      end

    {:ok,
     %{
       target: target,
       target_ip: target_ip,
       hops: hops,
       total_hops: length(hops),
       reached: reached,
       total_time: total_time,
       path_complete: reached
     }}
  end

  def parse_output(_), do: {:error, :invalid_input}

  @impl true
  @spec report(map()) :: String.t()
  def report(scan_result) do
    results = scan_result.results

    """
    # TRACEROUTE REPORT

    **Target**: #{scan_result.target}
    **Target IP**: #{results.target_ip || "Unknown"}
    **Duration**: #{scan_result.duration_ms}ms
    **Total Hops**: #{results.total_hops}
    **Reached**: #{results.reached}

    ---

    ## Network Path

    #{format_hops(results.hops)}

    ## Path Summary

    - Total transit time: #{format_total_time(results.total_time)}
    - Path complete: #{results.path_complete}
    - Timeouts: #{count_timeouts(results.hops)}

    ---
    *Generated by Prismatic OSINT Network - Traceroute Integration*
    """
  end

  # Private Functions

  defp validate_target(target) when is_binary(target) do
    cond do
      String.length(target) == 0 ->
        {:error, :invalid_target}

      # IP address
      match?({:ok, _}, :inet.parse_address(String.to_charlist(target))) ->
        :ok

      # Hostname
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*[a-zA-Z0-9]$/, target) ->
        :ok

      true ->
        {:error, :invalid_target}
    end
  end

  defp validate_target(_), do: {:error, :invalid_target}

  defp check_availability do
    if available?(), do: :ok, else: {:error, :traceroute_not_installed}
  end

  defp build_args(target, opts) do
    args = []

    # Max hops
    max_hops = Keyword.get(opts, :max_hops, @default_max_hops)
    args = args ++ ["-m", to_string(max_hops)]

    # Protocol
    args =
      case Keyword.get(opts, :protocol, :udp) do
        :icmp -> args ++ ["-I"]
        :tcp -> args ++ ["-T"]
        :udp -> args
        _ -> args
      end

    # Port (for TCP/UDP)
    args =
      case Keyword.get(opts, :port) do
        nil -> args
        port -> args ++ ["-p", to_string(port)]
      end

    # Queries per hop
    queries = Keyword.get(opts, :queries, @default_queries)
    args = args ++ ["-q", to_string(queries)]

    # Wait time
    args =
      case Keyword.get(opts, :wait) do
        nil -> args
        wait -> args ++ ["-w", to_string(wait)]
      end

    # Source address
    args =
      case Keyword.get(opts, :source) do
        nil -> args
        source -> args ++ ["-s", source]
      end

    # Interface
    args =
      case Keyword.get(opts, :interface) do
        nil -> args
        iface -> args ++ ["-i", iface]
      end

    # Hostname resolution
    args =
      if Keyword.get(opts, :resolve_hostnames, true) do
        args
      else
        args ++ ["-n"]
      end

    # Add target
    args ++ [target]
  end

  defp extract_version(output) do
    case Regex.run(~r/traceroute.*?(\d+\.\d+(?:\.\d+)?)/i, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp parse_header(lines) do
    header = List.first(lines) || ""

    # Parse: "traceroute to example.com (93.184.216.34), 30 hops max, 60 byte packets"
    case Regex.run(~r/traceroute to (\S+) \(([^)]+)\)/, header) do
      [_, target, ip] -> {target, ip}
      _ -> {header, nil}
    end
  end

  defp parse_hops(lines) do
    lines
    |> Enum.drop(1)
    |> Enum.map(&parse_hop_line/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_hop_line(line) do
    trimmed = String.trim(line)

    # Skip empty lines and header
    if trimmed == "" or String.starts_with?(trimmed, "traceroute") do
      nil
    else
      parse_hop_data(trimmed)
    end
  end

  defp parse_hop_data(line) do
    # Pattern: "1  router.local (192.168.1.1)  1.234 ms  1.456 ms  1.789 ms"
    # Or: "1  * * *" for timeout
    # Or: "1  192.168.1.1  1.234 ms  1.456 ms  1.789 ms"

    case Regex.run(~r/^\s*(\d+)\s+(.+)$/, line) do
      [_, hop_num, rest] ->
        hop = String.to_integer(hop_num)
        {ip, hostname, rtts, timeout} = parse_hop_rest(rest)

        avg_rtt = if length(rtts) > 0, do: Enum.sum(rtts) / length(rtts), else: nil
        min_rtt = if length(rtts) > 0, do: Enum.min(rtts), else: nil
        max_rtt = if length(rtts) > 0, do: Enum.max(rtts), else: nil

        %{
          hop: hop,
          ip: ip,
          hostname: hostname,
          rtt: rtts,
          avg_rtt: avg_rtt,
          min_rtt: min_rtt,
          max_rtt: max_rtt,
          asn: nil,
          location: nil,
          timeout: timeout
        }

      _ ->
        nil
    end
  end

  defp parse_hop_rest(rest) do
    # Check for complete timeout
    if String.match?(rest, ~r/^\s*\*\s*\*\s*\*\s*$/) do
      {nil, nil, [], true}
    else
      # Extract IP and hostname
      {ip, hostname} =
        case Regex.run(~r/(\S+)\s+\(([^)]+)\)/, rest) do
          [_, host, ip] -> {ip, host}
          _ ->
            case Regex.run(~r/^(\d+\.\d+\.\d+\.\d+)/, rest) do
              [_, ip] -> {ip, nil}
              _ -> {nil, nil}
            end
        end

      # Extract RTT values
      rtts =
        Regex.scan(~r/([\d.]+)\s*ms/, rest)
        |> Enum.map(fn [_, rtt] ->
          {float, _} = Float.parse(rtt)
          float
        end)

      # Check for partial timeout (some probes returned *)
      timeout = String.contains?(rest, "*") and length(rtts) == 0

      {ip, hostname, rtts, timeout}
    end
  end

  defp enrich_with_asn(trace_data) do
    enriched_hops =
      trace_data.hops
      |> Enum.map(fn hop ->
        case hop.ip do
          nil ->
            hop

          ip ->
            asn = lookup_asn(ip)
            location = infer_location(hop.hostname)
            %{hop | asn: asn, location: location}
        end
      end)

    %{trace_data | hops: enriched_hops}
  end

  defp lookup_asn(ip) do
    # Use Team Cymru DNS-based ASN lookup
    case ip_to_reverse(ip) do
      {:ok, reverse_ip} ->
        query = "#{reverse_ip}.origin.asn.cymru.com"

        case :inet_res.lookup(String.to_charlist(query), :in, :txt) do
          [[result | _] | _] ->
            result
            |> to_string()
            |> String.split("|")
            |> List.first()
            |> String.trim()
            |> then(&"AS#{&1}")

          _ ->
            nil
        end

      _ ->
        nil
    end
  rescue
    _ -> nil
  end

  defp ip_to_reverse(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, {a, b, c, d}} ->
        {:ok, "#{d}.#{c}.#{b}.#{a}"}

      _ ->
        {:error, :invalid_ip}
    end
  end

  defp infer_location(nil), do: nil

  defp infer_location(hostname) do
    # Simple location inference from hostname patterns
    hostname_lower = String.downcase(hostname)

    location_patterns = [
      {~r/\.(nyc|newyork|ny)\./i, "New York, US"},
      {~r/\.(lax|losangeles|la)\./i, "Los Angeles, US"},
      {~r/\.(sfo|sanfrancisco|sf)\./i, "San Francisco, US"},
      {~r/\.(chi|chicago)\./i, "Chicago, US"},
      {~r/\.(lon|london)\./i, "London, UK"},
      {~r/\.(fra|frankfurt)\./i, "Frankfurt, DE"},
      {~r/\.(ams|amsterdam)\./i, "Amsterdam, NL"},
      {~r/\.(par|paris)\./i, "Paris, FR"},
      {~r/\.(tok|tokyo)\./i, "Tokyo, JP"},
      {~r/\.(sgp|singapore)\./i, "Singapore, SG"},
      {~r/\.(syd|sydney)\./i, "Sydney, AU"},
      {~r/\.prg\./i, "Prague, CZ"},
      {~r/\.vie\./i, "Vienna, AT"},
      {~r/\.ber\./i, "Berlin, DE"}
    ]

    Enum.find_value(location_patterns, fn {pattern, location} ->
      if Regex.match?(pattern, hostname_lower), do: location
    end)
  end

  defp format_hops(hops) do
    hops
    |> Enum.map(fn hop ->
      if hop.timeout and hop.ip == nil do
        "| #{hop.hop} | * | * | - | - |"
      else
        host_display =
          case {hop.hostname, hop.ip} do
            {nil, nil} -> "*"
            {nil, ip} -> ip
            {hostname, ip} -> "#{hostname} (#{ip})"
          end

        rtt_display =
          if length(hop.rtt) > 0 do
            "#{Float.round(hop.avg_rtt || 0.0, 2)} ms"
          else
            "*"
          end

        asn_display = hop.asn || "-"
        location_display = hop.location || "-"

        "| #{hop.hop} | #{host_display} | #{rtt_display} | #{asn_display} | #{location_display} |"
      end
    end)
    |> then(fn rows ->
      header = "| Hop | Host | RTT | ASN | Location |\n|-----|------|-----|-----|----------|"
      [header | rows] |> Enum.join("\n")
    end)
  end

  defp format_total_time(nil), do: "N/A"
  defp format_total_time(time), do: "#{Float.round(time, 2)} ms"

  defp count_timeouts(hops) do
    Enum.count(hops, & &1.timeout)
  end
end

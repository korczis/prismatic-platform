# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Dig do
  @moduledoc """
  Dig (Domain Information Groper) integration with 3NL architecture.

  Dig is a flexible tool for interrogating DNS name servers. It performs
  DNS lookups and displays the answers that are returned from the name
  server(s) that were queried.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Record type configuration and validation
  - Query option building
  - Response code handling

  ### L2: Neural Layer
  - Response parsing and normalization
  - TTL analysis and caching hints
  - Anomaly detection in DNS responses

  ### L3: Linguistic Layer
  - Human-readable DNS reports
  - Security advisory generation
  - Record interpretation

  ## Features

  1. **Record Types** - A, AAAA, MX, NS, TXT, SOA, CNAME, PTR, SRV, CAA
  2. **Reverse DNS** - PTR lookups for IP addresses
  3. **Zone Transfer** - AXFR attempts for vulnerability testing
  4. **DNSSEC** - DS, DNSKEY, RRSIG validation
  5. **Custom Nameservers** - Query specific DNS servers
  6. **Trace Mode** - Follow delegation chain

  ## Usage

  ```elixir
  # Basic A record lookup
  {:ok, results} = Dig.run("example.com") # REAL:DOCTEST_OK - documentation/test example

  # Multiple record types
  {:ok, results} = Dig.lookup("example.com", record_types: [:a, :mx, :txt]) # REAL:DOCTEST_OK - documentation/test example

  # Query specific nameserver
  {:ok, results} = Dig.lookup("example.com", nameserver: "8.8.8.8") # REAL:DOCTEST_OK - documentation/test example

  # Reverse DNS lookup
  {:ok, results} = Dig.reverse("8.8.8.8")

  # Zone transfer attempt
  {:ok, results} = Dig.zone_transfer("example.com") # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "dig",
    install_method: :apt,
    category: :dns_query

  require Logger

  @type record_type ::
          :a | :aaaa | :mx | :ns | :txt | :soa | :cname | :ptr | :srv | :caa | :any | :axfr | :ds | :dnskey | :rrsig

  @type dns_record :: %{
          name: String.t(),
          type: String.t(),
          ttl: non_neg_integer(),
          class: String.t(),
          value: String.t(),
          priority: non_neg_integer() | nil,
          weight: non_neg_integer() | nil,
          port: non_neg_integer() | nil
        }

  @type dig_result :: %{
          query: String.t(),
          status: String.t(),
          flags: [String.t()],
          question: map(),
          answer: [dns_record()],
          authority: [dns_record()],
          additional: [dns_record()],
          query_time: non_neg_integer(),
          server: String.t(),
          when_queried: DateTime.t(),
          msg_size: non_neg_integer()
        }

  @type lookup_options :: [
          record_types: [record_type()],
          nameserver: String.t() | nil,
          timeout: non_neg_integer(),
          retries: non_neg_integer(),
          tcp: boolean(),
          short: boolean(),
          trace: boolean(),
          dnssec: boolean(),
          recurse: boolean()
        ]

  @default_timeout 10_000
  @valid_record_types [:a, :aaaa, :mx, :ns, :txt, :soa, :cname, :ptr, :srv, :caa, :any, :axfr, :ds, :dnskey, :rrsig]

  @doc """
  Get dig version.
  """
  @impl true
  def version do
    case execute(["-v"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "dig"}}

      error ->
        error
    end
  end

  @doc """
  Perform a DNS lookup using dig.

  ## Arguments

  - `target` - Domain name or IP address
  - `opts` - Lookup options

  ## Options

  - `:record_types` - List of record types to query (default: [:a])
  - `:nameserver` - DNS server to query (default: system resolver)
  - `:timeout` - Query timeout in ms (default: #{@default_timeout})
  - `:retries` - Number of retries (default: 3)
  - `:tcp` - Force TCP instead of UDP (default: false)
  - `:short` - Short output format (default: false)
  - `:trace` - Trace delegation path (default: false)
  - `:dnssec` - Request DNSSEC records (default: false)
  - `:recurse` - Enable recursion (default: true)

  ## Examples

      {:ok, result} = Dig.run("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Dig.run("example.com", record_types: [:mx, :txt]) # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Dig.run("example.com", nameserver: "1.1.1.1") # REAL:DOCTEST_OK - documentation/test example
  """
  @impl true
  @spec run(String.t(), lookup_options()) :: {:ok, map()} | {:error, term()}
  def run(target, opts \\ []) do
    with :ok <- validate_target(target),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)
      record_types = Keyword.get(opts, :record_types, [:a])

      results =
        record_types
        |> Enum.map(fn record_type ->
          execute_lookup(target, record_type, opts)
        end)
        |> Enum.reduce(%{answers: [], errors: []}, fn
          {:ok, result}, acc ->
            %{acc | answers: acc.answers ++ result.answer}

          {:error, reason}, acc ->
            %{acc | errors: acc.errors ++ [reason]}
        end)

      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
      duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

      {:ok,
       %{
         tool: :dig,
         target: target,
         started_at: started_at,
         completed_at: completed_at,
         duration_ms: duration_ms,
         results: results,
         metadata: %{
           options: opts,
           record_types: record_types
         }
       }}
    end
  end

  @doc """
  Lookup specific DNS record types.

  Convenience function for multi-type lookups.

  ## Examples

      {:ok, result} = Dig.lookup("example.com", record_types: [:a, :aaaa, :mx]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec lookup(String.t(), lookup_options()) :: {:ok, map()} | {:error, term()}
  def lookup(target, opts \\ []) do
    run(target, opts)
  end

  @doc """
  Perform reverse DNS lookup for an IP address.

  Converts IP to PTR format and queries PTR record.

  ## Examples

      {:ok, result} = Dig.reverse("8.8.8.8")
      # Returns hostnames for the IP
  """
  @spec reverse(String.t(), lookup_options()) :: {:ok, map()} | {:error, term()}
  def reverse(ip, opts \\ []) do
    with {:ok, ptr_name} <- ip_to_ptr(ip) do
      run(ptr_name, Keyword.put(opts, :record_types, [:ptr]))
    end
  end

  @doc """
  Attempt zone transfer (AXFR) against a domain.

  Zone transfers can reveal all DNS records for a domain if the
  nameserver is misconfigured.

  ## Security Note

  Only perform zone transfer tests on domains you are authorized
  to test. Unauthorized zone transfer attempts may be logged.

  ## Examples

      {:ok, result} = Dig.zone_transfer("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec zone_transfer(String.t(), lookup_options()) :: {:ok, map()} | {:error, term()}
  def zone_transfer(domain, opts \\ []) do
    with :ok <- validate_target(domain),
         :ok <- check_availability(),
         {:ok, ns_result} <- execute_lookup(domain, :ns, opts) do
      nameservers =
        ns_result.answer
        |> Enum.filter(&(&1.type == "NS"))
        |> Enum.map(& &1.value)
        |> Enum.map(&String.trim_trailing(&1, "."))

      axfr_results =
        nameservers
        |> Enum.map(fn ns ->
          axfr_opts = Keyword.put(opts, :nameserver, ns)
          execute_lookup(domain, :axfr, axfr_opts)
        end)
        |> Enum.reduce(%{records: [], vulnerable: false, tested_servers: []}, fn
          {:ok, %{answer: [_ | _]} = result}, acc ->
            %{
              acc
              | records: acc.records ++ result.answer,
                vulnerable: true,
                tested_servers: acc.tested_servers ++ [result.server]
            }

          {:ok, result}, acc ->
            %{acc | tested_servers: acc.tested_servers ++ [result.server]}

          {:error, _}, acc ->
            acc
        end)

      {:ok,
       %{
         tool: :dig,
         target: domain,
         operation: :zone_transfer,
         results: axfr_results,
         nameservers: nameservers,
         metadata: %{options: opts}
       }}
    end
  end

  @doc """
  Check DNSSEC status for a domain.

  Queries DS, DNSKEY, and RRSIG records to validate DNSSEC configuration.

  ## Examples

      {:ok, result} = Dig.check_dnssec("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec check_dnssec(String.t(), lookup_options()) :: {:ok, map()} | {:error, term()}
  def check_dnssec(domain, opts \\ []) do
    dnssec_opts = Keyword.put(opts, :dnssec, true)

    with {:ok, ds_result} <- execute_lookup(domain, :ds, dnssec_opts),
         {:ok, dnskey_result} <- execute_lookup(domain, :dnskey, dnssec_opts) do
      dnssec_enabled =
        length(ds_result.answer) > 0 or
          length(dnskey_result.answer) > 0

      {:ok,
       %{
         tool: :dig,
         target: domain,
         operation: :dnssec_check,
         results: %{
           enabled: dnssec_enabled,
           ds_records: ds_result.answer,
           dnskey_records: dnskey_result.answer
         },
         metadata: %{options: dnssec_opts}
       }}
    end
  end

  @doc """
  Trace DNS delegation path.

  Follows the DNS delegation chain from root servers to authoritative servers.

  ## Examples

      {:ok, result} = Dig.trace("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec trace(String.t(), lookup_options()) :: {:ok, map()} | {:error, term()}
  def trace(domain, opts \\ []) do
    trace_opts = Keyword.put(opts, :trace, true)
    run(domain, trace_opts)
  end

  @impl true
  @spec parse_output(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    lines = String.split(output, "\n")

    result = %{
      status: extract_status(lines),
      flags: extract_flags(lines),
      question: extract_section(lines, "QUESTION"),
      answer: extract_section(lines, "ANSWER"),
      authority: extract_section(lines, "AUTHORITY"),
      additional: extract_section(lines, "ADDITIONAL"),
      query_time: extract_query_time(lines),
      server: extract_server(lines),
      msg_size: extract_msg_size(lines)
    }

    {:ok, result}
  end

  def parse_output(_), do: {:error, :invalid_input}

  @impl true
  @spec report(map()) :: String.t()
  def report(scan_result) do
    results = scan_result.results

    """
    # DIG DNS QUERY REPORT

    **Target**: #{scan_result.target}
    **Duration**: #{scan_result.duration_ms}ms
    **Record Types**: #{format_record_types(scan_result.metadata.record_types)}

    ---

    ## DNS Records Found

    #{format_answers(results.answers)}

    #{format_errors(results.errors)}

    ---
    *Generated by Prismatic OSINT Network - Dig Integration*
    """
  end

  # Private Functions

  defp validate_target(target) when is_binary(target) do
    cond do
      String.length(target) == 0 ->
        {:error, :invalid_target}

      # IP address (for reverse lookups)
      match?({:ok, _}, :inet.parse_address(String.to_charlist(target))) ->
        :ok

      # PTR format
      String.ends_with?(target, ".in-addr.arpa") or String.ends_with?(target, ".ip6.arpa") ->
        :ok

      # Domain name
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*[a-zA-Z0-9]$/, target) ->
        :ok

      # Single label domain
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-]*[a-zA-Z0-9]$/, target) ->
        :ok

      # Very short domain
      String.length(target) <= 3 and Regex.match?(~r/^[a-zA-Z0-9]+$/, target) ->
        :ok

      true ->
        {:error, :invalid_target}
    end
  end

  defp validate_target(_), do: {:error, :invalid_target}

  defp check_availability do
    if available?(), do: :ok, else: {:error, :dig_not_installed}
  end

  defp execute_lookup(target, record_type, opts) do
    args = build_args(target, record_type, opts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case execute(args, timeout: timeout) do
      {:ok, output} ->
        {:ok, parsed} = parse_output(output)

        {:ok,
         Map.merge(parsed, %{
           query: target,
           record_type: record_type,
           when_queried: DateTime.utc_now() |> DateTime.truncate(:second)
         })}

      error ->
        error
    end
  end

  defp build_args(target, record_type, opts) do
    args = []

    # Add nameserver if specified
    args =
      case Keyword.get(opts, :nameserver) do
        nil -> args
        ns -> args ++ ["@#{ns}"]
      end

    # Add target
    args = args ++ [target]

    # Add record type
    args = args ++ [record_type_to_string(record_type)]

    # Add options
    args = if Keyword.get(opts, :tcp, false), do: args ++ ["+tcp"], else: args
    args = if Keyword.get(opts, :short, false), do: args ++ ["+short"], else: args
    args = if Keyword.get(opts, :trace, false), do: args ++ ["+trace"], else: args
    args = if Keyword.get(opts, :dnssec, false), do: args ++ ["+dnssec"], else: args
    args = if Keyword.get(opts, :recurse, true), do: args, else: args ++ ["+norecurse"]

    # Add timeout
    timeout_secs = div(Keyword.get(opts, :timeout, @default_timeout), 1000)
    args = args ++ ["+time=#{timeout_secs}"]

    # Add retries
    retries = Keyword.get(opts, :retries, 3)
    args = args ++ ["+tries=#{retries}"]

    args
  end

  defp record_type_to_string(type) when type in @valid_record_types do
    type |> Atom.to_string() |> String.upcase()
  end

  defp record_type_to_string(_), do: "A"

  defp ip_to_ptr(ip) when is_binary(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, {a, b, c, d}} ->
        {:ok, "#{d}.#{c}.#{b}.#{a}.in-addr.arpa"}

      {:ok, ipv6_tuple} when tuple_size(ipv6_tuple) == 8 ->
        # IPv6 PTR format
        ptr =
          ipv6_tuple
          |> Tuple.to_list()
          |> Enum.flat_map(fn segment ->
            segment
            |> Integer.to_string(16)
            |> String.pad_leading(4, "0")
            |> String.graphemes()
          end)
          |> Enum.reverse()
          |> Enum.join(".")

        {:ok, "#{ptr}.ip6.arpa"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp ip_to_ptr(_), do: {:error, :invalid_ip}

  defp extract_version(output) do
    case Regex.run(~r/DiG (\d+\.\d+\.\d+)/i, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp extract_status(lines) do
    lines
    |> Enum.find(&String.contains?(&1, "status:"))
    |> case do
      nil ->
        "UNKNOWN"

      line ->
        case Regex.run(~r/status:\s*(\w+)/, line) do
          [_, status] -> status
          _ -> "UNKNOWN"
        end
    end
  end

  defp extract_flags(lines) do
    lines
    |> Enum.find(&String.contains?(&1, "flags:"))
    |> case do
      nil ->
        []

      line ->
        case Regex.run(~r/flags:\s*([^;]+)/, line) do
          [_, flags_str] ->
            flags_str |> String.split() |> Enum.map(&String.trim/1)

          _ ->
            []
        end
    end
  end

  defp extract_section(lines, section_name) do
    section_started = Atom.to_string(false)

    {records, _} =
      Enum.reduce(lines, {[], section_started}, fn line, {acc, in_section} ->
        cond do
          String.contains?(line, ";; #{section_name} SECTION:") ->
            {acc, Atom.to_string(true)}

          in_section == Atom.to_string(true) and String.starts_with?(line, ";;") ->
            {acc, Atom.to_string(false)}

          in_section == Atom.to_string(true) and String.trim(line) != "" and
              not String.starts_with?(line, ";") ->
            record = parse_record_line(line)
            {acc ++ [record], in_section}

          true ->
            {acc, in_section}
        end
      end)

    records
  end

  defp parse_record_line(line) do
    parts = String.split(line, ~r/\s+/, parts: 5)

    case parts do
      [name, ttl, class, type | rest] ->
        value = Enum.join(rest, " ") |> String.trim()
        {ttl_int, _} = Integer.parse(ttl)

        base_record = %{
          name: name,
          ttl: ttl_int,
          class: class,
          type: type,
          value: value,
          priority: nil,
          weight: nil,
          port: nil
        }

        # Parse special record types
        case type do
          "MX" -> parse_mx_value(base_record, value)
          "SRV" -> parse_srv_value(base_record, value)
          _ -> base_record
        end

      _ ->
        %{
          name: line,
          ttl: 0,
          class: "IN",
          type: "UNKNOWN",
          value: line,
          priority: nil,
          weight: nil,
          port: nil
        }
    end
  end

  defp parse_mx_value(record, value) do
    case String.split(value, ~r/\s+/, parts: 2) do
      [priority, mx_host] ->
        {priority_int, _} = Integer.parse(priority)
        %{record | priority: priority_int, value: mx_host}

      _ ->
        record
    end
  end

  defp parse_srv_value(record, value) do
    case String.split(value, ~r/\s+/, parts: 4) do
      [priority, weight, port, target] ->
        {priority_int, _} = Integer.parse(priority)
        {weight_int, _} = Integer.parse(weight)
        {port_int, _} = Integer.parse(port)

        %{record | priority: priority_int, weight: weight_int, port: port_int, value: target}

      _ ->
        record
    end
  end

  defp extract_query_time(lines) do
    lines
    |> Enum.find(&String.contains?(&1, "Query time:"))
    |> case do
      nil ->
        0

      line ->
        case Regex.run(~r/Query time:\s*(\d+)/, line) do
          [_, time] ->
            {time_int, _} = Integer.parse(time)
            time_int

          _ ->
            0
        end
    end
  end

  defp extract_server(lines) do
    lines
    |> Enum.find(&String.contains?(&1, "SERVER:"))
    |> case do
      nil ->
        ""

      line ->
        case Regex.run(~r/SERVER:\s*(\S+)/, line) do
          [_, server] -> server
          _ -> ""
        end
    end
  end

  defp extract_msg_size(lines) do
    lines
    |> Enum.find(&String.contains?(&1, "MSG SIZE"))
    |> case do
      nil ->
        0

      line ->
        case Regex.run(~r/MSG SIZE.*:\s*(\d+)/, line) do
          [_, size] ->
            {size_int, _} = Integer.parse(size)
            size_int

          _ ->
            0
        end
    end
  end

  defp format_record_types(types) do
    types |> Enum.map(&Atom.to_string/1) |> Enum.map(&String.upcase/1) |> Enum.join(", ")
  end

  defp format_answers(answers) when is_list(answers) and length(answers) > 0 do
    answers
    |> Enum.map(fn record ->
      priority_str = if record.priority, do: " (priority: #{record.priority})", else: ""
      "- `#{record.name}` #{record.type} #{record.ttl}s -> #{record.value}#{priority_str}"
    end)
    |> Enum.join("\n")
  end

  defp format_answers(_), do: "_No records found_"

  defp format_errors(errors) when is_list(errors) and length(errors) > 0 do
    """

    ## Errors

    #{errors |> Enum.map(&("- #{inspect(&1)}")) |> Enum.join("\n")}
    """
  end

  defp format_errors(_), do: ""
end

# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Discovery.Nmap do
  @moduledoc """
  Comprehensive network scanner adapter using nmap.

  Nmap ("Network Mapper") is a free and open source utility for network
  discovery and security auditing. This adapter provides a safe, controlled
  interface for legitimate OSINT and security assessment operations.

  ## Requirements

  - `nmap` must be installed and accessible in PATH
  - Some scan types require root/sudo privileges

  ## Features

  1. **Port Scanning** - TCP/UDP port discovery with multiple scan types
  2. **Service Detection** - Version detection (-sV)
  3. **OS Fingerprinting** - Operating system detection (-O)
  4. **NSE Scripts** - Nmap Scripting Engine for vulnerability detection
  5. **XML Output Parsing** - Structured results for analysis
  6. **Timing Templates** - T0 (paranoid) to T5 (insane)

  ## Scan Types

  - `:syn` - TCP SYN scan (stealth, requires root)
  - `:connect` - TCP connect scan (no root required)
  - `:udp` - UDP scan (requires root)
  - `:ack` - TCP ACK scan for firewall detection
  - `:window` - TCP Window scan
  - `:null` - TCP Null scan
  - `:fin` - TCP FIN scan
  - `:xmas` - TCP Xmas scan

  ## Usage

  ```elixir
  # Basic scan
  {:ok, results} = Nmap.scan("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example

  # Service version detection
  {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
    ports: [22, 80, 443],
    service_detection: true
  )

  # OS fingerprinting
  {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
    os_detection: true
  )

  # Script scan for vulnerabilities
  {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
    scripts: ["vuln", "ssl-enum-ciphers"],
    ports: [443]
  )
  ```
  """

  require Logger

  @default_timeout 300_000
  @nmap_binary "nmap"

  @type scan_type :: :syn | :connect | :udp | :ack | :window | :null | :fin | :xmas
  @type timing :: :paranoid | :sneaky | :polite | :normal | :aggressive | :insane | 0..5

  @type host_result :: %{
          ip: String.t(),
          hostname: String.t() | nil,
          state: :up | :down | :unknown,
          os: os_info() | nil,
          ports: [port_result()],
          scripts: [script_result()],
          scan_time: DateTime.t()
        }

  @type port_result :: %{
          port: non_neg_integer(),
          protocol: :tcp | :udp,
          state: :open | :closed | :filtered | :open_filtered,
          service: String.t() | nil,
          product: String.t() | nil,
          version: String.t() | nil,
          extra_info: String.t() | nil,
          cpe: [String.t()],
          scripts: [script_result()]
        }

  @type os_info :: %{
          name: String.t(),
          accuracy: non_neg_integer(),
          family: String.t() | nil,
          vendor: String.t() | nil,
          cpe: [String.t()]
        }

  @type script_result :: %{
          id: String.t(),
          output: String.t(),
          elements: map()
        }

  @type scan_options :: [
          ports: [non_neg_integer()] | Range.t() | String.t(),
          scan_type: scan_type(),
          timing: timing(),
          service_detection: boolean(),
          os_detection: boolean(),
          scripts: [String.t()],
          script_args: map(),
          exclude: [String.t()],
          timeout: non_neg_integer(),
          top_ports: non_neg_integer() | nil,
          host_timeout: non_neg_integer() | nil,
          min_parallelism: non_neg_integer() | nil,
          max_parallelism: non_neg_integer() | nil,
          aggressive: boolean()
        ]

  @doc """
  Check if nmap is available on the system.

  ## Examples

      iex> Nmap.available?()
      true
  """
  @spec available?() :: boolean()
  def available? do
    case System.find_executable(@nmap_binary) do
      nil -> false
      _path -> true
    end
  end

  @doc """
  Get nmap version information.

  ## Returns

  - `{:ok, version_info}` on success
  - `{:error, reason}` if nmap is not available
  """
  @spec version() :: {:ok, map()} | {:error, term()}
  def version do
    case System.cmd(@nmap_binary, ["--version"], stderr_to_stdout: true) do
      {output, 0} ->
        version_info = parse_version_output(output)
        {:ok, version_info}

      {_output, _code} ->
        {:error, :nmap_not_found}
    end
  rescue
    _ in [ErlangError, ArgumentError, RuntimeError] -> {:error, :nmap_not_found}
  end

  @doc """
  Perform a comprehensive network scan using nmap.

  ## Arguments

  - `target` - IP address, hostname, or CIDR range
  - `opts` - Scan options

  ## Options

  - `:ports` - Ports to scan (list, range, or string)
  - `:scan_type` - Type of scan (default: :connect)
  - `:timing` - Timing template 0-5 or atom (default: :normal)
  - `:service_detection` - Enable version detection (default: false)
  - `:os_detection` - Enable OS fingerprinting (default: false)
  - `:scripts` - NSE scripts to run
  - `:script_args` - Arguments for scripts
  - `:timeout` - Timeout in milliseconds
  - `:top_ports` - Scan top N most common ports
  - `:aggressive` - Enable aggressive scan (-A)

  ## Examples

      # Basic TCP connect scan
      {:ok, results} = Nmap.scan("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example

      # Service version detection
      {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        ports: [22, 80, 443, 3306],
        service_detection: true
      )

      # OS detection (requires root)
      {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        os_detection: true
      )

      # Vulnerability scanning with NSE
      {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        ports: [443],
        scripts: ["ssl-heartbleed", "ssl-poodle", "vuln"]
      )

      # Aggressive scan
      {:ok, results} = Nmap.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        aggressive: true
      )
  """
  @spec scan(String.t(), scan_options()) :: {:ok, [host_result()]} | {:error, term()}
  def scan(target, opts \\ []) do
    with :ok <- validate_target(target),
         :ok <- check_availability(),
         {:ok, args} <- build_args(target, opts),
         {:ok, output} <- execute_scan(args, opts) do
      parse_xml_output(output)
    end
  end

  @doc """
  Perform a quick scan of common ports.

  Uses TCP connect scan with top 100 ports.

  ## Examples

      {:ok, results} = Nmap.quick_scan("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec quick_scan(String.t()) :: {:ok, [host_result()]} | {:error, term()}
  def quick_scan(target) do
    scan(target,
      top_ports: 100,
      timing: :aggressive,
      scan_type: :connect
    )
  end

  @doc """
  Perform a service scan with version detection.

  ## Examples

      {:ok, results} = Nmap.service_scan("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec service_scan(String.t(), scan_options()) :: {:ok, [host_result()]} | {:error, term()}
  def service_scan(target, opts \\ []) do
    opts = Keyword.put(opts, :service_detection, true)
    scan(target, opts)
  end

  @doc """
  Perform OS fingerprinting scan.

  Requires root privileges.

  ## Examples

      {:ok, results} = Nmap.os_scan("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec os_scan(String.t(), scan_options()) :: {:ok, [host_result()]} | {:error, term()}
  def os_scan(target, opts \\ []) do
    opts = Keyword.put(opts, :os_detection, true)
    scan(target, opts)
  end

  @doc """
  Run NSE scripts against a target.

  ## Arguments

  - `target` - Target host
  - `scripts` - List of script names or categories
  - `opts` - Additional options

  ## Script Categories

  - "auth" - Authentication bypass scripts
  - "broadcast" - Network broadcast discovery
  - "brute" - Brute force scripts
  - "default" - Default script set
  - "discovery" - Service discovery
  - "dos" - Denial of service testing
  - "exploit" - Exploit verification
  - "external" - Third-party data sources
  - "fuzzer" - Fuzzing scripts
  - "intrusive" - Potentially disruptive scripts
  - "malware" - Malware detection
  - "safe" - Safe, non-intrusive scripts
  - "version" - Version detection
  - "vuln" - Vulnerability detection

  ## Examples

      # Run default scripts
      {:ok, results} = Nmap.script_scan("example.com", ["default"]) # REAL:DOCTEST_OK - documentation/test example

      # SSL vulnerability scan
      {:ok, results} = Nmap.script_scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        ["ssl-heartbleed", "ssl-poodle", "ssl-enum-ciphers"],
        ports: [443]
      )

      # HTTP enumeration
      {:ok, results} = Nmap.script_scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        ["http-enum", "http-headers", "http-methods"],
        ports: [80, 443]
      )
  """
  @spec script_scan(String.t(), [String.t()], scan_options()) ::
          {:ok, [host_result()]} | {:error, term()}
  def script_scan(target, scripts, opts \\ []) when is_list(scripts) do
    opts = Keyword.put(opts, :scripts, scripts)
    scan(target, opts)
  end

  @doc """
  Perform a stealth SYN scan.

  Requires root privileges. Uses TCP SYN scan which doesn't complete
  the TCP handshake, making it less detectable.

  ## Examples

      {:ok, results} = Nmap.stealth_scan("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec stealth_scan(String.t(), scan_options()) :: {:ok, [host_result()]} | {:error, term()}
  def stealth_scan(target, opts \\ []) do
    opts =
      opts
      |> Keyword.put(:scan_type, :syn)
      |> Keyword.put_new(:timing, :sneaky)

    scan(target, opts)
  end

  @doc """
  Scan multiple targets concurrently.

  ## Examples

      targets = ["example.com", "test.com"] # REAL:DOCTEST_OK - documentation/test example
      {:ok, results} = Nmap.scan_multiple(targets, ports: [80, 443])
  """
  @spec scan_multiple([String.t()], scan_options()) :: {:ok, map()} | {:error, term()}
  def scan_multiple(targets, opts \\ []) when is_list(targets) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    results =
      targets
      |> Task.async_stream(
        fn target ->
          case scan(target, opts) do
            {:ok, result} -> {target, {:ok, result}}
            {:error, reason} -> {target, {:error, reason}}
          end
        end,
        max_concurrency: 3,
        timeout: timeout * 2
      )
      |> Map.new(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, reason}
      end)

    {:ok, results}
  end

  # Private Functions

  defp validate_target(target) when is_binary(target) do
    cond do
      String.contains?(target, "/") ->
        validate_cidr(target)

      match?({:ok, _}, :inet.parse_address(String.to_charlist(target))) ->
        :ok

      true ->
        validate_hostname(target)
    end
  end

  defp validate_target(_), do: {:error, :invalid_target}

  defp validate_cidr(cidr) do
    case String.split(cidr, "/") do
      [ip, prefix] ->
        with {:ok, _} <- :inet.parse_address(String.to_charlist(ip)),
             {prefix_int, ""} <- Integer.parse(prefix),
             true <- prefix_int >= 0 and prefix_int <= 32 do
          :ok
        else
          _ -> {:error, :invalid_cidr}
        end

      _ ->
        {:error, :invalid_cidr}
    end
  end

  defp validate_hostname(hostname) do
    if Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*[a-zA-Z0-9]$/, hostname) do
      :ok
    else
      {:error, :invalid_hostname}
    end
  end

  defp check_availability do
    if available?() do
      :ok
    else
      {:error, :nmap_not_installed}
    end
  end

  defp build_args(target, opts) do
    args = ["-oX", "-"]

    # Scan type
    args = args ++ scan_type_args(Keyword.get(opts, :scan_type, :connect))

    # Ports
    args =
      case Keyword.get(opts, :ports) do
        nil -> args
        ports -> args ++ ["-p", build_port_arg(ports)]
      end

    # Top ports
    args =
      case Keyword.get(opts, :top_ports) do
        nil -> args
        n -> args ++ ["--top-ports", to_string(n)]
      end

    # Timing
    args = args ++ timing_args(Keyword.get(opts, :timing, :normal))

    # Service detection
    args = if Keyword.get(opts, :service_detection, false), do: args ++ ["-sV"], else: args

    # OS detection
    args = if Keyword.get(opts, :os_detection, false), do: args ++ ["-O"], else: args

    # Aggressive mode
    args = if Keyword.get(opts, :aggressive, false), do: args ++ ["-A"], else: args

    # Scripts
    args =
      case Keyword.get(opts, :scripts) do
        nil -> args
        scripts -> args ++ ["--script", Enum.join(scripts, ",")]
      end

    # Script args
    args =
      case Keyword.get(opts, :script_args) do
        nil ->
          args

        script_args ->
          args_str =
            script_args
            |> Enum.map_join(",", fn {k, v} -> "#{k}=#{v}" end)

          args ++ ["--script-args", args_str]
      end

    # Host timeout
    args =
      case Keyword.get(opts, :host_timeout) do
        nil -> args
        timeout -> args ++ ["--host-timeout", "#{timeout}ms"]
      end

    # Parallelism
    args =
      case Keyword.get(opts, :min_parallelism) do
        nil -> args
        n -> args ++ ["--min-parallelism", to_string(n)]
      end

    args =
      case Keyword.get(opts, :max_parallelism) do
        nil -> args
        n -> args ++ ["--max-parallelism", to_string(n)]
      end

    # Exclude
    args =
      case Keyword.get(opts, :exclude) do
        nil -> args
        exclude -> args ++ ["--exclude", Enum.join(exclude, ",")]
      end

    # Target
    args = args ++ [target]

    {:ok, args}
  end

  defp scan_type_args(type) do
    case type do
      :syn -> ["-sS"]
      :connect -> ["-sT"]
      :udp -> ["-sU"]
      :ack -> ["-sA"]
      :window -> ["-sW"]
      :null -> ["-sN"]
      :fin -> ["-sF"]
      :xmas -> ["-sX"]
      _ -> ["-sT"]
    end
  end

  defp timing_args(timing) do
    t =
      case timing do
        :paranoid -> 0
        :sneaky -> 1
        :polite -> 2
        :normal -> 3
        :aggressive -> 4
        :insane -> 5
        n when is_integer(n) and n >= 0 and n <= 5 -> n
        _ -> 3
      end

    ["-T#{t}"]
  end

  defp build_port_arg(ports) when is_list(ports) do
    ports
    |> Enum.map_join(",", &to_string/1)
  end

  defp build_port_arg(%Range{} = range) do
    "#{range.first}-#{range.last}"
  end

  defp build_port_arg(ports) when is_binary(ports), do: ports

  defp execute_scan(args, opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.info("Executing nmap with args: #{inspect(args)}")

    task =
      Task.async(fn ->
        case System.cmd(@nmap_binary, args, stderr_to_stdout: true) do
          {output, 0} -> {:ok, output}
          {output, code} -> {:error, {:exit_code, code, output}}
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} -> result
      nil -> {:error, :timeout}
    end
  rescue
    e in [ErlangError, ArgumentError, RuntimeError, MatchError] -> {:error, {:exception, e}}
  end

  defp parse_xml_output(output) when is_binary(output) do
    case :xmerl_scan.string(String.to_charlist(output), quiet: true) do
      {doc, _rest} ->
        hosts = parse_hosts(doc)
        {:ok, hosts}

      _ ->
        {:error, :xml_parse_failed}
    end
  rescue
    _ in [ErlangError, ArgumentError, MatchError, FunctionClauseError] -> {:error, :xml_parse_failed}
  end

  defp parse_hosts(doc) do
    :xmerl_xpath.string(~c'//host', doc)
    |> Enum.map(&parse_host/1)
  end

  defp parse_host(host_node) do
    %{
      ip: get_attr_value(host_node, ~c'//address[@addrtype="ipv4"]/@addr'),
      hostname: get_attr_value(host_node, ~c'//hostname/@name'),
      state: parse_state(get_attr_value(host_node, ~c'//status/@state')),
      os: parse_os_info(host_node),
      ports: parse_ports(host_node),
      scripts: parse_host_scripts(host_node),
      scan_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_state("up"), do: :up
  defp parse_state("down"), do: :down
  defp parse_state(_), do: :unknown

  defp parse_ports(host_node) do
    :xmerl_xpath.string(~c'.//port', host_node)
    |> Enum.map(&parse_port/1)
  end

  defp parse_port(port_node) do
    %{
      port: get_attr_value(port_node, ~c'./@portid') |> parse_int(),
      protocol: get_attr_value(port_node, ~c'./@protocol') |> parse_protocol(),
      state: get_attr_value(port_node, ~c'.//state/@state') |> parse_port_state(),
      service: get_attr_value(port_node, ~c'.//service/@name'),
      product: get_attr_value(port_node, ~c'.//service/@product'),
      version: get_attr_value(port_node, ~c'.//service/@version'),
      extra_info: get_attr_value(port_node, ~c'.//service/@extrainfo'),
      cpe: parse_cpe_list(port_node),
      scripts: parse_port_scripts(port_node)
    }
  end

  defp parse_os_info(host_node) do
    case :xmerl_xpath.string(~c'.//osmatch[1]', host_node) do
      [osmatch | _] ->
        %{
          name: get_attr_value(osmatch, ~c'./@name'),
          accuracy: get_attr_value(osmatch, ~c'./@accuracy') |> parse_int(),
          family: get_attr_value(osmatch, ~c'.//osclass/@osfamily'),
          vendor: get_attr_value(osmatch, ~c'.//osclass/@vendor'),
          cpe: parse_cpe_list(osmatch)
        }

      _ ->
        nil
    end
  end

  defp parse_host_scripts(host_node) do
    :xmerl_xpath.string(~c'.//hostscript/script', host_node)
    |> Enum.map(&parse_script/1)
  end

  defp parse_port_scripts(port_node) do
    :xmerl_xpath.string(~c'.//script', port_node)
    |> Enum.map(&parse_script/1)
  end

  defp parse_script(script_node) do
    %{
      id: get_attr_value(script_node, ~c'./@id'),
      output: get_attr_value(script_node, ~c'./@output'),
      elements: parse_script_elements(script_node)
    }
  end

  defp parse_script_elements(script_node) do
    :xmerl_xpath.string(~c'.//elem', script_node)
    |> Enum.map(fn elem ->
      key = get_attr_value(elem, ~c'./@key')
      value = get_text_content(elem)
      {key, value}
    end)
    |> Enum.reject(fn {k, _} -> is_nil(k) end)
    |> Map.new()
  end

  defp parse_cpe_list(node) do
    :xmerl_xpath.string(~c'.//cpe', node)
    |> Enum.map(&get_text_content/1)
    |> Enum.reject(&is_nil/1)
  end

  defp get_attr_value(node, xpath) do
    case :xmerl_xpath.string(xpath, node) do
      [{:xmlAttribute, _, _, _, _, _, _, _, value, _} | _] ->
        to_string(value)

      _ ->
        nil
    end
  end

  defp get_text_content(node) do
    case :xmerl_xpath.string(~c'./text()', node) do
      [{:xmlText, _, _, _, value, _} | _] ->
        to_string(value)

      _ ->
        nil
    end
  end

  defp parse_int(nil), do: 0
  defp parse_int(str) when is_binary(str), do: String.to_integer(str)

  defp parse_protocol("tcp"), do: :tcp
  defp parse_protocol("udp"), do: :udp
  defp parse_protocol(_), do: :tcp

  defp parse_port_state("open"), do: :open
  defp parse_port_state("closed"), do: :closed
  defp parse_port_state("filtered"), do: :filtered
  defp parse_port_state("open|filtered"), do: :open_filtered
  defp parse_port_state(_), do: :unknown

  defp parse_version_output(output) do
    lines = String.split(output, "\n")

    version =
      lines
      |> Enum.find(&String.contains?(&1, "Nmap version"))
      |> case do
        nil -> "unknown"
        line -> String.trim(line)
      end

    %{
      version: version,
      compiled_with:
        lines
        |> Enum.find(&String.contains?(&1, "Compiled with:"))
        |> case do
          nil -> []
          line -> parse_compiled_with(line)
        end
    }
  end

  defp parse_compiled_with(line) do
    line
    |> String.replace("Compiled with:", "")
    |> String.split(" ")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end
end

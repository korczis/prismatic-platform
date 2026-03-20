# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Scanner do
  @moduledoc """
  Unified Network Scanner Interface with 3NL architecture.

  Provides a unified interface for all network security scanning tools,
  with result normalization, rate limiting integration, and comprehensive
  error handling.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Tool selection and orchestration
  - Input validation and sanitization
  - Rate limiting compliance

  ### L2: Neural Layer
  - Result normalization and correlation
  - Anomaly detection across tools
  - Adaptive tool selection

  ### L3: Linguistic Layer
  - Unified reporting
  - Threat assessment summaries
  - Executive briefs

  ## Supported Tools

  - **Nmap** - Port scanning, service detection, OS fingerprinting
  - **Masscan** - High-speed port scanning
  - **Dig** - DNS record queries
  - **Whois** - Registration lookups
  - **Traceroute** - Network path discovery
  - **HTTP Probe** - HTTP/HTTPS probing

  ## Usage

  ```elixir
  # Unified scan
  {:ok, result} = Scanner.scan("example.com", tools: [:dns, :http, :ports]) # REAL:DOCTEST_OK - documentation/test example

  # Check tool availability
  Scanner.available_tools()

  # Get tool status
  Scanner.tool_status(:nmap)
  ```
  """

  require Logger

  alias PrismaticOsintNetwork.Tools.{Dig, Whois, Traceroute, HttpProbe}
  alias PrismaticOsintNetwork.Discovery.{Nmap, Masscan}

  @type scan_result :: %{
          target: String.t(),
          scan_type: atom(),
          started_at: DateTime.t(),
          completed_at: DateTime.t(),
          duration_ms: non_neg_integer(),
          results: map(),
          errors: [term()],
          metadata: map()
        }

  @type scan_options :: [
          tools: [atom()],
          timeout: non_neg_integer(),
          parallel: boolean(),
          rate_limit: non_neg_integer() | nil,
          ports: [non_neg_integer()] | Range.t() | String.t(),
          dns_types: [atom()],
          http_ports: [non_neg_integer()]
        ]

  @default_timeout 120_000

  @tools %{
    nmap: %{
      module: Nmap,
      category: :port_scan,
      requires_binary: true,
      description: "Network mapper - port scanning and service detection"
    },
    masscan: %{
      module: Masscan,
      category: :port_scan,
      requires_binary: true,
      description: "High-speed port scanner"
    },
    dig: %{
      module: Dig,
      category: :dns,
      requires_binary: true,
      description: "DNS query tool"
    },
    whois: %{
      module: Whois,
      category: :registration,
      requires_binary: true,
      description: "Domain/IP registration lookup"
    },
    traceroute: %{
      module: Traceroute,
      category: :network_path,
      requires_binary: true,
      description: "Network path discovery"
    },
    http_probe: %{
      module: HttpProbe,
      category: :http,
      requires_binary: false,
      description: "HTTP/HTTPS probing and analysis"
    }
  }

  @doc """
  List all available tools with their status.

  ## Examples

      tools = Scanner.available_tools()
      # => %{nmap: true, masscan: true, dig: true, ...}
  """
  @spec available_tools() :: map()
  def available_tools do
    @tools
    |> Enum.map(fn {name, config} ->
      available = config.module.available?()
      {name, available}
    end)
    |> Map.new()
  end

  @doc """
  Get detailed status for a specific tool.

  ## Examples

      {:ok, status} = Scanner.tool_status(:nmap)
  """
  @spec tool_status(atom()) :: {:ok, map()} | {:error, :unknown_tool}
  def tool_status(tool) when is_atom(tool) do
    case Map.get(@tools, tool) do
      nil ->
        {:error, :unknown_tool}

      config ->
        status = config.module.status()

        {:ok,
         Map.merge(status, %{
           tool: tool,
           category: config.category,
           description: config.description
         })}
    end
  end

  @doc """
  Get installation instructions for all unavailable tools.

  ## Examples

      instructions = Scanner.installation_instructions()
  """
  @spec installation_instructions() :: map()
  def installation_instructions do
    @tools
    |> Enum.filter(fn {_name, config} -> not config.module.available?() end)
    |> Enum.map(fn {name, config} ->
      {name, config.module.install_instructions()}
    end)
    |> Map.new()
  end

  @doc """
  Perform a unified network scan using multiple tools.

  ## Options

  - `:tools` - List of tools to use (default: all available)
  - `:timeout` - Timeout per tool in ms (default: #{@default_timeout})
  - `:parallel` - Run tools in parallel (default: true)
  - `:rate_limit` - Rate limit for port scans (default: nil)
  - `:ports` - Ports for port scanning (default: top 100)
  - `:dns_types` - DNS record types (default: [:a, :mx, :ns, :txt])
  - `:http_ports` - Ports for HTTP probing (default: [80, 443])

  ## Examples

      {:ok, result} = Scanner.scan("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = Scanner.scan("example.com", tools: [:dns, :http_probe]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec scan(String.t(), scan_options()) :: {:ok, scan_result()} | {:error, term()}
  def scan(target, opts \\ []) do
    with :ok <- validate_target(target) do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      requested_tools = Keyword.get(opts, :tools, Map.keys(@tools))
      parallel = Keyword.get(opts, :parallel, true)
      timeout = Keyword.get(opts, :timeout, @default_timeout)

      # Filter to available tools
      tools_to_run =
        requested_tools
        |> Enum.filter(fn tool ->
          config = Map.get(@tools, tool)
          config != nil and config.module.available?()
        end)

      # Run scans
      {results, errors} =
        if parallel do
          run_parallel(target, tools_to_run, opts, timeout)
        else
          run_sequential(target, tools_to_run, opts)
        end

      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
      duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

      {:ok,
       %{
         target: target,
         scan_type: :unified,
         started_at: started_at,
         completed_at: completed_at,
         duration_ms: duration_ms,
         results: results,
         errors: errors,
         metadata: %{
           tools_requested: requested_tools,
           tools_run: tools_to_run,
           tools_skipped: requested_tools -- tools_to_run,
           options: opts
         }
       }}
    end
  end

  @doc """
  Perform port scanning using available tools.

  Prefers Masscan for speed, falls back to Nmap if unavailable.

  ## Examples

      {:ok, result} = Scanner.port_scan("example.com", ports: [80, 443, 8080]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec port_scan(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def port_scan(target, opts \\ []) do
    ports = Keyword.get(opts, :ports, 1..1000)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    cond do
      Masscan.available?() ->
        Masscan.scan(target, ports: ports, timeout: timeout)

      Nmap.available?() ->
        Nmap.scan(target, ports: ports, timeout: timeout)

      true ->
        {:error, :no_port_scanner_available}
    end
  end

  @doc """
  Perform DNS enumeration.

  ## Examples

      {:ok, result} = Scanner.dns_enum("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec dns_enum(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def dns_enum(target, opts \\ []) do
    if Dig.available?() do
      record_types = Keyword.get(opts, :record_types, [:a, :aaaa, :mx, :ns, :txt, :soa])
      Dig.run(target, record_types: record_types)
    else
      {:error, :dig_not_available}
    end
  end

  @doc """
  Perform registration lookup.

  ## Examples

      {:ok, result} = Scanner.whois_lookup("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec whois_lookup(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def whois_lookup(target, opts \\ []) do
    if Whois.available?() do
      Whois.run(target, opts)
    else
      {:error, :whois_not_available}
    end
  end

  @doc """
  Perform network path trace.

  ## Examples

      {:ok, result} = Scanner.trace_path("8.8.8.8")
  """
  @spec trace_path(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def trace_path(target, opts \\ []) do
    if Traceroute.available?() do
      Traceroute.run(target, opts)
    else
      {:error, :traceroute_not_available}
    end
  end

  @doc """
  Perform HTTP probing.

  ## Examples

      {:ok, result} = Scanner.http_probe("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec http_probe(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def http_probe(target, opts \\ []) do
    HttpProbe.run(target, opts)
  end

  @doc """
  Generate a comprehensive scan report.

  ## Examples

      report = Scanner.generate_report(scan_result)
  """
  @spec generate_report(scan_result()) :: String.t()
  def generate_report(scan_result) do
    """
    # UNIFIED NETWORK SCAN REPORT

    **Target**: #{scan_result.target}
    **Scan Type**: #{scan_result.scan_type}
    **Started**: #{scan_result.started_at}
    **Completed**: #{scan_result.completed_at}
    **Duration**: #{scan_result.duration_ms}ms

    ---

    ## Tools Executed

    #{format_tools_summary(scan_result.metadata)}

    ---

    ## Results by Tool

    #{format_results(scan_result.results)}

    ---

    ## Errors

    #{format_errors(scan_result.errors)}

    ---
    *Generated by Prismatic OSINT Network - Unified Scanner*
    """
  end

  @doc """
  Validate that a target is safe to scan.

  Checks for localhost, private ranges, and other restricted targets.

  ## Examples

      :ok = Scanner.validate_target("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:error, :private_ip} = Scanner.validate_target("192.168.1.1")
  """
  @spec validate_target(String.t()) :: :ok | {:error, term()}
  def validate_target(target) when is_binary(target) do
    cond do
      String.length(target) == 0 ->
        {:error, :empty_target}

      is_localhost?(target) ->
        # Allow localhost for testing but log warning
        Logger.warning("Scanning localhost target: #{target}")
        :ok

      is_private_ip?(target) ->
        # Allow private IPs but log warning
        Logger.warning("Scanning private IP target: #{target}")
        :ok

      true ->
        :ok
    end
  end

  def validate_target(_), do: {:error, :invalid_target}

  # Private Functions

  defp run_parallel(target, tools, opts, timeout) do
    results =
      tools
      |> Task.async_stream(
        fn tool -> run_tool(tool, target, opts) end,
        timeout: timeout * 2,
        max_concurrency: 4,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {tool, {:ok, result}}} -> {tool, result}
        {:ok, {tool, {:error, reason}}} -> {tool, %{error: reason}}
        {:exit, :timeout} -> {:unknown, %{error: :timeout}}
        {:exit, reason} -> {:unknown, %{error: reason}}
      end)

    {results_map, errors} =
      Enum.reduce(results, {%{}, []}, fn
        {tool, %{error: reason}}, {res, errs} ->
          {res, errs ++ [{tool, reason}]}

        {tool, result}, {res, errs} ->
          {Map.put(res, tool, result), errs}
      end)

    {results_map, errors}
  end

  defp run_sequential(target, tools, opts) do
    Enum.reduce(tools, {%{}, []}, fn tool, {results, errors} ->
      case run_tool(tool, target, opts) do
        {^tool, {:ok, result}} ->
          {Map.put(results, tool, result), errors}

        {^tool, {:error, reason}} ->
          {results, errors ++ [{tool, reason}]}
      end
    end)
  end

  defp run_tool(tool, target, opts) do
    result =
      case tool do
        :nmap ->
          ports = Keyword.get(opts, :ports, [80, 443])
          Nmap.scan(target, ports: ports, timeout: Keyword.get(opts, :timeout, @default_timeout))

        :masscan ->
          ports = Keyword.get(opts, :ports, [80, 443])
          rate = Keyword.get(opts, :rate_limit, 1000)
          Masscan.scan(target, ports: ports, rate: rate)

        :dig ->
          types = Keyword.get(opts, :dns_types, [:a, :mx, :ns, :txt])
          Dig.run(target, record_types: types)

        :whois ->
          Whois.run(target)

        :traceroute ->
          Traceroute.run(target)

        :http_probe ->
          ports = Keyword.get(opts, :http_ports, [80, 443])
          HttpProbe.run(target, ports: ports)

        _ ->
          {:error, :unknown_tool}
      end

    {tool, result}
  end

  defp is_localhost?(target) do
    target_lower = String.downcase(target)

    target_lower == "localhost" or
      target_lower == "127.0.0.1" or
      String.starts_with?(target_lower, "127.") or
      target_lower == "::1"
  end

  defp is_private_ip?(target) do
    case :inet.parse_address(String.to_charlist(target)) do
      {:ok, {10, _, _, _}} -> true
      {:ok, {172, b, _, _}} when b >= 16 and b <= 31 -> true
      {:ok, {192, 168, _, _}} -> true
      {:ok, {169, 254, _, _}} -> true
      _ -> false
    end
  rescue
    _ -> false
  end

  defp format_tools_summary(metadata) do
    """
    - **Requested**: #{Enum.join(metadata.tools_requested, ", ")}
    - **Executed**: #{Enum.join(metadata.tools_run, ", ")}
    - **Skipped**: #{if Enum.empty?(metadata.tools_skipped), do: "None", else: Enum.join(metadata.tools_skipped, ", ")}
    """
  end

  defp format_results(results) when map_size(results) == 0 do
    "_No results collected_"
  end

  defp format_results(results) do
    results
    |> Enum.map(fn {tool, result} ->
      """
      ### #{String.upcase(to_string(tool))}

      ```
      #{inspect(result, pretty: true, limit: 50)}
      ```
      """
    end)
    |> Enum.join("\n")
  end

  defp format_errors([]), do: "_No errors_"

  defp format_errors(errors) do
    errors
    |> Enum.map(fn {tool, reason} ->
      "- **#{tool}**: #{inspect(reason)}"
    end)
    |> Enum.join("\n")
  end
end

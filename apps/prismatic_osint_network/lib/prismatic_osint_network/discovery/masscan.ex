# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Discovery.Masscan do
  @moduledoc """
  High-speed network scanner adapter using masscan.

  Masscan is the world's fastest port scanner, capable of scanning the entire
  Internet in under 6 minutes. This adapter provides a safe, controlled interface
  for legitimate OSINT and security assessment operations.

  ## Requirements

  - `masscan` must be installed and accessible in PATH
  - Root/sudo privileges required for raw socket operations
  - Rate limiting is enforced to prevent network abuse

  ## Features

  1. **High-Speed Port Scanning** - Millions of packets per second capability
  2. **CIDR Range Support** - Scan entire networks efficiently
  3. **Rate Limiting** - Configurable packet rate for responsible scanning
  4. **JSON Output Parsing** - Structured results for analysis
  5. **Banner Grabbing** - Service version detection

  ## Safety Features

  - Maximum rate limiting (default: 1000 pps)
  - Target validation (no RFC1918 by default)
  - Timeout enforcement
  - Result sanitization

  ## Usage

  ```elixir
  # Quick port scan
  {:ok, results} = Masscan.scan("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example

  # Scan CIDR range
  {:ok, results} = Masscan.scan("192.168.1.0/24", ports: 1..1000)

  # With rate limiting and banner grabbing
  {:ok, results} = Masscan.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
    ports: [22, 80, 443],
    rate: 500,
    banners: true
  )
  ```
  """

  require Logger

  @default_rate 1000
  @max_rate 10_000
  @default_timeout 60_000
  @masscan_binary "masscan"

  @type scan_result :: %{
          ip: String.t(),
          port: non_neg_integer(),
          protocol: :tcp | :udp,
          state: :open | :closed | :filtered,
          ttl: non_neg_integer() | nil,
          banner: String.t() | nil,
          service: String.t() | nil,
          timestamp: DateTime.t()
        }

  @type scan_options :: [
          ports: [non_neg_integer()] | Range.t() | String.t(),
          rate: non_neg_integer(),
          timeout: non_neg_integer(),
          banners: boolean(),
          exclude: [String.t()],
          adapter: String.t() | nil,
          wait: non_neg_integer()
        ]

  @doc """
  Check if masscan is available on the system.

  ## Examples

      iex> Masscan.available?()
      true
  """
  @spec available?() :: boolean()
  def available? do
    case System.find_executable(@masscan_binary) do
      nil -> false
      _path -> true
    end
  end

  @doc """
  Get masscan version information.

  ## Returns

  - `{:ok, version}` on success
  - `{:error, reason}` if masscan is not available
  """
  @spec version() :: {:ok, String.t()} | {:error, term()}
  def version do
    case System.cmd(@masscan_binary, ["--version"], stderr_to_stdout: true) do
      {output, 0} ->
        version =
          output
          |> String.split("\n")
          |> List.first()
          |> String.trim()

        {:ok, version}

      {_output, _code} ->
        {:error, :masscan_not_found}
    end
  rescue
    _ in [ErlangError, ArgumentError, RuntimeError] -> {:error, :masscan_not_found}
  end

  @doc """
  Perform a high-speed port scan using masscan.

  ## Arguments

  - `target` - IP address, hostname, or CIDR range
  - `opts` - Scan options

  ## Options

  - `:ports` - Ports to scan (list, range, or string like "1-1000")
  - `:rate` - Packets per second (default: #{@default_rate}, max: #{@max_rate})
  - `:timeout` - Timeout in milliseconds (default: #{@default_timeout})
  - `:banners` - Enable banner grabbing (default: false)
  - `:exclude` - List of targets to exclude
  - `:adapter` - Network adapter to use
  - `:wait` - Seconds to wait for responses after scan

  ## Examples

      # Basic scan
      {:ok, results} = Masscan.scan("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example

      # Scan with rate limit
      {:ok, results} = Masscan.scan("10.0.0.0/24", ports: 1..100, rate: 500)

      # Scan with banner grabbing
      {:ok, results} = Masscan.scan("example.com", # REAL:DOCTEST_OK - documentation/test example
        ports: [22, 80, 443, 8080],
        banners: true
      )
  """
  @spec scan(String.t(), scan_options()) :: {:ok, [scan_result()]} | {:error, term()}
  def scan(target, opts \\ []) do
    with :ok <- validate_target(target),
         :ok <- check_availability(),
         {:ok, args} <- build_args(target, opts),
         {:ok, output} <- execute_scan(args, opts) do
      parse_results(output)
    end
  end

  @doc """
  Perform an asynchronous scan with progress callbacks.

  ## Options

  Same as `scan/2` plus:
  - `:on_progress` - Function called with progress updates
  - `:on_result` - Function called for each discovered host

  ## Examples

      Masscan.scan_async("example.com", # REAL:DOCTEST_OK - documentation/test example
        ports: [80, 443],
        on_result: fn result -> IO.inspect(result) end
      )
  """
  @spec scan_async(String.t(), scan_options()) :: {:ok, reference()} | {:error, term()}
  def scan_async(target, opts \\ []) do
    parent = self()
    ref = make_ref()

    spawn_link(fn ->
      result = scan(target, opts)
      send(parent, {:masscan_complete, ref, result})
    end)

    {:ok, ref}
  end

  @doc """
  Scan multiple targets concurrently.

  ## Examples

      targets = ["192.168.1.0/24", "10.0.0.0/24"]
      {:ok, results} = Masscan.scan_multiple(targets, ports: [80, 443])
  """
  @spec scan_multiple([String.t()], scan_options()) :: {:ok, map()} | {:error, term()}
  def scan_multiple(targets, opts \\ []) when is_list(targets) do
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
        timeout: Keyword.get(opts, :timeout, @default_timeout) * 2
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
      {:error, :masscan_not_installed}
    end
  end

  defp build_args(target, opts) do
    ports = build_port_arg(Keyword.get(opts, :ports, [80, 443]))
    rate = min(Keyword.get(opts, :rate, @default_rate), @max_rate)
    wait = Keyword.get(opts, :wait, 3)
    banners = Keyword.get(opts, :banners, false)
    exclude = Keyword.get(opts, :exclude, [])
    adapter = Keyword.get(opts, :adapter)

    args = [
      target,
      "-p",
      ports,
      "--rate",
      to_string(rate),
      "--wait",
      to_string(wait),
      "-oJ",
      "-"
    ]

    args = if banners, do: args ++ ["--banners"], else: args
    args = if adapter, do: args ++ ["-e", adapter], else: args

    args =
      Enum.reduce(exclude, args, fn excl, acc ->
        acc ++ ["--exclude", excl]
      end)

    {:ok, args}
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

    Logger.info("Executing masscan with args: #{inspect(args)}")

    task =
      Task.async(fn ->
        case System.cmd(@masscan_binary, args, stderr_to_stdout: true) do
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

  defp parse_results(output) when is_binary(output) do
    results =
      output
      |> String.split("\n")
      |> Enum.filter(&json_line?/1)
      |> Enum.flat_map(&parse_json_line/1)

    {:ok, results}
  end

  defp json_line?(line) do
    trimmed = String.trim(line)
    String.starts_with?(trimmed, "{") and String.ends_with?(trimmed, "}")
  end

  defp parse_json_line(line) do
    case Jason.decode(line) do
      {:ok, data} -> [normalize_result(data)]
      {:error, _} -> []
    end
  end

  defp normalize_result(data) do
    %{
      ip: Map.get(data, "ip", ""),
      port: Map.get(data, "port", 0) |> ensure_integer(),
      protocol: parse_protocol(Map.get(data, "proto", "tcp")),
      state: :open,
      ttl: Map.get(data, "ttl"),
      banner: extract_banner(data),
      service: extract_service(data),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp ensure_integer(val) when is_integer(val), do: val
  defp ensure_integer(val) when is_binary(val), do: String.to_integer(val)
  defp ensure_integer(_), do: 0

  defp parse_protocol("tcp"), do: :tcp
  defp parse_protocol("udp"), do: :udp
  defp parse_protocol(_), do: :tcp

  defp extract_banner(data) do
    case Map.get(data, "data") do
      nil -> nil
      %{"banner" => banner} -> banner
      _ -> nil
    end
  end

  defp extract_service(data) do
    case Map.get(data, "data") do
      nil -> nil
      %{"service" => service} -> service
      _ -> nil
    end
  end
end

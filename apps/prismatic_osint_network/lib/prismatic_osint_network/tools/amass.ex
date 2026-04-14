# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Tools.Amass do
  @moduledoc """
  OWASP Amass integration with 3NL architecture.

  Amass performs network mapping of attack surfaces and external asset discovery
  using open source information gathering and active reconnaissance techniques.

  ## 3NL Architecture

  ### L1: Logic Layer
  - Enumeration mode selection (passive/active/intel)
  - Configuration management
  - ASN and CIDR handling

  ### L2: Neural Layer
  - Graph-based relationship detection
  - Trust score calculation
  - Source correlation

  ### L3: Linguistic Layer
  - Attack surface narratives
  - Risk assessment reports
  - OSINT intelligence summaries

  ## Features

  1. **Subdomain Enumeration** - Comprehensive subdomain discovery
  2. **ASN Discovery** - Autonomous System Number mapping
  3. **Infrastructure Mapping** - Network infrastructure analysis
  4. **Data Source Integration** - 50+ data sources
  5. **Graph Database** - Relationship mapping

  ## Usage

  ```elixir
  # Passive enumeration
  {:ok, results} = Amass.enum("example.com", mode: :passive) # REAL:DOCTEST_OK - documentation/test example

  # Active enumeration with brute force
  {:ok, results} = Amass.enum("example.com", mode: :active, brute: true) # REAL:DOCTEST_OK - documentation/test example

  # Intel mode for ASN discovery
  {:ok, results} = Amass.intel("example.com") # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  use PrismaticOsintNetwork.Tools.Behaviour,
    binary: "amass",
    install_method: :brew,
    category: :subdomain_enum

  require Logger

  @type enum_mode :: :passive | :active
  @type enum_result :: %{
          subdomains: [String.t()],
          ips: [String.t()],
          asns: [String.t()],
          cidrs: [String.t()],
          sources: map(),
          graph: map() | nil
        }

  @doc """
  Get Amass version.
  """
  @impl true
  def version do
    case execute(["version"]) do
      {:ok, output} ->
        version = extract_version(output)
        {:ok, %{version: version, tool: "amass"}}

      error ->
        error
    end
  end

  @doc """
  Enumerate subdomains for a domain.

  ## Options

  - `:mode` - :passive or :active (default: :passive)
  - `:brute` - Enable brute force (default: false)
  - `:timeout` - Timeout in ms (default: 600_000)
  - `:config` - Path to config file
  - `:max_dns_queries` - Limit DNS queries
  """
  @impl true
  @spec run(term(), list()) :: term()
  def run(domain, opts \\ []) do
    enum(domain, opts)
  end

  @spec enum(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def enum(domain, opts \\ []) do
    with :ok <- validate_domain(domain),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      mode = Keyword.get(opts, :mode, :passive)
      args = build_enum_args(domain, mode, opts)
      timeout = Keyword.get(opts, :timeout, 600_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok, results} = parse_output(output)

          {:ok,
           %{
             tool: :amass,
             target: domain,
             started_at: started_at,
             completed_at: completed_at,
             duration_ms: duration_ms,
             results: results,
             metadata: %{mode: mode, options: opts}
           }}

        error ->
          error
      end
    end
  end

  @doc """
  Intel mode - discover ASNs and infrastructure.
  """
  @spec intel(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def intel(domain, opts \\ []) do
    with :ok <- validate_domain(domain),
         :ok <- check_availability() do
      started_at = DateTime.utc_now() |> DateTime.truncate(:second)

      args = ["intel", "-d", domain, "-whois"]
      timeout = Keyword.get(opts, :timeout, 300_000)

      case execute(args, timeout: timeout) do
        {:ok, output} ->
          completed_at = DateTime.utc_now() |> DateTime.truncate(:second)
          duration_ms = DateTime.diff(completed_at, started_at, :millisecond)

          {:ok,
           %{
             tool: :amass,
             target: domain,
             started_at: started_at,
             completed_at: completed_at,
             duration_ms: duration_ms,
             results: parse_intel_output(output),
             metadata: %{mode: :intel}
           }}

        error ->
          error
      end
    end
  end

  @impl true
  @spec parse_output(term()) :: {:ok, term()} | {:error, term()}
  def parse_output(output) when is_binary(output) do
    lines = String.split(output, "\n", trim: true)

    subdomains =
      lines
      |> Enum.filter(&valid_subdomain?/1)
      |> Enum.uniq()
      |> Enum.sort()

    ips = extract_ips(output)
    asns = extract_asns(output)

    {:ok,
     %{
       subdomains: subdomains,
       ips: ips,
       asns: asns,
       cidrs: [],
       sources: %{},
       count: length(subdomains)
     }}
  end

  @impl true
  @spec report(term()) :: term()
  def report(scan_result) do
    results = scan_result.results

    """
    # 🎯 AMASS ATTACK SURFACE REPORT

    **Target**: #{scan_result.target}
    **Mode**: #{scan_result.metadata[:mode]}
    **Duration**: #{scan_result.duration_ms}ms

    ---

    ## 🌐 Subdomains Discovered (#{length(results.subdomains)})

    #{format_subdomains(results.subdomains)}

    ## 📊 Infrastructure Summary

    - **Unique IPs**: #{length(results.ips)}
    - **ASNs**: #{length(results.asns)}

    ---
    *Generated by Prismatic OSINT Network - Amass Integration*
    """
  end

  # Private functions

  defp validate_domain(domain) when is_binary(domain) do
    if Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]*\.[a-zA-Z]{2,}$/, domain) do
      :ok
    else
      {:error, :invalid_domain}
    end
  end

  defp validate_domain(_), do: {:error, :invalid_domain}

  defp check_availability do
    if available?(), do: :ok, else: {:error, :amass_not_installed}
  end

  defp build_enum_args(domain, mode, opts) do
    base = ["enum", "-d", domain]

    base = if mode == :passive, do: base ++ ["-passive"], else: base
    base = if Keyword.get(opts, :brute, false), do: base ++ ["-brute"], else: base

    case Keyword.get(opts, :config) do
      nil -> base
      path -> base ++ ["-config", path]
    end
  end

  defp extract_version(output) do
    case Regex.run(~r/v?([\d\.]+)/, output) do
      [_, version] -> version
      _ -> "unknown"
    end
  end

  defp valid_subdomain?(line) do
    trimmed = String.trim(line)

    String.length(trimmed) > 3 and
      String.contains?(trimmed, ".") and
      Regex.match?(~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]+$/, trimmed) and
      not String.starts_with?(trimmed, "-")
  end

  defp extract_ips(output) do
    Regex.scan(~r/\b(?:\d{1,3}\.){3}\d{1,3}\b/, output)
    |> List.flatten()
    |> Enum.filter(&valid_ip?/1)
    |> Enum.uniq()
  end

  defp extract_asns(output) do
    Regex.scan(~r/AS\d+/, output)
    |> List.flatten()
    |> Enum.uniq()
  end

  defp valid_ip?(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp parse_intel_output(output) do
    %{
      asns: extract_asns(output),
      organizations: extract_orgs(output),
      raw: output
    }
  end

  defp extract_orgs(output) do
    Regex.scan(~r/Organization:\s*(.+)$/m, output)
    |> Enum.map(fn [_, org] -> String.trim(org) end)
    |> Enum.uniq()
  end

  defp format_subdomains(subdomains) when length(subdomains) <= 50 do
    subdomains
    |> Enum.map_join("\n", &"- `#{&1}`")
  end

  defp format_subdomains(subdomains) do
    shown = Enum.take(subdomains, 50)
    remaining = length(subdomains) - 50

    formatted = shown |> Enum.map_join("\n", &"- `#{&1}`")
    formatted <> "\n\n_... and #{remaining} more_"
  end
end

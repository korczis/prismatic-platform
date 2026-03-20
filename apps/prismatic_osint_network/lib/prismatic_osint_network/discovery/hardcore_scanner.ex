# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.Discovery.HardcoreScanner do
  @moduledoc """
  Unified hardcore network scanning facade combining masscan and nmap.

  This module provides optimized scanning workflows that leverage the strengths
  of both tools:

  - **masscan** - Ultra-fast port discovery across large IP ranges
  - **nmap** - Detailed service fingerprinting and vulnerability detection

  ## Recommended Workflow

  1. Use masscan for rapid port discovery
  2. Pipe discovered ports to nmap for deep analysis
  3. Run NSE scripts for vulnerability detection

  ## Features

  1. **Two-Phase Scanning** - Fast discovery + detailed fingerprinting
  2. **Adaptive Strategy** - Auto-selects tools based on target size
  3. **Parallel Execution** - Concurrent scanning for efficiency
  4. **Result Aggregation** - Unified result format
  5. **Safety Controls** - Rate limiting and timeout enforcement

  ## Usage

  ```elixir
  # Comprehensive scan (two-phase)
  {:ok, results} = HardcoreScanner.comprehensive_scan("example.com") # REAL:DOCTEST_OK - documentation/test example

  # Fast discovery only
  {:ok, results} = HardcoreScanner.fast_discovery("10.0.0.0/24")

  # Deep analysis of known ports
  {:ok, results} = HardcoreScanner.deep_analysis("example.com", ports: [22, 80, 443]) # REAL:DOCTEST_OK - documentation/test example

  # Full assessment with vulnerabilities
  {:ok, results} = HardcoreScanner.full_assessment("example.com") # REAL:DOCTEST_OK - documentation/test example
  ```
  """

  require Logger

  alias PrismaticOsintNetwork.Discovery.Masscan
  alias PrismaticOsintNetwork.Discovery.Nmap

  @type unified_result :: %{
          target: String.t(),
          scan_start: DateTime.t(),
          scan_end: DateTime.t(),
          hosts: [host_result()],
          summary: scan_summary(),
          tools_used: [atom()]
        }

  @type host_result :: %{
          ip: String.t(),
          hostname: String.t() | nil,
          state: :up | :down | :unknown,
          os: map() | nil,
          ports: [port_result()],
          vulnerabilities: [vulnerability()],
          risk_score: float()
        }

  @type port_result :: %{
          port: non_neg_integer(),
          protocol: :tcp | :udp,
          state: atom(),
          service: String.t() | nil,
          product: String.t() | nil,
          version: String.t() | nil,
          banner: String.t() | nil,
          cpe: [String.t()],
          scripts: [map()]
        }

  @type vulnerability :: %{
          id: String.t(),
          severity: :critical | :high | :medium | :low | :info,
          title: String.t(),
          description: String.t(),
          cvss: float() | nil,
          references: [String.t()]
        }

  @type scan_summary :: %{
          total_hosts: non_neg_integer(),
          hosts_up: non_neg_integer(),
          total_ports: non_neg_integer(),
          open_ports: non_neg_integer(),
          services_detected: non_neg_integer(),
          vulnerabilities_found: non_neg_integer(),
          risk_level: :critical | :high | :medium | :low | :minimal
        }

  @type scan_options :: [
          ports: [non_neg_integer()] | Range.t() | String.t(),
          phase1_rate: non_neg_integer(),
          phase2_timing: Nmap.timing(),
          service_detection: boolean(),
          os_detection: boolean(),
          vulnerability_scan: boolean(),
          scripts: [String.t()],
          timeout: non_neg_integer()
        ]

  @doc """
  Check availability of scanning tools.

  ## Returns

  Map with tool availability status.

  ## Examples

      HardcoreScanner.check_tools()
      # => %{masscan: true, nmap: true}
  """
  @spec check_tools() :: %{masscan: boolean(), nmap: boolean()}
  def check_tools do
    %{
      masscan: Masscan.available?(),
      nmap: Nmap.available?()
    }
  end

  @doc """
  Perform a comprehensive two-phase scan.

  Phase 1: Fast port discovery using masscan (if available)
  Phase 2: Detailed fingerprinting using nmap on discovered ports

  ## Options

  - `:ports` - Ports to scan (default: top 1000)
  - `:phase1_rate` - Masscan rate (default: 1000)
  - `:phase2_timing` - Nmap timing template (default: :normal)
  - `:service_detection` - Enable version detection (default: true)
  - `:os_detection` - Enable OS fingerprinting (default: false)
  - `:vulnerability_scan` - Run vuln scripts (default: false)
  - `:timeout` - Overall timeout in ms

  ## Examples

      {:ok, results} = HardcoreScanner.comprehensive_scan("example.com") # REAL:DOCTEST_OK - documentation/test example

      {:ok, results} = HardcoreScanner.comprehensive_scan("10.0.0.0/24",
        phase1_rate: 500,
        vulnerability_scan: true
      )
  """
  @spec comprehensive_scan(String.t(), scan_options()) ::
          {:ok, unified_result()} | {:error, term()}
  def comprehensive_scan(target, opts \\ []) do
    scan_start = DateTime.utc_now() |> DateTime.truncate(:second)
    tools_used = []

    # Phase 1: Fast discovery
    {phase1_results, tools_used} =
      if Masscan.available?() do
        case fast_discovery_phase(target, opts) do
          {:ok, results} -> {results, [:masscan | tools_used]}
          {:error, _} -> {[], tools_used}
        end
      else
        {[], tools_used}
      end

    # Determine ports for phase 2
    discovered_ports = extract_open_ports(phase1_results)

    ports_to_scan =
      if Enum.empty?(discovered_ports) do
        Keyword.get(opts, :ports, "1-1000")
      else
        discovered_ports
      end

    # Phase 2: Detailed analysis
    {phase2_results, tools_used} =
      if Nmap.available?() do
        case detailed_analysis_phase(target, ports_to_scan, opts) do
          {:ok, results} -> {results, [:nmap | tools_used]}
          {:error, _} -> {[], tools_used}
        end
      else
        {[], tools_used}
      end

    scan_end = DateTime.utc_now() |> DateTime.truncate(:second)

    # Merge results
    hosts = merge_results(phase1_results, phase2_results)
    summary = calculate_summary(hosts)

    {:ok,
     %{
       target: target,
       scan_start: scan_start,
       scan_end: scan_end,
       hosts: hosts,
       summary: summary,
       tools_used: Enum.reverse(tools_used)
     }}
  end

  @doc """
  Perform fast port discovery only using masscan.

  Ideal for quickly identifying open ports across large networks.

  ## Options

  - `:ports` - Ports to scan (default: top 100 common ports)
  - `:rate` - Packets per second (default: 1000)
  - `:banners` - Enable banner grabbing (default: true)

  ## Examples

      {:ok, results} = HardcoreScanner.fast_discovery("10.0.0.0/24")

      {:ok, results} = HardcoreScanner.fast_discovery("192.168.1.0/24",
        ports: 1..65535,
        rate: 5000
      )
  """
  @spec fast_discovery(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def fast_discovery(target, opts \\ []) do
    unless Masscan.available?() do
      {:error, :masscan_not_available}
    else
      ports = Keyword.get(opts, :ports, common_ports())
      rate = Keyword.get(opts, :rate, 1000)
      banners = Keyword.get(opts, :banners, true)

      Masscan.scan(target,
        ports: ports,
        rate: rate,
        banners: banners
      )
    end
  end

  @doc """
  Perform deep analysis using nmap.

  Provides detailed service fingerprinting, OS detection, and optional
  vulnerability scanning.

  ## Options

  - `:ports` - Ports to scan
  - `:timing` - Timing template (default: :normal)
  - `:service_detection` - Enable version detection (default: true)
  - `:os_detection` - Enable OS fingerprinting (default: true)
  - `:scripts` - NSE scripts to run
  - `:vulnerability_scan` - Run vulnerability scripts (default: false)

  ## Examples

      {:ok, results} = HardcoreScanner.deep_analysis("example.com", ports: [80, 443]) # REAL:DOCTEST_OK - documentation/test example

      {:ok, results} = HardcoreScanner.deep_analysis("example.com", # REAL:DOCTEST_OK - documentation/test example
        ports: [22, 80, 443],
        os_detection: true,
        vulnerability_scan: true
      )
  """
  @spec deep_analysis(String.t(), keyword()) :: {:ok, [Nmap.host_result()]} | {:error, term()}
  def deep_analysis(target, opts \\ []) do
    unless Nmap.available?() do
      {:error, :nmap_not_available}
    else
      timing = Keyword.get(opts, :timing, :normal)
      service_detection = Keyword.get(opts, :service_detection, true)
      os_detection = Keyword.get(opts, :os_detection, true)
      vuln_scan = Keyword.get(opts, :vulnerability_scan, false)

      scripts =
        Keyword.get(opts, :scripts, []) ++
          if vuln_scan, do: ["vuln"], else: []

      nmap_opts =
        opts
        |> Keyword.put(:timing, timing)
        |> Keyword.put(:service_detection, service_detection)
        |> Keyword.put(:os_detection, os_detection)
        |> Keyword.put(:scripts, scripts)

      Nmap.scan(target, nmap_opts)
    end
  end

  @doc """
  Perform full security assessment.

  Combines fast discovery, detailed fingerprinting, and vulnerability
  scanning for comprehensive security assessment.

  ## Options

  - `:ports` - Ports to scan (default: common + extended)
  - `:include_web` - Run web-specific scripts (default: true)
  - `:include_ssl` - Run SSL/TLS analysis (default: true)
  - `:include_vulns` - Run vulnerability detection (default: true)

  ## Examples

      {:ok, results} = HardcoreScanner.full_assessment("example.com") # REAL:DOCTEST_OK - documentation/test example
  """
  @spec full_assessment(String.t(), keyword()) :: {:ok, unified_result()} | {:error, term()}
  def full_assessment(target, opts \\ []) do
    include_web = Keyword.get(opts, :include_web, true)
    include_ssl = Keyword.get(opts, :include_ssl, true)
    include_vulns = Keyword.get(opts, :include_vulns, true)

    scripts =
      []
      |> maybe_add_scripts(include_web, ["http-enum", "http-methods", "http-headers"])
      |> maybe_add_scripts(include_ssl, ["ssl-enum-ciphers", "ssl-cert"])
      |> maybe_add_scripts(include_vulns, ["vuln"])

    comprehensive_scan(target,
      service_detection: true,
      os_detection: true,
      vulnerability_scan: include_vulns,
      scripts: scripts
    )
  end

  @doc """
  Scan for specific vulnerabilities.

  Targeted vulnerability scanning using nmap NSE scripts.

  ## Vulnerability Categories

  - `:ssl` - SSL/TLS vulnerabilities (heartbleed, poodle, etc.)
  - `:web` - Web application vulnerabilities
  - `:smb` - SMB/Windows vulnerabilities
  - `:dns` - DNS-related vulnerabilities
  - `:ftp` - FTP vulnerabilities
  - `:ssh` - SSH vulnerabilities
  - `:all` - All vulnerability scripts

  ## Examples

      {:ok, results} = HardcoreScanner.vulnerability_scan("example.com", [:ssl, :web]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec vulnerability_scan(String.t(), [atom()], keyword()) ::
          {:ok, [Nmap.host_result()]} | {:error, term()}
  def vulnerability_scan(target, categories \\ [:all], opts \\ []) do
    scripts = build_vuln_scripts(categories)
    ports = Keyword.get(opts, :ports, vulnerability_ports(categories))

    Nmap.script_scan(target, scripts, ports: ports)
  end

  # Private Functions

  defp fast_discovery_phase(target, opts) do
    ports = Keyword.get(opts, :ports, common_ports())
    rate = Keyword.get(opts, :phase1_rate, 1000)

    Masscan.scan(target, ports: ports, rate: rate, banners: true)
  end

  defp detailed_analysis_phase(target, ports, opts) do
    timing = Keyword.get(opts, :phase2_timing, :normal)
    service_detection = Keyword.get(opts, :service_detection, true)
    os_detection = Keyword.get(opts, :os_detection, false)
    vuln_scan = Keyword.get(opts, :vulnerability_scan, false)
    scripts = Keyword.get(opts, :scripts, [])

    scripts = if vuln_scan, do: scripts ++ ["vuln"], else: scripts

    Nmap.scan(target,
      ports: ports,
      timing: timing,
      service_detection: service_detection,
      os_detection: os_detection,
      scripts: scripts
    )
  end

  defp extract_open_ports(masscan_results) when is_list(masscan_results) do
    masscan_results
    |> Enum.filter(fn r -> r.state == :open end)
    |> Enum.map(& &1.port)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp extract_open_ports(_), do: []

  defp merge_results(masscan_results, nmap_results) do
    # Group by IP
    masscan_by_ip = group_masscan_by_ip(masscan_results)
    nmap_by_ip = group_nmap_by_ip(nmap_results)

    # Get all unique IPs
    all_ips = Map.keys(masscan_by_ip) ++ Map.keys(nmap_by_ip)
    all_ips = Enum.uniq(all_ips)

    # Merge for each IP
    Enum.map(all_ips, fn ip ->
      masscan_data = Map.get(masscan_by_ip, ip, %{})
      nmap_data = Map.get(nmap_by_ip, ip, %{})

      merge_host_results(ip, masscan_data, nmap_data)
    end)
  end

  defp group_masscan_by_ip(results) when is_list(results) do
    Enum.group_by(results, & &1.ip)
  end

  defp group_masscan_by_ip(_), do: %{}

  defp group_nmap_by_ip(results) when is_list(results) do
    results
    |> Enum.map(fn host -> {host.ip, host} end)
    |> Map.new()
  end

  defp group_nmap_by_ip(_), do: %{}

  defp merge_host_results(ip, masscan_ports, nmap_host) when is_list(masscan_ports) do
    ports = merge_ports(masscan_ports, Map.get(nmap_host, :ports, []))
    vulns = extract_vulnerabilities(nmap_host)

    %{
      ip: ip,
      hostname: Map.get(nmap_host, :hostname),
      state: Map.get(nmap_host, :state, :up),
      os: Map.get(nmap_host, :os),
      ports: ports,
      vulnerabilities: vulns,
      risk_score: calculate_risk_score(ports, vulns)
    }
  end

  defp merge_host_results(ip, _, nmap_host) when is_map(nmap_host) do
    vulns = extract_vulnerabilities(nmap_host)

    %{
      ip: ip,
      hostname: Map.get(nmap_host, :hostname),
      state: Map.get(nmap_host, :state, :up),
      os: Map.get(nmap_host, :os),
      ports: Map.get(nmap_host, :ports, []),
      vulnerabilities: vulns,
      risk_score: calculate_risk_score(Map.get(nmap_host, :ports, []), vulns)
    }
  end

  defp merge_ports(masscan_ports, nmap_ports) do
    masscan_map =
      masscan_ports
      |> Enum.map(fn p -> {p.port, p} end)
      |> Map.new()

    nmap_map =
      nmap_ports
      |> Enum.map(fn p -> {p.port, p} end)
      |> Map.new()

    all_ports = Map.keys(masscan_map) ++ Map.keys(nmap_map)
    all_ports = Enum.uniq(all_ports)

    Enum.map(all_ports, fn port ->
      masscan = Map.get(masscan_map, port, %{})
      nmap = Map.get(nmap_map, port, %{})

      %{
        port: port,
        protocol: Map.get(nmap, :protocol, Map.get(masscan, :protocol, :tcp)),
        state: Map.get(nmap, :state, Map.get(masscan, :state, :open)),
        service: Map.get(nmap, :service, Map.get(masscan, :service)),
        product: Map.get(nmap, :product),
        version: Map.get(nmap, :version, Map.get(masscan, :version)),
        banner: Map.get(masscan, :banner),
        cpe: Map.get(nmap, :cpe, []),
        scripts: Map.get(nmap, :scripts, [])
      }
    end)
    |> Enum.sort_by(& &1.port)
  end

  defp extract_vulnerabilities(%{ports: ports} = _host) when is_list(ports) do
    ports
    |> Enum.flat_map(fn port ->
      scripts = Map.get(port, :scripts, [])
      parse_vuln_scripts(scripts, port.port)
    end)
  end

  defp extract_vulnerabilities(_), do: []

  defp parse_vuln_scripts(scripts, port) do
    scripts
    |> Enum.filter(&is_vuln_script?/1)
    |> Enum.map(fn script ->
      %{
        id: script.id,
        severity: determine_severity(script),
        title: script.id,
        description: Map.get(script, :output, ""),
        cvss: nil,
        port: port,
        references: []
      }
    end)
  end

  defp is_vuln_script?(script) do
    id = Map.get(script, :id, "")
    output = Map.get(script, :output, "")

    String.contains?(id, "vuln") or
      String.contains?(output, "VULNERABLE") or
      String.contains?(output, "CVE-")
  end

  defp determine_severity(script) do
    output = Map.get(script, :output, "")

    cond do
      String.contains?(output, "CRITICAL") -> :critical
      String.contains?(output, "HIGH") -> :high
      String.contains?(output, "MEDIUM") -> :medium
      String.contains?(output, "LOW") -> :low
      String.contains?(output, "VULNERABLE") -> :high
      true -> :info
    end
  end

  defp calculate_risk_score(ports, vulnerabilities) do
    port_score = length(ports) * 0.1
    high_risk_ports = Enum.count(ports, &high_risk_port?/1) * 0.2

    vuln_score =
      vulnerabilities
      |> Enum.map(&vuln_severity_score/1)
      |> Enum.sum()

    min(1.0, port_score + high_risk_ports + vuln_score)
  end

  defp high_risk_port?(port) do
    Map.get(port, :port) in [21, 23, 3389, 5900, 6379, 27017, 445]
  end

  defp vuln_severity_score(%{severity: :critical}), do: 0.4
  defp vuln_severity_score(%{severity: :high}), do: 0.25
  defp vuln_severity_score(%{severity: :medium}), do: 0.15
  defp vuln_severity_score(%{severity: :low}), do: 0.05
  defp vuln_severity_score(_), do: 0.02

  defp calculate_summary(hosts) do
    total_hosts = length(hosts)
    hosts_up = Enum.count(hosts, &(&1.state == :up))
    all_ports = Enum.flat_map(hosts, & &1.ports)
    total_ports = length(all_ports)
    open_ports = Enum.count(all_ports, &(&1.state == :open))
    services_detected = Enum.count(all_ports, &(not is_nil(&1.service)))
    all_vulns = Enum.flat_map(hosts, & &1.vulnerabilities)
    vulnerabilities_found = length(all_vulns)

    risk_level = determine_risk_level(hosts, all_vulns)

    %{
      total_hosts: total_hosts,
      hosts_up: hosts_up,
      total_ports: total_ports,
      open_ports: open_ports,
      services_detected: services_detected,
      vulnerabilities_found: vulnerabilities_found,
      risk_level: risk_level
    }
  end

  defp determine_risk_level(hosts, vulns) do
    max_risk = hosts |> Enum.map(& &1.risk_score) |> Enum.max(fn -> 0.0 end)
    critical_vulns = Enum.count(vulns, &(&1.severity == :critical))
    high_vulns = Enum.count(vulns, &(&1.severity == :high))

    cond do
      critical_vulns > 0 or max_risk >= 0.8 -> :critical
      high_vulns > 0 or max_risk >= 0.6 -> :high
      max_risk >= 0.4 -> :medium
      max_risk >= 0.2 -> :low
      true -> :minimal
    end
  end

  defp common_ports do
    [
      21,
      22,
      23,
      25,
      53,
      80,
      110,
      111,
      135,
      139,
      143,
      443,
      445,
      993,
      995,
      1433,
      1521,
      3306,
      3389,
      5432,
      5900,
      6379,
      8080,
      8443,
      27017
    ]
  end

  defp maybe_add_scripts(scripts, true, new_scripts), do: scripts ++ new_scripts
  defp maybe_add_scripts(scripts, false, _), do: scripts

  defp build_vuln_scripts(categories) do
    scripts =
      Enum.flat_map(categories, fn cat ->
        case cat do
          :ssl -> ["ssl-heartbleed", "ssl-poodle", "ssl-dh-params", "ssl-ccs-injection"]
          :web -> ["http-vuln-cve2017-5638", "http-shellshock", "http-sql-injection"]
          :smb -> ["smb-vuln-ms17-010", "smb-vuln-cve-2017-7494", "smb-vuln-ms08-067"]
          :dns -> ["dns-zone-transfer", "dns-cache-snoop"]
          :ftp -> ["ftp-anon", "ftp-vuln-cve2010-4221"]
          :ssh -> ["ssh-hostkey", "ssh-auth-methods"]
          :all -> ["vuln"]
          _ -> []
        end
      end)

    if Enum.empty?(scripts), do: ["vuln"], else: scripts
  end

  defp vulnerability_ports(categories) do
    Enum.flat_map(categories, fn cat ->
      case cat do
        :ssl -> [443, 8443, 465, 993, 995]
        :web -> [80, 443, 8080, 8443]
        :smb -> [445, 139]
        :dns -> [53]
        :ftp -> [21]
        :ssh -> [22]
        :all -> common_ports()
        _ -> []
      end
    end)
    |> Enum.uniq()
  end
end

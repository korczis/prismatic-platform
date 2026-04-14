# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Discovery.ActiveScanner do
  @moduledoc """
  Active network scanning and enumeration module.

  Implements controlled active reconnaissance techniques including
  port scanning, vulnerability detection, and security analysis.

  ## Scanning Techniques

  1. **Port Scanning** - TCP/UDP port discovery
  2. **Service Probing** - Application layer scanning
  3. **Vulnerability Detection** - Version-based vulnerability mapping
  4. **Security Header Analysis** - HTTP security configuration
  """

  require Logger

  @common_tcp_ports [
    # FTP
    21,
    # SSH
    22,
    # Telnet
    23,
    # SMTP
    25,
    # DNS
    53,
    # HTTP
    80,
    # POP3
    110,
    # RPC
    111,
    # MSRPC
    135,
    # NetBIOS
    139,
    # IMAP
    143,
    # HTTPS
    443,
    # SMB
    445,
    # IMAPS
    993,
    # POP3S
    995,
    # MSSQL
    1433,
    # PPTP
    1723,
    # MySQL
    3306,
    # RDP
    3389,
    # PostgreSQL
    5432,
    # VNC
    5900,
    # Redis
    6379,
    # HTTP Alt
    8080,
    # HTTPS Alt
    8443,
    # MongoDB
    27_017
  ]

  # Reserved for UDP scanning - defined for future use
  @common_udp_ports_reserved [
    # DNS
    53,
    # DHCP
    67,
    # TFTP
    69,
    # NTP
    123,
    # SNMP
    161,
    # IPSec
    500,
    # Syslog
    514,
    # UPnP
    1900,
    # mDNS
    5353
  ]

  # Compile-time check to suppress unused warning while preserving documentation
  _ = @common_udp_ports_reserved

  @vulnerability_db %{
    "Apache/2.2" => ["CVE-2017-15715", "CVE-2017-9798"],
    "nginx/1.0" => ["CVE-2013-4547", "CVE-2016-1247"],
    "OpenSSH_5" => ["CVE-2016-0777", "CVE-2015-5600"],
    "MySQL/5.1" => ["CVE-2012-2122", "CVE-2016-6662"],
    "PHP/5" => ["CVE-2015-8351", "CVE-2016-5773"]
  }

  @type port_info :: %{
          port: non_neg_integer(),
          state: :open | :closed | :filtered,
          protocol: :tcp | :udp,
          service: String.t() | nil,
          version: String.t() | nil,
          banner: String.t() | nil
        }

  @type scan_result :: %{
          host: String.t(),
          ip_address: String.t() | nil,
          ports: [port_info()],
          os_fingerprint: String.t() | nil,
          scan_time: DateTime.t(),
          scan_type: atom()
        }

  @type vulnerability :: %{
          cve: String.t(),
          severity: :critical | :high | :medium | :low,
          description: String.t(),
          affected_service: String.t(),
          port: non_neg_integer()
        }

  @doc """
  Scan ports on target hosts.

  ## Options
    * `:ports` - Specific ports to scan (default: common ports)
    * `:scan_type` - :tcp | :udp | :both (default: :tcp)
    * `:timeout` - Connection timeout in ms (default: 1000)
    * `:stealth` - Use SYN scanning if true (default: false)
  """
  @spec scan_ports([String.t()] | String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def scan_ports(hosts, opts \\ [])

  def scan_ports(hosts, opts) when is_list(hosts) do
    ports = Keyword.get(opts, :ports, @common_tcp_ports)
    scan_type = Keyword.get(opts, :scan_type, :tcp)
    timeout = Keyword.get(opts, :timeout, 1000)

    results =
      hosts
      |> Task.async_stream(
        fn host -> {host, scan_host_ports(host, ports, scan_type, timeout)} end,
        max_concurrency: 5,
        timeout: to_timeout(minute: 1)
      )
      |> Enum.map(fn
        {:ok, {host, result}} -> {host, result}
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    {:ok, results}
  end

  def scan_ports(host, opts) when is_binary(host) do
    scan_ports([host], opts)
  end

  @doc """
  Analyze security headers of web services.
  """
  @spec analyze_security_headers([String.t()] | String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_security_headers(hosts, opts \\ [])

  def analyze_security_headers(hosts, opts) when is_list(hosts) do
    results =
      hosts
      |> Task.async_stream(
        fn host -> {host, check_host_security_headers(host, opts)} end,
        max_concurrency: 10,
        timeout: to_timeout(second: 10)
      )
      |> Enum.map(fn
        {:ok, {host, headers}} -> {host, headers}
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    {:ok, results}
  end

  def analyze_security_headers(host, opts) when is_binary(host) do
    analyze_security_headers([host], opts)
  end

  @doc """
  Detect vulnerabilities based on service versions.
  """
  @spec detect_vulnerabilities([String.t()] | String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def detect_vulnerabilities(hosts, opts \\ [])

  def detect_vulnerabilities(hosts, opts) when is_list(hosts) do
    scan_depth = Keyword.get(opts, :depth, :standard)

    vulnerabilities =
      hosts
      |> Task.async_stream(
        fn host -> {host, scan_host_vulnerabilities(host, scan_depth)} end,
        max_concurrency: 5,
        timeout: to_timeout(second: 30)
      )
      |> Enum.map(fn
        {:ok, {host, vulns}} -> {host, vulns}
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    {:ok, vulnerabilities}
  end

  def detect_vulnerabilities(host, opts) when is_binary(host) do
    detect_vulnerabilities([host], opts)
  end

  @doc """
  Perform OS fingerprinting on target hosts.
  """
  @spec fingerprint_os([String.t()] | String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def fingerprint_os(hosts, opts \\ [])

  def fingerprint_os(hosts, opts) when is_list(hosts) do
    results =
      hosts
      |> Task.async_stream(
        fn host -> {host, detect_os(host, opts)} end,
        max_concurrency: 5,
        timeout: to_timeout(second: 10)
      )
      |> Enum.map(fn
        {:ok, {host, os}} -> {host, os}
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    {:ok, results}
  end

  def fingerprint_os(host, opts) when is_binary(host) do
    fingerprint_os([host], opts)
  end

  # Private Functions - Port Scanning

  defp scan_host_ports(host, ports, scan_type, timeout) do
    open_ports =
      case scan_type do
        :tcp ->
          scan_tcp_ports(host, ports, timeout)

        :udp ->
          scan_udp_ports(host, ports, timeout)

        :both ->
          tcp_ports = scan_tcp_ports(host, ports, timeout)
          udp_ports = scan_udp_ports(host, ports, timeout)
          tcp_ports ++ udp_ports
      end

    %{
      host: host,
      ip_address: resolve_host(host),
      ports: open_ports,
      scan_time: DateTime.utc_now() |> DateTime.truncate(:second),
      scan_type: scan_type
    }
  end

  defp scan_tcp_ports(host, ports, timeout) do
    ports
    |> Task.async_stream(
      fn port -> check_tcp_port(host, port, timeout) end,
      max_concurrency: 50,
      timeout: timeout + 1000
    )
    |> Enum.flat_map(fn
      {:ok, {:open, port_info}} -> [port_info]
      _ -> []
    end)
  end

  defp scan_udp_ports(host, ports, timeout) do
    ports
    |> Task.async_stream(
      fn port -> check_udp_port(host, port, timeout) end,
      max_concurrency: 20,
      timeout: timeout + 1000
    )
    |> Enum.flat_map(fn
      {:ok, {:open, port_info}} -> [port_info]
      _ -> []
    end)
  end

  defp check_tcp_port(host, port, timeout) do
    host_charlist = String.to_charlist(host)

    case :gen_tcp.connect(host_charlist, port, [:binary, active: false], timeout) do
      {:ok, socket} ->
        # Try to grab banner
        banner =
          case :gen_tcp.recv(socket, 0, 500) do
            {:ok, data} -> String.trim(data)
            _ -> nil
          end

        :gen_tcp.close(socket)

        port_info = %{
          port: port,
          state: :open,
          protocol: :tcp,
          service: identify_service(port, :tcp, banner),
          version: extract_version(banner),
          banner: banner
        }

        {:open, port_info}

      {:error, :econnrefused} ->
        {:closed, %{port: port, state: :closed, protocol: :tcp}}

      {:error, :timeout} ->
        {:filtered, %{port: port, state: :filtered, protocol: :tcp}}

      _ ->
        {:unknown, %{port: port, state: :unknown, protocol: :tcp}}
    end
  end

  defp check_udp_port(host, port, timeout) do
    host_charlist = String.to_charlist(host)

    case :gen_udp.open(0, [:binary, active: false]) do
      {:ok, socket} ->
        # Send UDP probe
        probe = get_udp_probe(port)
        :gen_udp.send(socket, host_charlist, port, probe)

        # Wait for response
        result =
          case :gen_udp.recv(socket, 0, timeout) do
            {:ok, {_addr, _port, data}} ->
              {:open,
               %{
                 port: port,
                 state: :open,
                 protocol: :udp,
                 service: identify_service(port, :udp, data),
                 version: nil,
                 banner: data
               }}

            {:error, :timeout} ->
              # No response might mean open (UDP is connectionless)
              {:open_filtered,
               %{
                 port: port,
                 state: :open_filtered,
                 protocol: :udp,
                 service: identify_service(port, :udp, nil),
                 version: nil,
                 banner: nil
               }}

            _ ->
              {:closed, %{port: port, state: :closed, protocol: :udp}}
          end

        :gen_udp.close(socket)
        result

      _ ->
        {:error, %{port: port, state: :error, protocol: :udp}}
    end
  end

  defp get_udp_probe(port) do
    case port do
      # DNS query
      53 -> <<0x00, 0x00, 0x01, 0x00, 0x00, 0x01>>
      # NTP request
      123 -> <<0x1B, 0x00, 0x00, 0x00>>
      # SNMP get-request
      161 -> <<0x30, 0x26>>
      # Generic probe
      _ -> <<0x00>>
    end
  end

  defp identify_service(port, protocol, banner) do
    # Port-based identification
    service =
      case {port, protocol} do
        {21, :tcp} -> "FTP"
        {22, :tcp} -> "SSH"
        {23, :tcp} -> "Telnet"
        {25, :tcp} -> "SMTP"
        {53, _} -> "DNS"
        {80, :tcp} -> "HTTP"
        {110, :tcp} -> "POP3"
        {143, :tcp} -> "IMAP"
        {443, :tcp} -> "HTTPS"
        {445, :tcp} -> "SMB"
        {1433, :tcp} -> "MSSQL"
        {3306, :tcp} -> "MySQL"
        {3389, :tcp} -> "RDP"
        {5432, :tcp} -> "PostgreSQL"
        {6379, :tcp} -> "Redis"
        {8080, :tcp} -> "HTTP-Proxy"
        {8443, :tcp} -> "HTTPS-Alt"
        {27_017, :tcp} -> "MongoDB"
        _ -> "Unknown"
      end

    # Refine with banner if available
    refine_service_with_banner(service, banner)
  end

  defp refine_service_with_banner(service, nil), do: service

  defp refine_service_with_banner(service, banner) when is_binary(banner) do
    cond do
      String.contains?(banner, "SSH") -> "SSH"
      String.contains?(banner, "HTTP") -> "HTTP"
      String.contains?(banner, "FTP") -> "FTP"
      String.contains?(banner, "SMTP") -> "SMTP"
      String.contains?(banner, "MySQL") -> "MySQL"
      String.contains?(banner, "PostgreSQL") -> "PostgreSQL"
      true -> service
    end
  end

  defp refine_service_with_banner(service, _), do: service

  defp extract_version(nil), do: nil

  defp extract_version(banner) when is_binary(banner) do
    # Try to extract version from banner
    cond do
      match = Regex.run(~r/SSH-[\d.]+-(.+)/, banner) ->
        List.last(match)

      match = Regex.run(~r/Server: [\w\/]+([\d.]+)/, banner) ->
        List.last(match)

      match = Regex.run(~r/([\d.]+)/, banner) ->
        List.last(match)

      true ->
        nil
    end
  end

  defp extract_version(_), do: nil

  # Private Functions - Security Analysis

  defp check_host_security_headers(host, _opts) do
    protocols = ["https", "http"]

    headers =
      Enum.find_value(protocols, fn protocol ->
        case fetch_headers("#{protocol}://#{host}") do
          {:ok, hdrs} -> hdrs
          _ -> nil
        end
      end) || %{}

    analyze_headers(headers)
  end

  defp fetch_headers(url) do
    uri = URI.parse(url)
    host = uri.host || ""
    port = uri.port || if uri.scheme == "https", do: 443, else: 80
    use_ssl = uri.scheme == "https"

    with {:ok, socket} <- establish_connection(host, port, use_ssl),
         :ok <- send_request(socket, host, use_ssl),
         {:ok, response} <- receive_response(socket, use_ssl) do
      close_connection(socket, use_ssl)
      headers = parse_response_headers(response)
      {:ok, headers}
    else
      _ -> {:error, :connection_failed}
    end
  end

  defp establish_connection(host, port, true) do
    :ssl.connect(String.to_charlist(host), port, [:binary, active: false], 5000)
  end

  defp establish_connection(host, port, false) do
    :gen_tcp.connect(String.to_charlist(host), port, [:binary, active: false], 5000)
  end

  defp send_request(socket, host, use_ssl) do
    request = "GET / HTTP/1.1\r\nHost: #{host}\r\nConnection: close\r\n\r\n"

    if use_ssl do
      :ssl.send(socket, request)
    else
      :gen_tcp.send(socket, request)
    end
  end

  defp receive_response(socket, use_ssl) do
    if use_ssl do
      :ssl.recv(socket, 0, 5000)
    else
      :gen_tcp.recv(socket, 0, 5000)
    end
  end

  defp close_connection(socket, use_ssl) do
    if use_ssl do
      :ssl.close(socket)
    else
      :gen_tcp.close(socket)
    end
  end

  defp parse_response_headers(response) when is_binary(response) do
    [header_section | _] = String.split(response, "\r\n\r\n", parts: 2)

    header_section
    |> String.split("\r\n")
    # Skip status line
    |> Enum.drop(1)
    |> Enum.map(fn line ->
      case String.split(line, ": ", parts: 2) do
        [key, value] -> {String.downcase(key), value}
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Map.new()
  end

  defp parse_response_headers(_), do: %{}

  defp analyze_headers(headers) do
    security_headers = [
      "strict-transport-security",
      "content-security-policy",
      "x-frame-options",
      "x-content-type-options",
      "x-xss-protection",
      "referrer-policy",
      "permissions-policy"
    ]

    present =
      security_headers
      |> Enum.filter(&Map.has_key?(headers, &1))

    missing = security_headers -- present

    %{
      present: present,
      missing: missing,
      headers: Map.take(headers, security_headers),
      score: calculate_security_score(present, missing),
      recommendations: generate_recommendations(missing)
    }
  end

  defp calculate_security_score(present, missing) do
    total = length(present) + length(missing)

    if total == 0 do
      0
    else
      (length(present) / total * 100) |> round()
    end
  end

  defp generate_recommendations(missing) do
    missing
    |> Enum.map(fn header ->
      case header do
        "strict-transport-security" ->
          "Add HSTS header to enforce HTTPS"

        "content-security-policy" ->
          "Implement CSP to prevent XSS attacks"

        "x-frame-options" ->
          "Set X-Frame-Options to prevent clickjacking"

        "x-content-type-options" ->
          "Add X-Content-Type-Options: nosniff"

        "x-xss-protection" ->
          "Enable XSS protection filter"

        "referrer-policy" ->
          "Configure Referrer-Policy for privacy"

        "permissions-policy" ->
          "Define Permissions-Policy for API access"

        _ ->
          "Review security header: #{header}"
      end
    end)
  end

  # Private Functions - Vulnerability Detection

  defp scan_host_vulnerabilities(host, _depth) do
    # First, get services and versions
    {:ok, port_results} = scan_ports(host, ports: @common_tcp_ports[0..10])

    vulnerabilities =
      port_results
      |> Map.get(host, %{})
      |> Map.get(:ports, [])
      |> Enum.flat_map(fn port_info ->
        check_service_vulnerabilities(port_info)
      end)

    vulnerabilities
  end

  defp check_service_vulnerabilities(port_info) do
    service = port_info.service || ""
    version = port_info.version || ""
    banner = port_info.banner || ""

    # Check against vulnerability database
    @vulnerability_db
    |> Enum.flat_map(fn {pattern, cves} ->
      if String.contains?(banner, pattern) or String.contains?("#{service}/#{version}", pattern) do
        Enum.map(cves, fn cve ->
          %{
            cve: cve,
            severity: determine_severity(cve),
            description: "Vulnerable #{service} version detected",
            affected_service: service,
            port: port_info.port
          }
        end)
      else
        []
      end
    end)
  end

  defp determine_severity(cve) do
    # In production, lookup actual CVE severity
    cond do
      String.contains?(cve, "2017") -> :high
      String.contains?(cve, "2016") -> :medium
      String.contains?(cve, "2015") -> :low
      true -> :medium
    end
  end

  # Private Functions - OS Detection

  defp detect_os(host, _opts) do
    # Simplified OS fingerprinting based on open ports and services
    {:ok, scan_result} = scan_ports(host, ports: [22, 135, 445, 3389])

    open_ports =
      scan_result
      |> Map.get(host, %{})
      |> Map.get(:ports, [])
      |> Enum.map(& &1.port)

    os_guess =
      cond do
        3389 in open_ports -> "Windows (RDP enabled)"
        445 in open_ports and 135 in open_ports -> "Windows"
        22 in open_ports and 445 not in open_ports -> "Linux/Unix"
        22 in open_ports -> "Linux/Unix or macOS"
        true -> "Unknown"
      end

    %{
      os: os_guess,
      confidence: calculate_os_confidence(open_ports),
      open_ports: open_ports
    }
  end

  defp calculate_os_confidence(open_ports) do
    case length(open_ports) do
      0 -> 0.0
      1 -> 0.3
      2 -> 0.6
      3 -> 0.8
      _ -> 0.9
    end
  end

  defp resolve_host(host) do
    case :inet.gethostbyname(String.to_charlist(host)) do
      {:ok, {:hostent, _, _, _, _, [ip | _]}} ->
        ip |> Tuple.to_list() |> Enum.join(".")

      _ ->
        nil
    end
  end
end

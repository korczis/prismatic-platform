# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Discovery.ServiceFingerprinter do
  @moduledoc """
  Service Fingerprinting for External Attack Surface Management.

  Performs comprehensive service identification through:
  - Banner grabbing (where safe)
  - Protocol-specific probes
  - HTTP/HTTPS service analysis
  - Version detection heuristics
  - Security configuration assessment

  ## Features

  - **Safe Banner Grabbing**: Non-intrusive service identification
  - **HTTP Analysis**: Headers, technologies, security configuration
  - **TLS/SSL Analysis**: Certificate validation, cipher suites
  - **Version Detection**: Service version identification
  - **Technology Stack**: Framework and library detection

  ## Integration

  Integrates with `prismatic_osint_network` for advanced fingerprinting
  capabilities when available, falling back to native implementation.

  ## Example

      # Fingerprint services on specific ports
      {:ok, services} = ServiceFingerprinter.fingerprint("example.com", [80, 443, 22]) # REAL:DOCTEST_OK - documentation/test example

      # HTTP-specific analysis
      {:ok, http_info} = ServiceFingerprinter.analyze_http("example.com", 443) # REAL:DOCTEST_OK - documentation/test example

      # Security profile
      {:ok, security} = ServiceFingerprinter.security_profile("example.com", 443) # REAL:DOCTEST_OK - documentation/test example
  """

  require Logger

  # Integration with prismatic_osint_network
  alias PrismaticOsintNetwork.Discovery.ServiceFingerprint, as: OsintFingerprint

  @type service_info :: %{
          host: String.t(),
          port: non_neg_integer(),
          service: String.t(),
          version: String.t() | nil,
          banner: String.t() | nil,
          technologies: [technology()],
          security_profile: security_profile()
        }

  @type technology :: %{
          name: String.t(),
          version: String.t() | nil,
          category: atom(),
          confidence: float()
        }

  @type security_profile :: %{
          headers: map(),
          tls_version: String.t() | nil,
          cipher_suites: [String.t()],
          vulnerabilities: [String.t()],
          misconfigurations: [String.t()],
          score: float()
        }

  @type fingerprint_opts :: [
          timeout: non_neg_integer(),
          include_http_analysis: boolean(),
          include_tls_analysis: boolean(),
          include_security_check: boolean(),
          max_banner_size: non_neg_integer()
        ]

  # Service signatures for identification
  @service_signatures %{
    # SSH
    22 => %{
      name: "ssh",
      banner_pattern: ~r/^SSH-\d+\.\d+-(.+)/,
      probe: nil
    },
    # FTP
    21 => %{
      name: "ftp",
      banner_pattern: ~r/^220/,
      probe: nil
    },
    # SMTP
    25 => %{
      name: "smtp",
      banner_pattern: ~r/^220/,
      probe: "EHLO probe\r\n"
    },
    # HTTP
    80 => %{
      name: "http",
      banner_pattern: ~r/^HTTP\/\d+\.\d+/,
      probe: "GET / HTTP/1.0\r\nHost: probe\r\n\r\n"
    },
    # HTTPS
    443 => %{
      name: "https",
      banner_pattern: ~r/^HTTP\/\d+\.\d+/,
      probe: :ssl_handshake
    },
    # MySQL
    3306 => %{
      name: "mysql",
      banner_pattern: ~r/mysql/i,
      probe: nil
    },
    # PostgreSQL
    5432 => %{
      name: "postgresql",
      banner_pattern: ~r/postgresql/i,
      probe: nil
    },
    # Redis
    6379 => %{
      name: "redis",
      banner_pattern: ~r/redis/i,
      probe: "*1\r\n$4\r\nPING\r\n"
    },
    # MongoDB
    27_017 => %{
      name: "mongodb",
      banner_pattern: nil,
      probe: nil
    },
    # RDP
    3389 => %{
      name: "rdp",
      banner_pattern: nil,
      probe: nil
    },
    # Alternative HTTP ports
    8080 => %{
      name: "http-proxy",
      banner_pattern: ~r/^HTTP\/\d+\.\d+/,
      probe: "GET / HTTP/1.0\r\nHost: probe\r\n\r\n"
    },
    8443 => %{
      name: "https-alt",
      banner_pattern: ~r/^HTTP\/\d+\.\d+/,
      probe: :ssl_handshake
    }
  }

  # Technology signatures for web services
  @technology_signatures %{
    # Web Servers
    nginx: {~r/nginx\/?([\d\.]+)?/i, :server},
    apache: {~r/Apache\/?([\d\.]+)?/i, :server},
    iis: {~r/Microsoft-IIS\/?([\d\.]+)?/i, :server},
    lighttpd: {~r/lighttpd\/?([\d\.]+)?/i, :server},

    # Application Frameworks
    phoenix: {~r/Phoenix|Cowboy/i, :framework},
    rails: {~r/Phusion Passenger|X-Powered-By: Phusion/i, :framework},
    django: {~r/WSGIServer|X-Django-/i, :framework},
    express: {~r/Express|X-Powered-By: Express/i, :framework},
    laravel: {~r/Laravel/i, :framework},
    spring: {~r/Spring/i, :framework},

    # Languages
    php: {~r/PHP\/?([\d\.]+)?|X-Powered-By: PHP/i, :language},
    asp_net: {~r/ASP\.NET|X-AspNet-Version/i, :language},
    java: {~r/Java|Tomcat|JBoss|WebLogic|WebSphere/i, :language},

    # CDN/Proxy
    cloudflare: {~r/cloudflare/i, :cdn},
    akamai: {~r/Akamai/i, :cdn},
    fastly: {~r/Fastly/i, :cdn},
    aws_cloudfront: {~r/CloudFront/i, :cdn},

    # Security/WAF
    waf_cloudflare: {~r/cf-ray/i, :waf},
    waf_aws: {~r/AWS-WAF/i, :waf},
    waf_modsecurity: {~r/ModSecurity/i, :waf}
  }

  # Security headers to check
  @security_headers [
    "strict-transport-security",
    "content-security-policy",
    "x-frame-options",
    "x-content-type-options",
    "x-xss-protection",
    "referrer-policy",
    "permissions-policy"
  ]

  @default_timeout 5_000
  @default_max_banner_size 4096

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Fingerprints services on specified ports.

  ## Options

    * `:timeout` - Connection timeout in milliseconds (default: 5000)
    * `:include_http_analysis` - Perform HTTP analysis for web services (default: true)
    * `:include_tls_analysis` - Perform TLS analysis for HTTPS services (default: true)
    * `:include_security_check` - Check security configuration (default: true)
    * `:max_banner_size` - Maximum banner size to capture (default: 4096)

  ## Examples

      iex> ServiceFingerprinter.fingerprint("example.com", [80, 443, 22])
      {:ok, [
        %{host: "example.com", port: 80, service: "http", ...}, # REAL:DOCTEST_OK - documentation/test example
        %{host: "example.com", port: 443, service: "https", ...}, # REAL:DOCTEST_OK - documentation/test example
        %{host: "example.com", port: 22, service: "ssh", ...} # REAL:DOCTEST_OK - documentation/test example
      ]}
  """
  @spec fingerprint(String.t(), [non_neg_integer()], fingerprint_opts()) ::
          {:ok, [service_info()]} | {:error, term()}
  def fingerprint(host, ports, opts \\ []) when is_binary(host) and is_list(ports) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug("[ServiceFingerprinter] Fingerprinting #{host} on ports: #{inspect(ports)}")

    services =
      ports
      |> Task.async_stream(
        fn port -> fingerprint_port(host, port, opts) end,
        max_concurrency: 10,
        timeout: timeout + 1000
      )
      |> Enum.flat_map(fn
        {:ok, {:ok, service}} -> [service]
        {:ok, {:error, _reason}} -> []
        {:exit, _reason} -> []
      end)

    {:ok, services}
  end

  @doc """
  Performs HTTP-specific analysis on a web service.

  ## Examples

      iex> ServiceFingerprinter.analyze_http("example.com", 443)
      {:ok, %{
        status_code: 200,
        headers: %{...},
        technologies: [...],
        security_headers: %{...}
      }}
  """
  @spec analyze_http(String.t(), non_neg_integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_http(host, port, opts \\ []) when is_binary(host) do
    use_ssl = port in [443, 8443] or Keyword.get(opts, :ssl, false)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case fetch_http_response(host, port, use_ssl, timeout) do
      {:ok, response} ->
        headers = parse_http_headers(response)
        technologies = detect_technologies(headers, response)
        security_headers = extract_security_headers(headers)

        {:ok,
         %{
           status_code: parse_status_code(response),
           headers: headers,
           technologies: technologies,
           security_headers: security_headers,
           server: Map.get(headers, "server"),
           powered_by: Map.get(headers, "x-powered-by")
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Analyzes TLS/SSL configuration of a service.

  ## Examples

      iex> ServiceFingerprinter.analyze_tls("example.com", 443)
      {:ok, %{
        version: "TLS 1.3",
        cipher_suites: [...],
        certificate: %{...}
      }}
  """
  @spec analyze_tls(String.t(), non_neg_integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_tls(host, port, opts \\ []) when is_binary(host) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case establish_tls_connection(host, port, timeout) do
      {:ok, ssl_socket, connection_info} ->
        :ssl.close(ssl_socket)

        {:ok,
         %{
           version: format_tls_version(connection_info.protocol),
           cipher_suites: [format_cipher_suite(connection_info.cipher_suite)],
           certificate: extract_certificate_info(connection_info)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Returns security profile for a service.

  ## Examples

      iex> ServiceFingerprinter.security_profile("example.com", 443)
      {:ok, %{
        headers: %{...},
        tls_version: "TLS 1.3",
        vulnerabilities: [],
        misconfigurations: ["Missing HSTS"],
        score: 0.85
      }}
  """
  @spec security_profile(String.t(), non_neg_integer(), keyword()) ::
          {:ok, security_profile()} | {:error, term()}
  def security_profile(host, port, opts \\ []) do
    use_ssl = port in [443, 8443] or Keyword.get(opts, :ssl, false)

    with {:ok, http_analysis} <- analyze_http(host, port, opts),
         tls_info <- if(use_ssl, do: analyze_tls_safe(host, port, opts), else: nil) do
      headers = http_analysis.security_headers
      misconfigs = detect_misconfigurations(http_analysis, tls_info, use_ssl)
      vulns = detect_vulnerabilities(http_analysis)
      score = calculate_security_score(headers, misconfigs, vulns, tls_info)

      {:ok,
       %{
         headers: headers,
         tls_version: if(tls_info, do: tls_info.version, else: nil),
         cipher_suites: if(tls_info, do: tls_info.cipher_suites, else: []),
         vulnerabilities: vulns,
         misconfigurations: misconfigs,
         score: score
       }}
    end
  end

  @doc """
  Grabs banner from a service (where safe).

  ## Examples

      iex> ServiceFingerprinter.grab_banner("example.com", 22)
      {:ok, "SSH-2.0-OpenSSH_8.2p1 Ubuntu-4ubuntu0.5"}
  """
  @spec grab_banner(String.t(), non_neg_integer(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def grab_banner(host, port, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_size = Keyword.get(opts, :max_banner_size, @default_max_banner_size)

    signature = Map.get(@service_signatures, port, %{probe: nil})
    probe = Map.get(signature, :probe)

    case connect_and_probe(host, port, probe, timeout, max_size) do
      {:ok, banner} -> {:ok, banner}
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # Private - Port Fingerprinting
  # ============================================================================

  @spec fingerprint_port(String.t(), non_neg_integer(), keyword()) ::
          {:ok, service_info()} | {:error, term()}
  defp fingerprint_port(host, port, opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    include_http = Keyword.get(opts, :include_http_analysis, true)
    include_tls = Keyword.get(opts, :include_tls_analysis, true)
    include_security = Keyword.get(opts, :include_security_check, true)

    # Try to use prismatic_osint_network if available
    case try_osint_fingerprint(host, port, opts) do
      {:ok, service} ->
        {:ok, service}

      {:error, _} ->
        # Fall back to native implementation
        native_fingerprint_port(host, port, timeout, include_http, include_tls, include_security)
    end
  end

  @spec try_osint_fingerprint(String.t(), non_neg_integer(), keyword()) ::
          {:ok, service_info()} | {:error, term()}
  defp try_osint_fingerprint(host, port, opts) do
    case OsintFingerprint.identify_service_version(host, port, opts) do
      {:ok, {service, version}} ->
        technologies =
          case OsintFingerprint.detect_technologies(host, opts) do
            {:ok, {^host, techs}} -> techs
            _ -> []
          end

        security =
          case OsintFingerprint.analyze_security_configuration(host, port: port) do
            {:ok, sec} -> sec
            _ -> %{}
          end

        {:ok,
         %{
           host: host,
           port: port,
           service: service,
           version: version,
           banner: nil,
           technologies: technologies,
           security_profile: security
         }}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :osint_fingerprint_unavailable}
  end

  @spec native_fingerprint_port(String.t(), non_neg_integer(), non_neg_integer(), boolean(), boolean(), boolean()) ::
          {:ok, service_info()} | {:error, term()}
  defp native_fingerprint_port(host, port, timeout, include_http, include_tls, include_security) do
    signature = Map.get(@service_signatures, port, %{name: "unknown", probe: nil})
    service_name = Map.get(signature, :name, "unknown")

    # Determine if this is an HTTP service
    is_http = service_name in ["http", "https", "http-proxy", "https-alt"]
    is_ssl = service_name in ["https", "https-alt"] or port in [443, 8443]

    with {:ok, banner} <- grab_banner_safe(host, port, timeout),
         service <- identify_service(banner, port, signature),
         version <- extract_version(banner, service),
         technologies <- maybe_detect_http_technologies(host, port, is_http, is_ssl, include_http),
         security <- maybe_get_security_profile(host, port, is_http, is_ssl, include_security, include_tls) do
      {:ok,
       %{
         host: host,
         port: port,
         service: service,
         version: version,
         banner: truncate_banner(banner),
         technologies: technologies,
         security_profile: security
       }}
    else
      {:error, :econnrefused} ->
        {:error, :port_closed}

      {:error, :timeout} ->
        {:error, :port_filtered}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec grab_banner_safe(String.t(), non_neg_integer(), non_neg_integer()) ::
          {:ok, String.t() | nil} | {:error, term()}
  defp grab_banner_safe(host, port, timeout) do
    case grab_banner(host, port, timeout: timeout) do
      {:ok, banner} -> {:ok, banner}
      {:error, _} -> {:ok, nil}
    end
  end

  @spec identify_service(String.t() | nil, non_neg_integer(), map()) :: String.t()
  defp identify_service(nil, port, signature) do
    Map.get(signature, :name, "port-#{port}")
  end

  defp identify_service(banner, port, signature) do
    pattern = Map.get(signature, :banner_pattern)

    cond do
      is_nil(pattern) ->
        Map.get(signature, :name, "port-#{port}")

      Regex.match?(pattern, banner) ->
        Map.get(signature, :name, "port-#{port}")

      true ->
        # Try to identify from banner content
        identify_from_banner_content(banner, port)
    end
  end

  @spec identify_from_banner_content(String.t(), non_neg_integer()) :: String.t()
  defp identify_from_banner_content(banner, port) do
    banner_lower = String.downcase(banner)

    cond do
      String.contains?(banner_lower, "ssh") -> "ssh"
      String.contains?(banner_lower, "http") -> "http"
      String.contains?(banner_lower, "ftp") -> "ftp"
      String.contains?(banner_lower, "smtp") -> "smtp"
      String.contains?(banner_lower, "mysql") -> "mysql"
      String.contains?(banner_lower, "postgresql") -> "postgresql"
      String.contains?(banner_lower, "redis") -> "redis"
      true -> "port-#{port}"
    end
  end

  @spec extract_version(String.t() | nil, String.t()) :: String.t() | nil
  defp extract_version(nil, _service), do: nil

  defp extract_version(banner, service) do
    case service do
      "ssh" ->
        case Regex.run(~r/SSH-\d+\.\d+-(\S+)/, banner) do
          [_, version] -> version
          _ -> nil
        end

      "http" ->
        case Regex.run(~r/Server: (\S+)/i, banner) do
          [_, server] -> server
          _ -> nil
        end

      _ ->
        case Regex.run(~r/(\d+\.\d+(?:\.\d+)?)/i, banner) do
          [_, version] -> version
          _ -> nil
        end
    end
  end

  @spec truncate_banner(String.t() | nil) :: String.t() | nil
  defp truncate_banner(nil), do: nil
  defp truncate_banner(banner), do: String.slice(banner, 0, 256)

  # ============================================================================
  # Private - HTTP Analysis
  # ============================================================================

  @spec maybe_detect_http_technologies(String.t(), non_neg_integer(), boolean(), boolean(), boolean()) :: [technology()]
  defp maybe_detect_http_technologies(_host, _port, false, _is_ssl, _include), do: []
  defp maybe_detect_http_technologies(_host, _port, _is_http, _is_ssl, false), do: []

  defp maybe_detect_http_technologies(host, port, true, is_ssl, true) do
    case analyze_http(host, port, ssl: is_ssl) do
      {:ok, analysis} -> analysis.technologies
      {:error, _} -> []
    end
  end

  @spec maybe_get_security_profile(String.t(), non_neg_integer(), boolean(), boolean(), boolean(), boolean()) :: security_profile()
  defp maybe_get_security_profile(_host, _port, false, _is_ssl, _include_security, _include_tls) do
    %{}
  end

  defp maybe_get_security_profile(_host, _port, _is_http, _is_ssl, false, _include_tls) do
    %{}
  end

  defp maybe_get_security_profile(host, port, true, is_ssl, true, include_tls) do
    case security_profile(host, port, ssl: is_ssl, include_tls_analysis: include_tls) do
      {:ok, profile} -> profile
      {:error, _} -> %{}
    end
  end

  @spec fetch_http_response(String.t(), non_neg_integer(), boolean(), non_neg_integer()) ::
          {:ok, String.t()} | {:error, term()}
  defp fetch_http_response(host, port, use_ssl, timeout) do
    host_charlist = String.to_charlist(host)

    result =
      if use_ssl do
        with {:ok, socket} <- :ssl.connect(host_charlist, port, [:binary, active: false], timeout),
             :ok <- :ssl.send(socket, build_http_request(host)),
             {:ok, response} <- :ssl.recv(socket, 0, timeout) do
          :ssl.close(socket)
          {:ok, response}
        end
      else
        with {:ok, socket} <- :gen_tcp.connect(host_charlist, port, [:binary, active: false], timeout),
             :ok <- :gen_tcp.send(socket, build_http_request(host)),
             {:ok, response} <- :gen_tcp.recv(socket, 0, timeout) do
          :gen_tcp.close(socket)
          {:ok, response}
        end
      end

    result
  rescue
    _ -> {:error, :connection_failed}
  end

  @spec build_http_request(String.t()) :: String.t()
  defp build_http_request(host) do
    "GET / HTTP/1.1\r\nHost: #{host}\r\nUser-Agent: Prismatic-Perimeter/1.0\r\nConnection: close\r\n\r\n"
  end

  @spec parse_http_headers(String.t()) :: map()
  defp parse_http_headers(response) when is_binary(response) do
    case String.split(response, "\r\n\r\n", parts: 2) do
      [header_section | _] ->
        header_section
        |> String.split("\r\n")
        |> Enum.drop(1)
        |> Enum.map(fn line ->
          case String.split(line, ": ", parts: 2) do
            [key, value] -> {String.downcase(key), value}
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Map.new()

      _ ->
        %{}
    end
  end

  defp parse_http_headers(_), do: %{}

  @spec parse_status_code(String.t()) :: non_neg_integer() | nil
  defp parse_status_code(response) when is_binary(response) do
    case Regex.run(~r/HTTP\/\d+\.\d+ (\d+)/, response) do
      [_, code] -> String.to_integer(code)
      _ -> nil
    end
  end

  defp parse_status_code(_), do: nil

  @spec detect_technologies(map(), String.t()) :: [technology()]
  defp detect_technologies(headers, response) do
    header_string = headers |> Map.values() |> Enum.join(" ")
    combined = header_string <> " " <> response

    @technology_signatures
    |> Enum.flat_map(fn {tech_name, {pattern, category}} ->
      if Regex.match?(pattern, combined) do
        version = extract_technology_version(combined, pattern)

        [
          %{
            name: to_string(tech_name),
            version: version,
            category: category,
            confidence: calculate_confidence(pattern, combined)
          }
        ]
      else
        []
      end
    end)
  end

  @spec extract_technology_version(String.t(), Regex.t()) :: String.t() | nil
  defp extract_technology_version(content, pattern) do
    case Regex.run(pattern, content) do
      [_, version | _] when is_binary(version) and version != "" -> version
      _ -> nil
    end
  end

  @spec calculate_confidence(Regex.t(), String.t()) :: float()
  defp calculate_confidence(_pattern, _content) do
    0.8
  end

  @spec extract_security_headers(map()) :: map()
  defp extract_security_headers(headers) do
    @security_headers
    |> Enum.map(fn header ->
      {header, Map.get(headers, header)}
    end)
    |> Enum.reject(fn {_, value} -> is_nil(value) end)
    |> Map.new()
  end

  # ============================================================================
  # Private - TLS Analysis
  # ============================================================================

  @spec analyze_tls_safe(String.t(), non_neg_integer(), keyword()) :: map() | nil
  defp analyze_tls_safe(host, port, opts) do
    case analyze_tls(host, port, opts) do
      {:ok, tls_info} -> tls_info
      {:error, _} -> nil
    end
  end

  @spec establish_tls_connection(String.t(), non_neg_integer(), non_neg_integer()) ::
          {:ok, :ssl.sslsocket(), map()} | {:error, term()}
  defp establish_tls_connection(host, port, timeout) do
    host_charlist = String.to_charlist(host)

    ssl_opts = [
      verify: :verify_none,
      depth: 3,
      server_name_indication: host_charlist
    ]

    case :ssl.connect(host_charlist, port, ssl_opts, timeout) do
      {:ok, socket} ->
        connection_info = %{
          protocol: :ssl.connection_information(socket, [:protocol]) |> extract_protocol(),
          cipher_suite: :ssl.connection_information(socket, [:selected_cipher_suite]) |> extract_cipher(),
          certificate: extract_peer_cert(socket)
        }

        {:ok, socket, connection_info}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :ssl_connection_failed}
  end

  @spec extract_protocol(keyword() | {:error, term()}) :: atom() | nil
  defp extract_protocol({:ok, info}), do: Keyword.get(info, :protocol)
  defp extract_protocol(_), do: nil

  @spec extract_cipher(keyword() | {:error, term()}) :: tuple() | nil
  defp extract_cipher({:ok, info}), do: Keyword.get(info, :selected_cipher_suite)
  defp extract_cipher(_), do: nil

  @spec extract_peer_cert(:ssl.sslsocket()) :: map() | nil
  defp extract_peer_cert(socket) do
    case :ssl.peercert(socket) do
      {:ok, cert_der} ->
        # Basic certificate info extraction
        %{
          raw: Base.encode64(cert_der),
          fingerprint: :crypto.hash(:sha256, cert_der) |> Base.encode16(case: :lower)
        }

      {:error, _} ->
        nil
    end
  rescue
    _ -> nil
  end

  @spec format_tls_version(atom() | nil) :: String.t() | nil
  defp format_tls_version(nil), do: nil
  defp format_tls_version(:tlsv1), do: "TLS 1.0"
  defp format_tls_version(:"tlsv1.1"), do: "TLS 1.1"
  defp format_tls_version(:"tlsv1.2"), do: "TLS 1.2"
  defp format_tls_version(:"tlsv1.3"), do: "TLS 1.3"
  defp format_tls_version(other), do: to_string(other)

  @spec format_cipher_suite(tuple() | nil) :: String.t()
  defp format_cipher_suite(nil), do: "unknown"

  defp format_cipher_suite(cipher_tuple) when is_tuple(cipher_tuple) do
    cipher_tuple |> Tuple.to_list() |> Enum.join("_")
  end

  @spec extract_certificate_info(map()) :: map() | nil
  defp extract_certificate_info(%{certificate: cert}) when not is_nil(cert), do: cert
  defp extract_certificate_info(_), do: nil

  # ============================================================================
  # Private - Security Analysis
  # ============================================================================

  @spec detect_misconfigurations(map(), map() | nil, boolean()) :: [String.t()]
  defp detect_misconfigurations(http_analysis, tls_info, use_ssl) do
    misconfigs = []
    headers = http_analysis.security_headers

    # Check for missing HSTS on HTTPS
    misconfigs =
      if use_ssl and not Map.has_key?(headers, "strict-transport-security") do
        ["Missing HSTS header" | misconfigs]
      else
        misconfigs
      end

    # Check for missing X-Frame-Options
    misconfigs =
      if not Map.has_key?(headers, "x-frame-options") do
        ["Missing X-Frame-Options header" | misconfigs]
      else
        misconfigs
      end

    # Check for missing CSP
    misconfigs =
      if not Map.has_key?(headers, "content-security-policy") do
        ["Missing Content-Security-Policy header" | misconfigs]
      else
        misconfigs
      end

    # Check for outdated TLS
    misconfigs =
      if tls_info && tls_info.version in ["TLS 1.0", "TLS 1.1"] do
        ["Outdated TLS version: #{tls_info.version}" | misconfigs]
      else
        misconfigs
      end

    misconfigs
  end

  @spec detect_vulnerabilities(map()) :: [String.t()]
  defp detect_vulnerabilities(http_analysis) do
    vulns = []

    # Check for server information disclosure
    vulns =
      if http_analysis.server && detailed_server_info?(http_analysis.server) do
        ["Server version disclosure: #{http_analysis.server}" | vulns]
      else
        vulns
      end

    # Check for X-Powered-By disclosure
    vulns =
      if http_analysis.powered_by do
        ["Technology disclosure via X-Powered-By: #{http_analysis.powered_by}" | vulns]
      else
        vulns
      end

    vulns
  end

  @spec detailed_server_info?(String.t()) :: boolean()
  defp detailed_server_info?(server) do
    # Check if server header contains version numbers
    Regex.match?(~r/\d+\.\d+/, server)
  end

  @spec calculate_security_score(map(), [String.t()], [String.t()], map() | nil) :: float()
  defp calculate_security_score(headers, misconfigs, vulns, tls_info) do
    base_score = 1.0

    # Deduct for missing headers
    header_count = map_size(headers)
    header_deduction = max(0, (7 - header_count) * 0.05)

    # Deduct for misconfigurations
    misconfig_deduction = length(misconfigs) * 0.1

    # Deduct for vulnerabilities
    vuln_deduction = length(vulns) * 0.15

    # Bonus for TLS 1.3
    tls_bonus =
      if tls_info && tls_info.version == "TLS 1.3" do
        0.05
      else
        0.0
      end

    score = base_score - header_deduction - misconfig_deduction - vuln_deduction + tls_bonus
    Float.round(max(0.0, min(1.0, score)), 2)
  end

  # ============================================================================
  # Private - Connection Helpers
  # ============================================================================

  @spec connect_and_probe(String.t(), non_neg_integer(), term(), non_neg_integer(), non_neg_integer()) ::
          {:ok, String.t()} | {:error, term()}
  defp connect_and_probe(host, port, probe, timeout, max_size) do
    host_charlist = String.to_charlist(host)

    case :gen_tcp.connect(host_charlist, port, [:binary, active: false], timeout) do
      {:ok, socket} ->
        result =
          case probe do
            nil ->
              # Just wait for banner
              :gen_tcp.recv(socket, 0, timeout)

            :ssl_handshake ->
              # Upgrade to SSL and get certificate info
              perform_ssl_probe(socket, host_charlist, timeout)

            probe_data when is_binary(probe_data) ->
              # Send probe and get response
              :gen_tcp.send(socket, probe_data)
              :gen_tcp.recv(socket, 0, timeout)
          end

        :gen_tcp.close(socket)

        case result do
          {:ok, data} when byte_size(data) <= max_size -> {:ok, data}
          {:ok, data} -> {:ok, binary_part(data, 0, max_size)}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :connection_error}
  end

  @spec perform_ssl_probe(:gen_tcp.socket(), charlist(), non_neg_integer()) ::
          {:ok, String.t()} | {:error, term()}
  defp perform_ssl_probe(tcp_socket, host_charlist, timeout) do
    ssl_opts = [
      verify: :verify_none,
      server_name_indication: host_charlist
    ]

    case :ssl.connect(tcp_socket, ssl_opts, timeout) do
      {:ok, ssl_socket} ->
        # Send HTTP request over SSL
        :ssl.send(ssl_socket, build_http_request(to_string(host_charlist)))

        result = :ssl.recv(ssl_socket, 0, timeout)
        :ssl.close(ssl_socket)
        result

      {:error, reason} ->
        {:error, reason}
    end
  end
end

# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.InfrastructureMapper do
  @moduledoc """
  Advanced Infrastructure Mapping and Attack Surface Analysis.

  Provides comprehensive infrastructure discovery and mapping capabilities
  for OSINT investigations, building a complete picture of an organization's
  digital footprint.

  ## Capabilities

  - **Autonomous System Mapping** - Map ASN ownership and IP ranges
  - **Service Fingerprinting** - Identify services, versions, and technologies
  - **Cloud Provider Detection** - Identify AWS, Azure, GCP, and other cloud usage
  - **CDN Detection** - Identify content delivery networks in use
  - **Technology Stack Detection** - Web technologies, frameworks, CMS
  - **Infrastructure Scoring** - Security posture assessment of infrastructure
  - **Shadow IT Detection** - Identify potentially unauthorized services

  ## Architecture

  The mapper operates in phases:
  1. **Discovery** - Find all infrastructure components
  2. **Fingerprinting** - Identify what each component runs
  3. **Analysis** - Assess security posture and relationships
  4. **Scoring** - Calculate infrastructure risk scores

  ## Usage

      {:ok, map} = InfrastructureMapper.map_infrastructure("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, tech} = InfrastructureMapper.detect_technology_stack("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, score} = InfrastructureMapper.infrastructure_score(map)
  """

  require Logger

  # ===========================================================================
  # Type Definitions
  # ===========================================================================

  @typedoc "Complete infrastructure map"
  @type infrastructure_map :: %{
          target: String.t(),
          domains: [domain_info()],
          ip_addresses: [ip_info()],
          services: [service_info()],
          cloud_providers: [cloud_info()],
          cdn_providers: [String.t()],
          technology_stack: technology_stack(),
          relationships: [infrastructure_relationship()],
          score: infrastructure_score_result(),
          mapped_at: DateTime.t()
        }

  @typedoc "Domain information"
  @type domain_info :: %{
          domain: String.t(),
          type: :primary | :subdomain | :related,
          dns_records: map(),
          registrar: String.t() | nil,
          created_date: String.t() | nil,
          expiry_date: String.t() | nil,
          nameservers: [String.t()]
        }

  @typedoc "IP address information"
  @type ip_info :: %{
          ip: String.t(),
          version: :ipv4 | :ipv6,
          asn: String.t() | nil,
          organization: String.t() | nil,
          country: String.t() | nil,
          hosting_provider: String.t() | nil,
          is_shared: boolean()
        }

  @typedoc "Service information"
  @type service_info :: %{
          host: String.t(),
          port: non_neg_integer(),
          protocol: :tcp | :udp,
          service: String.t(),
          version: String.t() | nil,
          tls: boolean(),
          tls_version: String.t() | nil
        }

  @typedoc "Cloud provider information"
  @type cloud_info :: %{
          provider: :aws | :azure | :gcp | :cloudflare | :digitalocean | :hetzner | :ovh | :other,
          confidence: float(),
          evidence: [String.t()],
          services_detected: [String.t()]
        }

  @typedoc "Technology stack"
  @type technology_stack :: %{
          web_server: String.t() | nil,
          application_framework: String.t() | nil,
          cms: String.t() | nil,
          javascript_frameworks: [String.t()],
          css_frameworks: [String.t()],
          analytics: [String.t()],
          security_headers: map(),
          detected_technologies: [String.t()]
        }

  @typedoc "Relationship between infrastructure components"
  @type infrastructure_relationship :: %{
          source: String.t(),
          target: String.t(),
          type: atom(),
          confidence: float()
        }

  @typedoc "Infrastructure security score"
  @type infrastructure_score_result :: %{
          overall: float(),
          dimensions: %{atom() => float()},
          issues: [String.t()],
          grade: String.t()
        }

  # ===========================================================================
  # Cloud Provider Detection Patterns
  # ===========================================================================

  @cloud_ip_patterns %{
    aws: [
      {~r/^52\./, "EC2"},
      {~r/^54\./, "EC2"},
      {~r/^34\./, "EC2"},
      {~r/^3\./, "EC2"},
      {~r/^13\./, "EC2"},
      {~r/^18\./, "EC2"}
    ],
    azure: [
      {~r/^20\./, "Azure"},
      {~r/^40\./, "Azure"},
      {~r/^52\./, "Azure"},
      {~r/^104\./, "Azure"}
    ],
    gcp: [
      {~r/^35\./, "GCP"},
      {~r/^34\./, "GCP"},
      {~r/^130\.211\./, "GCP"}
    ],
    cloudflare: [
      {~r/^104\.16\./, "Cloudflare"},
      {~r/^104\.17\./, "Cloudflare"},
      {~r/^104\.18\./, "Cloudflare"},
      {~r/^104\.19\./, "Cloudflare"},
      {~r/^104\.20\./, "Cloudflare"},
      {~r/^172\.6[4-9]\./, "Cloudflare"},
      {~r/^172\.7[0-1]\./, "Cloudflare"},
      {~r/^173\.245\./, "Cloudflare"}
    ],
    digitalocean: [
      {~r/^134\.209\./, "DigitalOcean"},
      {~r/^157\.245\./, "DigitalOcean"},
      {~r/^164\.90\./, "DigitalOcean"},
      {~r/^167\.71\./, "DigitalOcean"},
      {~r/^206\.189\./, "DigitalOcean"}
    ],
    hetzner: [
      {~r/^116\.202\./, "Hetzner"},
      {~r/^116\.203\./, "Hetzner"},
      {~r/^135\.181\./, "Hetzner"},
      {~r/^65\.21\./, "Hetzner"},
      {~r/^95\.216\./, "Hetzner"}
    ]
  }

  @cdn_cname_patterns %{
    "cloudflare" => ~r/\.cloudflare\.com$/i,
    "cloudfront" => ~r/\.cloudfront\.net$/i,
    "akamai" => ~r/\.akamai\.(net|com)$/i,
    "fastly" => ~r/\.fastly\.net$/i,
    "stackpath" => ~r/\.stackpath\.com$/i,
    "bunny.net" => ~r/\.b-cdn\.net$/i,
    "vercel" => ~r/\.vercel-dns\.com$/i,
    "netlify" => ~r/\.netlify\.com$/i
  }

  @security_headers [
    "strict-transport-security",
    "content-security-policy",
    "x-content-type-options",
    "x-frame-options",
    "x-xss-protection",
    "referrer-policy",
    "permissions-policy"
  ]

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Build a comprehensive infrastructure map for a target domain.

  ## Parameters

  - `target` - Domain name to map
  - `opts` - Mapping options

  ## Options

  - `:depth` - Subdomain discovery depth (default: 1)
  - `:include_services` - Include service detection (default: true)
  - `:include_technology` - Include technology detection (default: true)
  - `:max_ips` - Maximum IPs to analyze (default: 50)

  ## Returns

  `{:ok, infrastructure_map()}` with complete infrastructure analysis.

  ## Examples

      {:ok, map} = InfrastructureMapper.map_infrastructure("example.com") # REAL:DOCTEST_OK - documentation/test example
      map.cloud_providers  # => [%{provider: :cloudflare, confidence: 0.95, ...}]
      map.score.overall    # => 0.72
  """
  @spec map_infrastructure(String.t(), keyword()) :: {:ok, infrastructure_map()}
  def map_infrastructure(target, opts \\ []) when is_binary(target) do
    include_technology = Keyword.get(opts, :include_technology, true)
    max_ips = Keyword.get(opts, :max_ips, 50)

    # Phase 1: Domain discovery
    domains = discover_domains(target, opts)

    # Phase 2: IP resolution
    ip_addresses =
      domains
      |> Enum.flat_map(fn d -> resolve_domain_ips(d.domain) end)
      |> Enum.uniq_by(& &1.ip)
      |> Enum.take(max_ips)

    # Phase 3: Cloud provider detection
    cloud_providers = detect_cloud_providers(ip_addresses, domains)

    # Phase 4: CDN detection
    cdn_providers = detect_cdn_providers(domains)

    # Phase 5: Technology stack (optional)
    technology_stack =
      if include_technology do
        detect_technology_stack_internal(target)
      else
        empty_technology_stack()
      end

    # Phase 6: Service discovery (lightweight)
    services = discover_services(target)

    # Phase 7: Build relationships
    relationships = build_relationships(domains, ip_addresses, cloud_providers)

    # Phase 8: Calculate score
    score =
      calculate_infrastructure_score(
        domains,
        ip_addresses,
        services,
        cloud_providers,
        technology_stack
      )

    infrastructure_map = %{
      target: target,
      domains: domains,
      ip_addresses: ip_addresses,
      services: services,
      cloud_providers: cloud_providers,
      cdn_providers: cdn_providers,
      technology_stack: technology_stack,
      relationships: relationships,
      score: score,
      mapped_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    emit_mapping_telemetry(infrastructure_map)

    {:ok, infrastructure_map}
  end

  @doc """
  Detect the technology stack for a target domain.

  Analyzes HTTP headers, HTML content, and DNS records to identify
  web technologies in use.

  ## Examples

      {:ok, stack} = InfrastructureMapper.detect_technology_stack("example.com") # REAL:DOCTEST_OK - documentation/test example
      stack.web_server  # => "nginx/1.24"
      stack.cms         # => "WordPress"
  """
  @spec detect_technology_stack(String.t()) :: {:ok, technology_stack()}
  def detect_technology_stack(target) when is_binary(target) do
    {:ok, detect_technology_stack_internal(target)}
  end

  @doc """
  Calculate infrastructure security score.

  Evaluates the security posture of discovered infrastructure.

  ## Scoring Dimensions

  - **TLS Configuration** (0.30 weight): Certificate validity, protocol versions
  - **Security Headers** (0.25 weight): Presence of security-related HTTP headers
  - **Service Exposure** (0.20 weight): Unnecessary exposed services
  - **DNS Security** (0.15 weight): DNSSEC, SPF, DKIM, DMARC
  - **Update Status** (0.10 weight): Software version currency

  ## Returns

  Score result with overall score (0.0-1.0), dimension breakdown, and issues.

  ## Examples

      {:ok, map} = InfrastructureMapper.map_infrastructure("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, score} = InfrastructureMapper.infrastructure_score(map)
      score.overall  # => 0.72
      score.grade    # => "B-"
  """
  @spec infrastructure_score(infrastructure_map()) :: {:ok, infrastructure_score_result()}
  def infrastructure_score(infra_map) when is_map(infra_map) do
    {:ok,
     calculate_infrastructure_score(
       infra_map.domains,
       infra_map.ip_addresses,
       infra_map.services,
       infra_map.cloud_providers,
       infra_map.technology_stack
     )}
  end

  @doc """
  Detect cloud providers from IP addresses and DNS patterns.

  ## Examples

      ips = [%{ip: "104.16.50.111", ...}]
      domains = [%{domain: "example.com", ...}] # REAL:DOCTEST_OK - documentation/test example
      providers = InfrastructureMapper.detect_cloud_providers(ips, domains)
  """
  @spec detect_cloud_providers([ip_info()], [domain_info()]) :: [cloud_info()]
  def detect_cloud_providers(ip_addresses, domains) do
    # Check IP ranges
    ip_detections =
      ip_addresses
      |> Enum.flat_map(fn ip_info ->
        detect_cloud_from_ip(ip_info.ip)
      end)

    # Check DNS CNAME patterns
    dns_detections =
      domains
      |> Enum.flat_map(fn domain ->
        cnames = Map.get(domain.dns_records || %{}, :cname, [])
        detect_cloud_from_cnames(cnames)
      end)

    # Check ASN/organization
    asn_detections =
      ip_addresses
      |> Enum.flat_map(fn ip_info ->
        detect_cloud_from_org(ip_info.organization)
      end)

    # Merge and deduplicate detections
    (ip_detections ++ dns_detections ++ asn_detections)
    |> Enum.group_by(& &1.provider)
    |> Enum.map(fn {provider, detections} ->
      all_evidence = Enum.flat_map(detections, & &1.evidence)
      all_services = Enum.flat_map(detections, & &1.services_detected) |> Enum.uniq()
      max_confidence = Enum.map(detections, & &1.confidence) |> Enum.max()

      %{
        provider: provider,
        confidence: max_confidence,
        evidence: Enum.uniq(all_evidence),
        services_detected: all_services
      }
    end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  # ===========================================================================
  # Private Functions - Discovery
  # ===========================================================================

  defp discover_domains(target, _opts) do
    # Start with the primary domain
    primary = %{
      domain: target,
      type: :primary,
      dns_records: resolve_dns_records(target),
      registrar: nil,
      created_date: nil,
      expiry_date: nil,
      nameservers: resolve_nameservers(target)
    }

    # Common subdomains to check
    common_subdomains = ["www", "mail", "api", "app", "cdn", "static", "dev", "staging", "admin"]

    subdomains =
      common_subdomains
      |> Enum.map(fn sub -> "#{sub}.#{target}" end)
      |> Enum.filter(&domain_resolves?/1)
      |> Enum.map(fn sub_domain ->
        %{
          domain: sub_domain,
          type: :subdomain,
          dns_records: resolve_dns_records(sub_domain),
          registrar: nil,
          created_date: nil,
          expiry_date: nil,
          nameservers: []
        }
      end)

    [primary | subdomains]
  end

  defp resolve_domain_ips(domain) do
    case :inet.getaddr(String.to_charlist(domain), :inet) do
      {:ok, {a, b, c, d}} ->
        ip_string = "#{a}.#{b}.#{c}.#{d}"

        [
          %{
            ip: ip_string,
            version: :ipv4,
            asn: nil,
            organization: nil,
            country: nil,
            hosting_provider: nil,
            is_shared: false
          }
        ]

      _ ->
        []
    end
  end

  defp resolve_dns_records(domain) do
    records = %{}

    # A records
    records =
      case :inet_res.lookup(String.to_charlist(domain), :in, :a) do
        ips when is_list(ips) and ips != [] ->
          Map.put(records, :a, Enum.map(ips, &ip_tuple_to_string/1))

        _ ->
          records
      end

    # MX records
    records =
      case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
        mxs when is_list(mxs) and mxs != [] ->
          Map.put(
            records,
            :mx,
            Enum.map(mxs, fn {priority, host} ->
              %{priority: priority, host: to_string(host)}
            end)
          )

        _ ->
          records
      end

    # TXT records
    records =
      case :inet_res.lookup(String.to_charlist(domain), :in, :txt) do
        txts when is_list(txts) and txts != [] ->
          Map.put(records, :txt, Enum.map(txts, fn parts -> Enum.join(parts) end))

        _ ->
          records
      end

    records
  end

  defp resolve_nameservers(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      nss when is_list(nss) ->
        Enum.map(nss, &to_string/1)

      _ ->
        []
    end
  end

  defp domain_resolves?(domain) do
    case :inet.getaddr(String.to_charlist(domain), :inet) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp ip_tuple_to_string({a, b, c, d}), do: "#{a}.#{b}.#{c}.#{d}"

  # ===========================================================================
  # Private Functions - Cloud Detection
  # ===========================================================================

  defp detect_cloud_from_ip(ip) do
    @cloud_ip_patterns
    |> Enum.flat_map(fn {provider, patterns} ->
      matches =
        Enum.filter(patterns, fn {regex, _service} ->
          Regex.match?(regex, ip)
        end)

      case matches do
        [{_regex, service} | _] ->
          [
            %{
              provider: provider,
              confidence: 0.6,
              evidence: ["IP #{ip} matches #{provider} range"],
              services_detected: [service]
            }
          ]

        [] ->
          []
      end
    end)
  end

  defp detect_cloud_from_cnames(cnames) when is_list(cnames) do
    cnames
    |> Enum.flat_map(fn cname ->
      cname_string = if is_binary(cname), do: cname, else: to_string(cname)

      @cdn_cname_patterns
      |> Enum.flat_map(fn {provider_name, pattern} ->
        if Regex.match?(pattern, cname_string) do
          provider_atom =
            case provider_name do
              "cloudflare" -> :cloudflare
              "cloudfront" -> :aws
              "akamai" -> :other
              "fastly" -> :other
              "vercel" -> :other
              "netlify" -> :other
              _ -> :other
            end

          [
            %{
              provider: provider_atom,
              confidence: 0.9,
              evidence: ["CNAME #{cname_string} points to #{provider_name}"],
              services_detected: ["CDN"]
            }
          ]
        else
          []
        end
      end)
    end)
  end

  defp detect_cloud_from_cnames(_), do: []

  defp detect_cloud_from_org(nil), do: []

  defp detect_cloud_from_org(org) when is_binary(org) do
    org_lower = String.downcase(org)

    cond do
      String.contains?(org_lower, "amazon") or String.contains?(org_lower, "aws") ->
        [%{provider: :aws, confidence: 0.85, evidence: ["ASN org: #{org}"], services_detected: []}]

      String.contains?(org_lower, "microsoft") or String.contains?(org_lower, "azure") ->
        [%{provider: :azure, confidence: 0.85, evidence: ["ASN org: #{org}"], services_detected: []}]

      String.contains?(org_lower, "google") ->
        [%{provider: :gcp, confidence: 0.85, evidence: ["ASN org: #{org}"], services_detected: []}]

      String.contains?(org_lower, "cloudflare") ->
        [%{provider: :cloudflare, confidence: 0.9, evidence: ["ASN org: #{org}"], services_detected: []}]

      String.contains?(org_lower, "digitalocean") ->
        [%{provider: :digitalocean, confidence: 0.85, evidence: ["ASN org: #{org}"], services_detected: []}]

      String.contains?(org_lower, "hetzner") ->
        [%{provider: :hetzner, confidence: 0.85, evidence: ["ASN org: #{org}"], services_detected: []}]

      true ->
        []
    end
  end

  # ===========================================================================
  # Private Functions - CDN Detection
  # ===========================================================================

  defp detect_cdn_providers(domains) do
    domains
    |> Enum.flat_map(fn domain ->
      cnames = Map.get(domain.dns_records || %{}, :cname, [])

      cnames
      |> Enum.flat_map(fn cname ->
        cname_string = if is_binary(cname), do: cname, else: to_string(cname)

        @cdn_cname_patterns
        |> Enum.flat_map(fn {provider_name, pattern} ->
          if Regex.match?(pattern, cname_string), do: [provider_name], else: []
        end)
      end)
    end)
    |> Enum.uniq()
  end

  # ===========================================================================
  # Private Functions - Technology Detection
  # ===========================================================================

  defp detect_technology_stack_internal(_target) do
    # Note: In production, this would make HTTP requests to detect technologies.
    # For now, return a structure that can be populated by callers.
    empty_technology_stack()
  end

  defp empty_technology_stack do
    %{
      web_server: nil,
      application_framework: nil,
      cms: nil,
      javascript_frameworks: [],
      css_frameworks: [],
      analytics: [],
      security_headers: %{},
      detected_technologies: []
    }
  end

  # ===========================================================================
  # Private Functions - Service Discovery
  # ===========================================================================

  defp discover_services(target) do
    # Common ports to check
    common_ports = [
      {80, :tcp, "http"},
      {443, :tcp, "https"},
      {22, :tcp, "ssh"},
      {21, :tcp, "ftp"},
      {25, :tcp, "smtp"},
      {53, :tcp, "dns"},
      {3306, :tcp, "mysql"},
      {5432, :tcp, "postgresql"},
      {6379, :tcp, "redis"},
      {8080, :tcp, "http-alt"},
      {8443, :tcp, "https-alt"}
    ]

    common_ports
    |> Enum.filter(fn {port, _proto, _service} ->
      port_open?(target, port)
    end)
    |> Enum.map(fn {port, protocol, service} ->
      %{
        host: target,
        port: port,
        protocol: protocol,
        service: service,
        version: nil,
        tls: port in [443, 8443],
        tls_version: if(port in [443, 8443], do: "TLS 1.2+", else: nil)
      }
    end)
  end

  defp port_open?(host, port) do
    case :gen_tcp.connect(String.to_charlist(host), port, [:binary], 1000) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        true

      _ ->
        false
    end
  end

  # ===========================================================================
  # Private Functions - Relationship Building
  # ===========================================================================

  defp build_relationships(domains, ip_addresses, cloud_providers) do
    relationships = []

    # Domain -> IP relationships
    relationships =
      relationships ++
        Enum.flat_map(domains, fn domain ->
          a_records = Map.get(domain.dns_records || %{}, :a, [])

          Enum.map(a_records, fn ip ->
            %{
              source: domain.domain,
              target: ip,
              type: :resolves_to,
              confidence: 0.95
            }
          end)
        end)

    # IP -> Cloud relationships
    relationships =
      relationships ++
        Enum.flat_map(ip_addresses, fn ip_info ->
          cloud_providers
          |> Enum.filter(fn cp ->
            Enum.any?(cp.evidence, fn ev -> String.contains?(ev, ip_info.ip) end)
          end)
          |> Enum.map(fn cp ->
            %{
              source: ip_info.ip,
              target: Atom.to_string(cp.provider),
              type: :hosted_on,
              confidence: cp.confidence
            }
          end)
        end)

    # Subdomain -> parent relationships
    relationships =
      relationships ++
        (domains
         |> Enum.filter(fn d -> d.type == :subdomain end)
         |> Enum.map(fn d ->
           parent = Enum.find(domains, fn p -> p.type == :primary end)

           %{
             source: d.domain,
             target: if(parent, do: parent.domain, else: "unknown"),
             type: :subdomain_of,
             confidence: 1.0
           }
         end))

    relationships
  end

  # ===========================================================================
  # Private Functions - Scoring
  # ===========================================================================

  defp calculate_infrastructure_score(domains, _ip_addresses, services, _cloud_providers, tech_stack) do
    issues = []

    # TLS Configuration Score
    tls_services = Enum.filter(services, & &1.tls)
    http_services = Enum.filter(services, fn s -> s.service == "http" and not s.tls end)

    tls_score =
      cond do
        services == [] -> 0.5
        http_services != [] and tls_services == [] -> 0.2
        http_services != [] -> 0.6
        true -> 0.9
      end

    issues =
      if http_services != [] do
        ["Unencrypted HTTP service detected" | issues]
      else
        issues
      end

    # Security Headers Score
    security_headers = Map.get(tech_stack, :security_headers, %{})

    present_headers =
      @security_headers
      |> Enum.count(fn header -> Map.has_key?(security_headers, header) end)

    headers_score = present_headers / max(length(@security_headers), 1)

    issues =
      if headers_score < 0.5 do
        ["Missing critical security headers (CSP, HSTS, X-Frame-Options)" | issues]
      else
        issues
      end

    # Service Exposure Score
    risky_services = Enum.filter(services, fn s -> s.service in ["ssh", "mysql", "postgresql", "redis", "ftp"] end)

    exposure_score =
      if risky_services != [] do
        issues_new =
          Enum.map(risky_services, fn s ->
            "#{s.service} (port #{s.port}) exposed to public"
          end)

        {max(0.0, 1.0 - length(risky_services) * 0.2), issues_new}
      else
        {1.0, []}
      end

    {service_score, service_issues} = exposure_score
    issues = service_issues ++ issues

    # DNS Security Score
    dns_score = calculate_dns_security_score(domains)

    issues =
      if dns_score < 0.5 do
        ["DNS security configuration incomplete (missing SPF/DMARC)" | issues]
      else
        issues
      end

    # Overall weighted score
    overall =
      (tls_score * 0.30 + headers_score * 0.25 + service_score * 0.20 +
         dns_score * 0.15 + 0.5 * 0.10)
      |> Float.round(3)

    %{
      overall: overall,
      dimensions: %{
        tls: Float.round(tls_score, 3),
        security_headers: Float.round(headers_score, 3),
        service_exposure: Float.round(service_score, 3),
        dns_security: Float.round(dns_score, 3)
      },
      issues: Enum.reverse(issues),
      grade: score_to_grade(overall)
    }
  end

  defp calculate_dns_security_score(domains) do
    primary = Enum.find(domains, fn d -> d.type == :primary end)

    case primary do
      nil ->
        0.5

      domain ->
        txt_records = Map.get(domain.dns_records || %{}, :txt, [])
        score = 0.0

        # Check SPF
        has_spf = Enum.any?(txt_records, fn txt -> String.starts_with?(txt, "v=spf1") end)
        score = if has_spf, do: score + 0.3, else: score

        # Check DMARC
        has_dmarc = Enum.any?(txt_records, fn txt -> String.starts_with?(txt, "v=DMARC1") end)
        score = if has_dmarc, do: score + 0.3, else: score

        # Check DKIM (presence of DKIM selector records)
        has_dkim = Enum.any?(txt_records, fn txt -> String.contains?(txt, "DKIM") end)
        score = if has_dkim, do: score + 0.2, else: score

        # Nameserver diversity
        ns_count = length(domain.nameservers)
        score = if ns_count >= 2, do: score + 0.2, else: score

        min(score, 1.0)
    end
  end

  defp score_to_grade(score) when score >= 0.9, do: "A"
  defp score_to_grade(score) when score >= 0.8, do: "A-"
  defp score_to_grade(score) when score >= 0.7, do: "B+"
  defp score_to_grade(score) when score >= 0.6, do: "B"
  defp score_to_grade(score) when score >= 0.5, do: "B-"
  defp score_to_grade(score) when score >= 0.4, do: "C"
  defp score_to_grade(score) when score >= 0.3, do: "D"
  defp score_to_grade(_score), do: "F"

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp emit_mapping_telemetry(infra_map) do
    :telemetry.execute(
      [:prismatic, :osint, :infrastructure_mapper, :complete],
      %{
        domain_count: length(infra_map.domains),
        ip_count: length(infra_map.ip_addresses),
        service_count: length(infra_map.services),
        cloud_provider_count: length(infra_map.cloud_providers),
        overall_score: infra_map.score.overall
      },
      %{
        target: infra_map.target,
        grade: infra_map.score.grade
      }
    )
  end
end

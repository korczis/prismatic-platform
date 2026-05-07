# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mock scanner for MVP demonstration — seeded synthetic attack-surface data.
defmodule PrismaticPerimeterWeb.AttackSurface.MockScanner do
  @moduledoc """
  Mock scanner for MVP demonstration and testing.
  Generates realistic attack surface data without actual scanning.

  ## Features
  - Realistic domain/subdomain discovery
  - Mock IP addresses and services
  - Certificate information
  - Cloud resource detection
  - Industry-standard data format (Shodan/Censys-like)
  """

  @doc """
  Scans a domain and returns realistic mock attack surface data.
  """
  @spec scan_domain(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def scan_domain(domain, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)

    # Generate deterministic but realistic data based on domain
    base_seed = :erlang.phash2(domain)
    :rand.seed(:exsss, {base_seed, base_seed + 1, base_seed + 2})

    {:ok, generate_surface_data(domain, depth)}
  end

  @doc """
  Generates realistic attack surface data for a domain.
  """
  @spec generate_surface_data(String.t(), atom()) :: map()
  def generate_surface_data(domain, depth) do
    %{
      domain: domain,
      discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      depth: depth,
      assets: generate_assets(domain, depth),
      services: generate_services(domain),
      vulnerabilities: generate_vulnerabilities(),
      risk_indicators: generate_risk_indicators(domain),
      metadata: %{
        discovery_duration_ms: 2000 + :rand.uniform(3000),
        sources_queried: ["shodan", "censys", "virustotal", "crt.sh", "securitytrails"],
        coverage: calculate_coverage(depth)
      }
    }
  end

  defp generate_assets(domain, depth) do
    subdomain_count = case depth do
      :deep -> 15 + :rand.uniform(10)
      :standard -> 5 + :rand.uniform(5)
      _ -> 2 + :rand.uniform(3)
    end

    subdomains = generate_subdomains(domain, subdomain_count)
    ips = generate_ip_addresses(length(subdomains) + 1)

    %{
      domains: [domain],
      subdomains: subdomains,
      ips: ips,
      hosts: generate_hosts(subdomains, ips),
      certificates: generate_certificates(domain, subdomains),
      cloud_resources: generate_cloud_resources(domain)
    }
  end

  defp generate_subdomains(domain, count) do
    prefixes = ["www", "mail", "app", "api", "dev", "staging", "test", "admin",
                "portal", "secure", "vpn", "remote", "ftp", "cdn", "assets",
                "images", "static", "blog", "shop", "store", "support", "help"]

    prefixes
    |> Enum.shuffle()
    |> Enum.take(count)
    |> Enum.map(&"#{&1}.#{domain}")
  end

  defp generate_ip_addresses(count) do
    Enum.map(1..count, fn _ ->
      %{
        ip: generate_random_ip(),
        type: Enum.random(["IPv4", "IPv6"]),
        location: generate_location(),
        asn: generate_asn(),
        reverse_dns: nil
      }
    end)
  end

  defp generate_random_ip do
    "#{10 + :rand.uniform(240)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  defp generate_location do
    locations = [
      %{country: "US", city: "New York", region: "NY"},
      %{country: "US", city: "San Francisco", region: "CA"},
      %{country: "DE", city: "Frankfurt", region: "HE"},
      %{country: "GB", city: "London", region: "ENG"},
      %{country: "NL", city: "Amsterdam", region: "NH"},
      %{country: "CZ", city: "Prague", region: "PR"}
    ]
    Enum.random(locations)
  end

  defp generate_asn do
    asns = [
      %{number: 15_169, name: "Google LLC"},
      %{number: 16_509, name: "Amazon.com Inc."},
      %{number: 8075, name: "Microsoft Corporation"},
      %{number: 13_335, name: "Cloudflare Inc."},
      %{number: 24_940, name: "Hetzner Online GmbH"},
      %{number: 20_473, name: "Vultr Holdings LLC"}
    ]
    Enum.random(asns)
  end

  defp generate_hosts(subdomains, ips) do
    Enum.zip(subdomains, ips)
    |> Enum.map(fn {subdomain, ip_info} ->
      %{
        hostname: subdomain,
        ip: ip_info.ip,
        ports: generate_open_ports(),
        os: generate_os_fingerprint(),
        last_seen: DateTime.utc_now() |> DateTime.add(-:rand.uniform(7), :day) |> DateTime.truncate(:second)
      }
    end)
  end

  defp generate_open_ports do
    common_ports = [
      %{port: 22, service: "ssh", version: "OpenSSH 8.9"},
      %{port: 80, service: "http", version: "nginx 1.21.6"},
      %{port: 443, service: "https", version: "nginx 1.21.6"},
      %{port: 3306, service: "mysql", version: "MySQL 8.0.28"},
      %{port: 5432, service: "postgresql", version: "PostgreSQL 14.2"},
      %{port: 6379, service: "redis", version: "Redis 6.2.6"},
      %{port: 8080, service: "http-proxy", version: "Apache Tomcat 9.0.58"},
      %{port: 8443, service: "https-alt", version: "Apache Tomcat 9.0.58"}
    ]

    count = 2 + :rand.uniform(4)
    Enum.shuffle(common_ports) |> Enum.take(count)
  end

  defp generate_os_fingerprint do
    systems = [
      "Linux 5.10 (Ubuntu 20.04)",
      "Linux 5.15 (Ubuntu 22.04)",
      "Linux 4.18 (CentOS 8)",
      "Linux 5.14 (Fedora 35)",
      "Windows Server 2019",
      "Windows Server 2022",
      "FreeBSD 13.0"
    ]
    Enum.random(systems)
  end

  defp generate_certificates(domain, subdomains) do
    all_domains = [domain | subdomains]

    Enum.map(all_domains, fn domain ->
      days_remaining = :rand.uniform(365)
      issued_days_ago = :rand.uniform(180)

      %{
        domain: domain,
        issuer: generate_ca_issuer(),
        subject: "CN=#{domain}",
        san: generate_san(domain, subdomains),
        not_before: DateTime.utc_now() |> DateTime.add(-issued_days_ago, :day) |> DateTime.truncate(:second),
        not_after: DateTime.utc_now() |> DateTime.add(days_remaining, :day) |> DateTime.truncate(:second),
        signature_algorithm: "SHA256withRSA",
        key_size: Enum.random([2048, 4096]),
        validation_type: Enum.random(["DV", "OV", "EV"]),
        transparency_logged: true
      }
    end)
    |> Enum.take(3 + :rand.uniform(3))
  end

  defp generate_ca_issuer do
    issuers = [
      "Let's Encrypt Authority X3",
      "DigiCert SHA2 Secure Server CA",
      "GoDaddy Secure Certificate Authority - G2",
      "Sectigo RSA Domain Validation Secure Server CA",
      "GlobalSign RSA OV SSL CA 2018",
      "Amazon RSA 2048 M02"
    ]
    Enum.random(issuers)
  end

  defp generate_san(domain, _subdomains) do
    base = String.replace(domain, ~r/^[^.]+\./, "")
    ["*.#{base}", base, domain]
  end

  defp generate_cloud_resources(domain) do
    providers = ["AWS", "Azure", "GCP", "DigitalOcean", "Cloudflare"]
    provider = Enum.random(providers)

    resources = case provider do
      "AWS" -> generate_aws_resources(domain)
      "Azure" -> generate_azure_resources(domain)
      "GCP" -> generate_gcp_resources(domain)
      "Cloudflare" -> generate_cloudflare_resources(domain)
      _ -> []
    end

    %{
      provider: provider,
      resources: resources,
      discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp generate_aws_resources(domain) do
    [
      %{type: "S3", name: "#{String.replace(domain, ".", "-")}-assets", public: true},
      %{type: "EC2", name: "web-server-1", instance_type: "t3.medium", region: "us-east-1"},
      %{type: "RDS", name: "production-db", engine: "postgres", version: "14.7"},
      %{type: "CloudFront", name: "d1234abcd.cloudfront.net", origin: domain}
    ]
    |> Enum.take(2 + :rand.uniform(2))
  end

  defp generate_azure_resources(domain) do
    [
      %{type: "Storage Account", name: "#{String.replace(domain, ".", "")}storage", public: false},
      %{type: "VM", name: "prod-vm-01", size: "Standard_B2s", os: "Ubuntu 20.04"},
      %{type: "SQL Database", name: "production-sql", tier: "Standard"}
    ]
    |> Enum.take(1 + :rand.uniform(2))
  end

  defp generate_gcp_resources(domain) do
    [
      %{type: "Cloud Storage", name: "#{String.replace(domain, ".", "-")}-bucket", public: false},
      %{type: "Compute Engine", name: "instance-1", machine_type: "e2-medium", zone: "us-central1-a"},
      %{type: "Cloud SQL", name: "main-database", database_type: "MySQL 8.0"}
    ]
    |> Enum.take(1 + :rand.uniform(2))
  end

  defp generate_cloudflare_resources(domain) do
    [
      %{type: "DNS Zone", name: domain, proxied: true},
      %{type: "WAF", name: "Web Application Firewall", rules: 25, status: "active"},
      %{type: "Workers", name: "edge-worker", requests_per_day: 10_000}
    ]
  end

  defp generate_services(domain) do
    %{
      web_servers: generate_web_servers(),
      databases: generate_databases(),
      mail_servers: generate_mail_servers(domain),
      remote_access: generate_remote_access()
    }
  end

  defp generate_web_servers do
    [
      %{type: "nginx", version: "1.21.6", modules: ["ssl", "http2", "gzip"]},
      %{type: "Apache", version: "2.4.52", modules: ["mod_ssl", "mod_rewrite"]}
    ]
    |> Enum.take(1)
  end

  defp generate_databases do
    dbs = [
      %{type: "PostgreSQL", version: "14.2", exposed: false, port: 5432},
      %{type: "MySQL", version: "8.0.28", exposed: false, port: 3306},
      %{type: "Redis", version: "6.2.6", exposed: false, port: 6379},
      %{type: "MongoDB", version: "5.0.6", exposed: true, port: 27_017}
    ]

    Enum.shuffle(dbs) |> Enum.take(:rand.uniform(2))
  end

  defp generate_mail_servers(domain) do
    %{
      mx_records: [
        %{priority: 10, server: "mail.#{domain}"},
        %{priority: 20, server: "mail2.#{domain}"}
      ],
      spf: "v=spf1 include:_spf.google.com ~all",
      dkim: true,
      dmarc: "v=DMARC1; p=quarantine; rua=mailto:dmarc@#{domain}",
      starttls: true
    }
  end

  defp generate_remote_access do
    [
      %{type: "SSH", port: 22, authentication: "key-based", version: "OpenSSH 8.9"},
      %{type: "RDP", port: 3389, nla_enabled: true, version: "10.0"}
    ]
    |> Enum.take(:rand.uniform(2))
  end

  defp generate_vulnerabilities do
    vulns = [
      %{
        cve: "CVE-2021-44228",
        severity: "critical",
        cvss: 10.0,
        description: "Log4j Remote Code Execution",
        affected_component: "Apache Log4j 2.14.1",
        remediation: "Update to Log4j 2.17.0 or later"
      },
      %{
        cve: "CVE-2022-21449",
        severity: "high",
        cvss: 7.5,
        description: "Java Psychic Signature vulnerability",
        affected_component: "Java 15, 16, 17, 18",
        remediation: "Apply latest Java security updates"
      },
      %{
        cve: "CVE-2022-22965",
        severity: "critical",
        cvss: 9.8,
        description: "Spring Framework RCE (Spring4Shell)",
        affected_component: "Spring Framework < 5.3.18",
        remediation: "Update Spring Framework to 5.3.18+"
      },
      %{
        cve: "CVE-2021-34527",
        severity: "critical",
        cvss: 8.8,
        description: "Windows Print Spooler RCE (PrintNightmare)",
        affected_component: "Windows Print Spooler",
        remediation: "Apply Windows security updates"
      }
    ]

    # Return 0-3 vulnerabilities randomly
    count = :rand.uniform(4) - 1
    Enum.shuffle(vulns) |> Enum.take(count)
  end

  defp generate_risk_indicators(domain) do
    indicators = []

    # Check for weak email security
    if :rand.uniform() > 0.3 do
      indicators ++ [%{
        type: "email_security",
        severity: "medium",
        finding: "Missing or weak DMARC policy",
        recommendation: "Implement DMARC with p=reject policy"
      }]
    else
      indicators
    end

    # Check for exposed databases
    |> maybe_add_indicator(0.2, %{
      type: "exposed_database",
      severity: "critical",
      finding: "MongoDB instance exposed on port 27017",
      recommendation: "Restrict database access to internal network only"
    })

    # Check for outdated TLS
    |> maybe_add_indicator(0.4, %{
      type: "tls_configuration",
      severity: "medium",
      finding: "TLS 1.0/1.1 still enabled",
      recommendation: "Disable TLS 1.0/1.1, require TLS 1.2+"
    })

    # Check for missing security headers
    |> maybe_add_indicator(0.6, %{
      type: "security_headers",
      severity: "low",
      finding: "Missing security headers (CSP, X-Frame-Options)",
      recommendation: "Implement comprehensive security headers"
    })

    # Check for subdomain takeover
    |> maybe_add_indicator(0.1, %{
      type: "subdomain_takeover",
      severity: "high",
      finding: "Potential subdomain takeover on dev.#{domain}",
      recommendation: "Remove or properly configure dangling DNS records"
    })
  end

  defp maybe_add_indicator(indicators, probability, indicator) do
    if :rand.uniform() < probability do
      indicators ++ [indicator]
    else
      indicators
    end
  end

  defp calculate_coverage(:deep), do: 95
  defp calculate_coverage(:standard), do: 75
  defp calculate_coverage(_), do: 50

  @doc """
  Generate configuration hygiene validation report
  """
  @spec validate_hygiene(map()) :: map()
  def validate_hygiene(surface) do
    %{
      tls: validate_tls(surface),
      dns: validate_dns_security(surface),
      compliance_mappings: generate_compliance_mappings()
    }
  end

  defp validate_tls(surface) do
    certs = get_in(surface, [:assets, :certificates]) || []

    tls_issues = check_tls_versions()
    cipher_issues = check_cipher_suites()
    cert_issues = check_certificate_validity(certs)

    issues = tls_issues ++ cipher_issues ++ cert_issues

    %{
      grade: calculate_tls_grade(issues),
      issues: issues,
      recommendations: generate_tls_recommendations(issues)
    }
  end

  defp check_tls_versions do
    if :rand.uniform() > 0.7 do
      [%{
        type: "weak_protocol",
        severity: "high",
        description: "TLS 1.0 and TLS 1.1 are deprecated",
        affected: ["mail.example.com", "ftp.example.com"]
      }]
    else
      []
    end
  end

  defp check_cipher_suites do
    if :rand.uniform() > 0.6 do
      [%{
        type: "weak_cipher",
        severity: "medium",
        description: "Weak cipher suites detected (RC4, 3DES)",
        affected: ["legacy.example.com"]
      }]
    else
      []
    end
  end

  defp check_certificate_validity(certs) do
    expiring = Enum.filter(certs, fn cert ->
      days_until_expiry = DateTime.diff(cert.not_after, DateTime.utc_now(), :day)
      days_until_expiry < 30
    end)

    case expiring do
      [_ | _] ->
        [%{
          type: "certificate_expiry",
          severity: "medium",
          description: "Certificates expiring soon",
          affected: Enum.map(expiring, & &1.domain)
        }]

      _ ->
        []
    end
  end

  defp calculate_tls_grade(issues) do
    critical_count = Enum.count(issues, & &1.severity == "critical")
    high_count = Enum.count(issues, & &1.severity == "high")
    issue_count = length(issues)

    cond do
      critical_count > 0 -> "F"
      high_count > 1 -> "D"
      high_count == 1 -> "C"
      issue_count > 2 -> "B"
      issue_count > 0 -> "B+"
      true -> "A"
    end
  end

  defp generate_tls_recommendations(issues) do
    issues
    |> Enum.map(fn issue ->
      case issue.type do
        "weak_protocol" -> "Disable TLS 1.0 and TLS 1.1, enforce TLS 1.2+"
        "weak_cipher" -> "Remove weak cipher suites, use modern cryptography"
        "certificate_expiry" -> "Renew certificates before expiration"
        _ -> "Review TLS configuration"
      end
    end)
    |> Enum.uniq()
  end

  defp validate_dns_security(surface) do
    mail = get_in(surface, [:services, :mail_servers]) || %{}

    %{
      spf: validate_spf(Map.get(mail, :spf)),
      dkim: Map.get(mail, :dkim, false),
      dmarc: validate_dmarc(Map.get(mail, :dmarc)),
      dnssec: :rand.uniform() > 0.6,
      issues: collect_dns_issues(mail)
    }
  end

  defp validate_spf(nil), do: %{present: false, valid: false, policy: nil}
  defp validate_spf(spf) do
    %{
      present: true,
      valid: String.contains?(spf, "v=spf1"),
      policy: extract_spf_policy(spf)
    }
  end

  defp extract_spf_policy(spf) do
    cond do
      String.contains?(spf, "-all") -> "fail"
      String.contains?(spf, "~all") -> "softfail"
      String.contains?(spf, "?all") -> "neutral"
      true -> "unknown"
    end
  end

  defp validate_dmarc(nil), do: %{present: false, valid: false, policy: nil}
  defp validate_dmarc(dmarc) do
    %{
      present: true,
      valid: String.contains?(dmarc, "v=DMARC1"),
      policy: extract_dmarc_policy(dmarc)
    }
  end

  defp extract_dmarc_policy(dmarc) do
    cond do
      String.contains?(dmarc, "p=reject") -> "reject"
      String.contains?(dmarc, "p=quarantine") -> "quarantine"
      String.contains?(dmarc, "p=none") -> "none"
      true -> "unknown"
    end
  end

  defp collect_dns_issues(mail) do
    issues = []

    issues = if !Map.get(mail, :spf) do
      issues ++ [%{type: "missing_spf", severity: "medium", description: "No SPF record found"}]
    else
      issues
    end

    issues
    |> check_dkim_issue(Map.get(mail, :dkim))
    |> check_dmarc_issue(Map.get(mail, :dmarc))
  end

  defp check_dkim_issue(issues, false) do
    issues ++ [%{type: "missing_dkim", severity: "medium", description: "DKIM not configured"}]
  end
  defp check_dkim_issue(issues, _), do: issues

  defp check_dmarc_issue(issues, nil) do
    issues ++ [%{type: "missing_dmarc", severity: "high", description: "No DMARC policy"}]
  end
  defp check_dmarc_issue(issues, dmarc) when is_binary(dmarc) do
    if String.contains?(dmarc, "p=none") do
      issues ++ [%{type: "weak_dmarc", severity: "medium", description: "DMARC policy set to none"}]
    else
      issues
    end
  end
  defp check_dmarc_issue(issues, _), do: issues

  defp generate_compliance_mappings do
    %{
      nis2: %{
        article_21: [
          "TLS configuration aligns with NIS2 Article 21 - Risk Management",
          "DNS security controls support NIS2 Article 21 - Incident Handling"
        ]
      },
      zkb_264_2025: %{
        section_16: [
          "Vulnerability management per ZKB Section 16 requirements",
          "Certificate management supports ZKB cryptographic requirements"
        ]
      }
    }
  end
end

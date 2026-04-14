# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# KNOW:ACADEMY_OK - Pre-existing module, Academy topic planned
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork do
  @moduledoc """
  Network OSINT Intelligence Domain - Comprehensive infrastructure analysis.

  This module provides unified access to network intelligence sources:
  - **Shodan** - Internet device discovery
  - **SecurityTrails** - DNS/domain intelligence
  - **Censys** - Internet-wide scanning
  - **ViewDNS** - DNS tools and utilities
  - **VirusTotal** - URL/IP reputation
  - **Local Tools** - Nmap, Masscan, HTTPx, Subfinder, Amass, TheHarvester

  ## Features

  - **DNS Analysis** - Records, history, enumeration
  - **IP Intelligence** - Geolocation, ASN, reputation
  - **Certificate Analysis** - TLS/SSL intelligence
  - **Network Topology** - Relationship mapping
  - **Port Scanning** - Service discovery
  - **Subdomain Discovery** - Comprehensive enumeration

  ## Usage

      # Domain analysis
      {:ok, profile} = PrismaticOsintNetwork.analyze_domain("example.com") # REAL:DOCTEST_OK - documentation/test example

      # IP intelligence
      {:ok, info} = PrismaticOsintNetwork.analyze_ip("8.8.8.8")

      # Certificate analysis
      {:ok, certs} = PrismaticOsintNetwork.analyze_certificates("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Network graph
      {:ok, graph} = PrismaticOsintNetwork.build_network_graph("example.com", # REAL:DOCTEST_OK - documentation/test example
        depth: 2,
        include: [:dns, :certs, :subdomains]
      )

      # Comprehensive assessment
      {:ok, assessment} = PrismaticOsintNetwork.assess("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  alias PrismaticOsintNetwork.{
    Assessment,
    Certificate,
    DNS,
    IP,
    NetworkGraph
  }

  alias PrismaticOsintSources.Adapters.Global.{
    Censys,
    SecurityTrails,
    Shodan,
    ViewDNS,
    VirusTotal
  }

  require Logger

  # ===== PUBLIC API =====

  @doc """
  Analyze domain comprehensively.

  Aggregates data from DNS analysis, certificate analysis, and external sources.

  ## Examples

      iex> PrismaticOsintNetwork.analyze_domain("example.com")
      {:ok, %{
        domain: "example.com", # REAL:DOCTEST_OK - documentation/test example
        dns: %{...},
        certificates: [...],
        subdomains: [...],
        ip_addresses: [...],
        risk_score: 0.15,
        last_updated: ~U[2025-01-27 12:00:00Z]
      }}
  """
  @spec analyze_domain(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_domain(domain, opts \\ []) when is_binary(domain) do
    Logger.info("Analyzing domain: #{domain}")

    with {:ok, dns_info} <- DNS.analyze(domain, opts),
         {:ok, cert_info} <- Certificate.analyze(domain, opts),
         {:ok, external_data} <- fetch_external_domain_data(domain, opts) do
      profile = %{
        domain: domain,
        dns: dns_info,
        certificates: cert_info,
        subdomains: Map.get(dns_info, :subdomains, []),
        ip_addresses: extract_ip_addresses(dns_info),
        external_intelligence: external_data,
        risk_score: Assessment.calculate_domain_risk(dns_info, cert_info, external_data),
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.error("Failed to analyze domain #{domain}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Analyze IP address comprehensively.

  Aggregates geolocation, ASN, reputation, and open ports.

  ## Examples

      iex> PrismaticOsintNetwork.analyze_ip("8.8.8.8")
      {:ok, %{
        ip: "8.8.8.8",
        geolocation: %{...},
        asn: "AS15169",
        organization: "Google LLC",
        reputation: %{...},
        ports: [...],
        risk_score: 0.05
      }}
  """
  @spec analyze_ip(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_ip(ip, opts \\ []) when is_binary(ip) do
    Logger.info("Analyzing IP: #{ip}")

    with {:ok, ip_info} <- IP.analyze(ip, opts),
         {:ok, external_data} <- fetch_external_ip_data(ip, opts) do
      profile = %{
        ip: ip,
        geolocation: Map.get(ip_info, :geolocation),
        asn: Map.get(ip_info, :asn),
        organization: Map.get(ip_info, :organization),
        reputation: Map.get(external_data, :reputation),
        ports: Map.get(external_data, :open_ports, []),
        services: Map.get(external_data, :services, []),
        vulnerabilities: Map.get(external_data, :vulnerabilities, []),
        risk_score: Assessment.calculate_ip_risk(ip_info, external_data),
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, profile}
    else
      {:error, reason} = error ->
        Logger.error("Failed to analyze IP #{ip}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Analyze TLS/SSL certificates for domain.

  ## Examples

      iex> PrismaticOsintNetwork.analyze_certificates("example.com")
      {:ok, [
        %{
          issuer: "Let's Encrypt",
          subject: "example.com", # REAL:DOCTEST_OK - documentation/test example
          valid_from: ~U[2025-01-01 00:00:00Z],
          valid_to: ~U[2025-04-01 00:00:00Z],
          san: ["example.com", "www.example.com"] # REAL:DOCTEST_OK - documentation/test example
        }
      ]}
  """
  @spec analyze_certificates(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def analyze_certificates(domain, opts \\ []) when is_binary(domain) do
    Certificate.analyze(domain, opts)
  end

  @doc """
  Build network relationship graph.

  Maps connections between domains, IPs, certificates, and services.

  ## Options

  - `:depth` - Traversal depth (default: 1, max: 3)
  - `:include` - List of relationship types (default: [:dns, :certs, :subdomains])
  - `:max_nodes` - Maximum nodes (default: 100)

  ## Examples

      iex> PrismaticOsintNetwork.build_network_graph("example.com",
      ...>   depth: 2,
      ...>   include: [:dns, :certs, :subdomains]
      ...> )
      {:ok, %{
        nodes: [...],
        edges: [...],
        clusters: [...],
        statistics: %{...}
      }}
  """
  @spec build_network_graph(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def build_network_graph(target, opts \\ []) when is_binary(target) do
    NetworkGraph.build(target, opts)
  end

  @doc """
  Perform comprehensive network assessment.

  Combines all analysis modules for complete intelligence profile.

  ## Examples

      iex> PrismaticOsintNetwork.assess("example.com")
      {:ok, %{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :domain,
        domain_analysis: %{...},
        ip_analysis: [...],
        certificate_analysis: [...],
        network_graph: %{...},
        risk_assessment: %{
          overall_score: 0.25,
          level: :low,
          factors: [...]
        },
        recommendations: [...]
      }}
  """
  @spec assess(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def assess(target, opts \\ []) when is_binary(target) do
    Logger.info("Comprehensive assessment for: #{target}")

    target_type = determine_target_type(target)

    case target_type do
      :domain -> assess_domain(target, opts)
      :ip -> assess_ip(target, opts)
      :cidr -> assess_cidr(target, opts)
      :unknown -> {:error, :invalid_target}
    end
  end

  @doc """
  Discover subdomains for domain.

  Uses multiple techniques: DNS enumeration, certificate transparency, brute force.

  ## Examples

      iex> PrismaticOsintNetwork.discover_subdomains("example.com")
      {:ok, [
        "www.example.com",
        "mail.example.com",
        "api.example.com"
      ]}
  """
  @spec discover_subdomains(String.t(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  def discover_subdomains(domain, opts \\ []) when is_binary(domain) do
    DNS.discover_subdomains(domain, opts)
  end

  @doc """
  Scan ports on target.

  Uses nmap for comprehensive port scanning.

  ## Examples

      iex> PrismaticOsintNetwork.scan_ports("example.com", ports: [80, 443])
      {:ok, [
        %{port: 80, state: :open, service: "http"},
        %{port: 443, state: :open, service: "https"}
      ]}
  """
  @spec scan_ports(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def scan_ports(target, opts \\ []) do
    PrismaticOsintNetwork.Discovery.Nmap.scan(target, opts)
  end

  @doc """
  Get health status of all network intelligence sources.

  ## Examples

      iex> PrismaticOsintNetwork.health_check()
      {:ok, %{
        shodan: :ok,
        securitytrails: :ok,
        censys: {:error, :circuit_open},
        local_tools: :ok
      }}
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    status = %{
      shodan: check_source_health(Shodan),
      securitytrails: check_source_health(SecurityTrails),
      censys: check_source_health(Censys),
      viewdns: check_source_health(ViewDNS),
      virustotal: check_source_health(VirusTotal),
      local_tools: check_local_tools_health()
    }

    {:ok, status}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp determine_target_type(target) do
    cond do
      String.contains?(target, "/") -> :cidr
      valid_ip?(target) -> :ip
      valid_domain?(target) -> :domain
      true -> :unknown
    end
  end

  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-\.]*[a-zA-Z0-9]$/)
  end

  defp assess_domain(domain, opts) do
    with {:ok, domain_analysis} <- analyze_domain(domain, opts),
         {:ok, graph} <- build_network_graph(domain, Keyword.put(opts, :depth, 1)) do
      ips = Map.get(domain_analysis, :ip_addresses, [])

      ip_analyses =
        ips
        |> Enum.take(5)
        |> Enum.map(&analyze_ip(&1, opts))
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(&elem(&1, 1))

      assessment = %{
        target: domain,
        type: :domain,
        domain_analysis: domain_analysis,
        ip_analyses: ip_analyses,
        network_graph: graph,
        risk_assessment: Assessment.comprehensive_risk(domain_analysis, ip_analyses, graph),
        recommendations: Assessment.generate_recommendations(domain_analysis, ip_analyses),
        assessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, assessment}
    end
  end

  defp assess_ip(ip, opts) do
    with {:ok, ip_analysis} <- analyze_ip(ip, opts) do
      assessment = %{
        target: ip,
        type: :ip,
        ip_analysis: ip_analysis,
        risk_assessment: %{
          overall_score: Map.get(ip_analysis, :risk_score, 0.0),
          level: risk_level_from_score(Map.get(ip_analysis, :risk_score, 0.0)),
          factors: Assessment.extract_ip_risk_factors(ip_analysis)
        },
        recommendations: Assessment.generate_ip_recommendations(ip_analysis),
        assessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, assessment}
    end
  end

  defp assess_cidr(_cidr, _opts) do
    {:error, :cidr_assessment_not_implemented}
  end

  defp fetch_external_domain_data(domain, opts) do
    sources = Keyword.get(opts, :sources, [:securitytrails, :virustotal])

    results =
      Enum.reduce(sources, %{}, fn source, acc ->
        case fetch_from_source(source, {:domain, domain}, opts) do
          {:ok, data} -> Map.put(acc, source, data)
          {:error, _} -> acc
        end
      end)

    {:ok, results}
  end

  defp fetch_external_ip_data(ip, opts) do
    sources = Keyword.get(opts, :sources, [:shodan, :virustotal])

    results =
      Enum.reduce(sources, %{}, fn source, acc ->
        case fetch_from_source(source, {:ip, ip}, opts) do
          {:ok, data} -> Map.put(acc, source, data)
          {:error, _} -> acc
        end
      end)

    {:ok, results}
  end

  defp fetch_from_source(source, {type, target}, _opts) do
    case source do
      :shodan -> invoke_source(Shodan, target, type)
      :securitytrails -> invoke_source(SecurityTrails, target, type)
      :censys -> invoke_source(Censys, target, type)
      :viewdns -> invoke_source(ViewDNS, target, type)
      :virustotal -> invoke_source(VirusTotal, target, type)
      _ -> {:error, :unknown_source}
    end
  end

  defp invoke_source(module, target, type) do
    query =
      case type do
        :domain -> %{domain: target}
        :ip -> %{ip: target}
      end

    with {:ok, state} <- module.init([]) do
      module.run(query, state)
    end
  end

  defp extract_ip_addresses(dns_info) do
    a_records = Map.get(dns_info, :a_records, [])
    aaaa_records = Map.get(dns_info, :aaaa_records, [])

    (a_records ++ aaaa_records)
    |> Enum.uniq()
  end

  defp check_source_health(module) do
    case module.init([]) do
      {:ok, _} -> :ok
      {:error, :missing_api_key} -> :missing_credentials
      {:error, _} -> :error
    end
  rescue
    _ in [UndefinedFunctionError, FunctionClauseError, ArgumentError, RuntimeError, MatchError] -> :error
  end

  defp check_local_tools_health do
    tools = [
      PrismaticOsintNetwork.Discovery.Nmap,
      PrismaticOsintNetwork.Discovery.Masscan,
      PrismaticOsintNetwork.Tools.Subfinder,
      PrismaticOsintNetwork.Tools.Amass,
      PrismaticOsintNetwork.Tools.HTTPx
    ]

    available =
      tools
      |> Enum.filter(fn module ->
        function_exported?(module, :available?, 0) and module.available?()
      end)

    if available == [], do: :degraded, else: :ok
  end

  defp risk_level_from_score(score) when score < 0.2, do: :minimal
  defp risk_level_from_score(score) when score < 0.4, do: :low
  defp risk_level_from_score(score) when score < 0.6, do: :medium
  defp risk_level_from_score(score) when score < 0.8, do: :high
  defp risk_level_from_score(_), do: :critical

  @doc """
  Returns the version of the OSINT Network application.
  """
  @spec version() :: String.t()
  def version do
    Application.spec(:prismatic_osint_network, :vsn) |> to_string()
  end
end

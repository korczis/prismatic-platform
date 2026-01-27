defmodule PrismaticOsintNetwork.Assessment do
  @moduledoc """
  Risk Assessment Module - Calculate risk scores for network entities.

  Provides comprehensive risk analysis for domains, IPs, and networks.

  ## Features

  - **Domain Risk** - Certificate issues, DNS configuration, reputation
  - **IP Risk** - Blacklists, geolocation, ASN reputation
  - **Network Risk** - Topology anomalies, centralization
  - **Recommendations** - Actionable security improvements

  ## Usage

      {:ok, risk} = Assessment.assess_domain(domain_analysis)
      {:ok, rec} = Assessment.generate_recommendations(analysis)
  """

  require Logger

  @type risk_assessment :: %{
          overall_score: float(),
          level: :minimal | :low | :medium | :high | :critical,
          factors: [risk_factor()],
          breakdown: map()
        }

  @type risk_factor :: %{
          category: atom(),
          score: float(),
          description: String.t(),
          severity: :low | :medium | :high | :critical
        }

  @doc """
  Calculate domain risk score.

  ## Risk Factors

  - Expired/expiring certificates: +0.3
  - DNSSEC not enabled: +0.1
  - Zone transfer vulnerable: +0.4
  - Blacklisted IPs: +0.5
  - Suspicious subdomains: +0.2
  - High subdomain count: +0.15

  ## Examples

      iex> Assessment.calculate_domain_risk(dns_info, cert_info, external_data)
      0.35
  """
  @spec calculate_domain_risk(map(), [map()], map()) :: float()
  def calculate_domain_risk(dns_info, cert_info, external_data) do
    risk_score = 0.0

    # Certificate risks
    risk_score =
      if is_list(cert_info) and not Enum.empty?(cert_info) do
        cert_risk = calculate_certificate_risk(List.first(cert_info))
        risk_score + cert_risk
      else
        risk_score + 0.3
      end

    # DNSSEC risk
    risk_score =
      if Map.get(dns_info, :dnssec_enabled, false) do
        risk_score
      else
        risk_score + 0.1
      end

    # Zone transfer risk
    risk_score =
      if Map.get(dns_info, :zone_transfer_vulnerable, false) do
        risk_score + 0.4
      else
        risk_score
      end

    # Subdomain count risk
    subdomain_count = length(Map.get(dns_info, :subdomains, []))

    risk_score =
      cond do
        subdomain_count > 100 -> risk_score + 0.15
        subdomain_count > 50 -> risk_score + 0.10
        true -> risk_score
      end

    # External intelligence risks
    risk_score =
      if map_size(external_data) > 0 do
        external_risk = calculate_external_risk(external_data)
        risk_score + external_risk
      else
        risk_score
      end

    min(risk_score, 1.0)
  end

  @doc """
  Calculate IP risk score.

  ## Risk Factors

  - Blacklisted: +0.6
  - Malicious reputation: +0.5
  - Open dangerous ports: +0.3
  - Known vulnerabilities: +0.4
  - Proxy/VPN: +0.2
  - TOR exit node: +0.5
  - High-risk geolocation: +0.2

  ## Examples

      iex> Assessment.calculate_ip_risk(ip_info, external_data)
      0.45
  """
  @spec calculate_ip_risk(map(), map()) :: float()
  def calculate_ip_risk(ip_info, external_data) do
    risk_score = 0.0

    # Reputation risk
    reputation = Map.get(ip_info, :reputation)

    risk_score =
      if reputation do
        rep_score = Map.get(reputation, :score, 0.0)
        blacklist_count = length(Map.get(reputation, :blacklists, []))

        risk_score = risk_score + (1.0 - rep_score) * 0.5

        risk_score =
          if blacklist_count > 0 do
            risk_score + min(blacklist_count * 0.2, 0.6)
          else
            risk_score
          end

        risk_score
      else
        risk_score
      end

    # Proxy/VPN risk
    risk_score =
      if Map.get(ip_info, :is_proxy, false) do
        risk_score + 0.2
      else
        risk_score
      end

    # TOR risk
    risk_score =
      if Map.get(ip_info, :is_tor, false) do
        risk_score + 0.5
      else
        risk_score
      end

    # Port/vulnerability risks from external data
    risk_score =
      if map_size(external_data) > 0 do
        port_risk = calculate_port_risk(Map.get(external_data, :open_ports, []))
        vuln_risk = calculate_vulnerability_risk(Map.get(external_data, :vulnerabilities, []))
        risk_score + port_risk + vuln_risk
      else
        risk_score
      end

    min(risk_score, 1.0)
  end

  @doc """
  Calculate comprehensive risk across all analyses.

  ## Examples

      iex> Assessment.comprehensive_risk(domain_analysis, ip_analyses, graph)
      %{
        overall_score: 0.42,
        level: :medium,
        factors: [...],
        breakdown: %{domain: 0.35, ip: 0.50, network: 0.40}
      }
  """
  @spec comprehensive_risk(map(), [map()], map()) :: risk_assessment()
  def comprehensive_risk(domain_analysis, ip_analyses, graph) do
    domain_score = Map.get(domain_analysis, :risk_score, 0.0)

    ip_scores = Enum.map(ip_analyses, fn ip -> Map.get(ip, :risk_score, 0.0) end)
    avg_ip_score = if Enum.empty?(ip_scores), do: 0.0, else: Enum.sum(ip_scores) / length(ip_scores)

    network_score = calculate_network_risk(graph)

    overall_score = (domain_score * 0.4 + avg_ip_score * 0.4 + network_score * 0.2)

    factors = [
      %{
        category: :domain,
        score: domain_score,
        description: "Domain configuration and certificates",
        severity: score_to_severity(domain_score)
      },
      %{
        category: :ip,
        score: avg_ip_score,
        description: "IP reputation and hosting",
        severity: score_to_severity(avg_ip_score)
      },
      %{
        category: :network,
        score: network_score,
        description: "Network topology and relationships",
        severity: score_to_severity(network_score)
      }
    ]

    %{
      overall_score: overall_score,
      level: score_to_risk_level(overall_score),
      factors: factors,
      breakdown: %{
        domain: domain_score,
        ip: avg_ip_score,
        network: network_score
      }
    }
  end

  @doc """
  Generate security recommendations based on analysis.

  ## Examples

      iex> Assessment.generate_recommendations(domain_analysis, ip_analyses)
      [
        "Enable DNSSEC for improved security",
        "Renew SSL certificate (expires in 15 days)",
        "Review open ports on 93.184.216.34"
      ]
  """
  @spec generate_recommendations(map(), [map()]) :: [String.t()]
  def generate_recommendations(domain_analysis, ip_analyses) do
    recommendations = []

    # Certificate recommendations
    recommendations =
      case Map.get(domain_analysis, :certificates) do
        [cert | _] ->
          cond do
            Map.get(cert, :is_expired, false) ->
              ["CRITICAL: SSL certificate is expired - renew immediately" | recommendations]

            Map.get(cert, :days_until_expiry, 999) < 30 ->
              days = Map.get(cert, :days_until_expiry)
              ["SSL certificate expires in #{days} days - schedule renewal" | recommendations]

            true ->
              recommendations
          end

        _ ->
          ["No SSL certificate found - implement HTTPS" | recommendations]
      end

    # DNSSEC recommendation
    dns = Map.get(domain_analysis, :dns, %{})

    recommendations =
      if not Map.get(dns, :dnssec_enabled, false) do
        ["Enable DNSSEC for improved DNS security" | recommendations]
      else
        recommendations
      end

    # Zone transfer recommendation
    recommendations =
      if Map.get(dns, :zone_transfer_vulnerable, false) do
        ["CRITICAL: Zone transfer enabled - disable AXFR immediately" | recommendations]
      else
        recommendations
      end

    # IP-based recommendations
    recommendations =
      Enum.reduce(ip_analyses, recommendations, fn ip_analysis, acc ->
        ip = Map.get(ip_analysis, :ip)

        # Blacklist warnings
        acc =
          case Map.get(ip_analysis, :reputation) do
            %{blacklists: [_ | _] = blacklists} ->
              ["IP #{ip} is blacklisted on #{Enum.join(blacklists, ", ")} - investigate and remediate" | acc]

            _ ->
              acc
          end

        # Open port warnings
        acc =
          case Map.get(ip_analysis, :ports, []) do
            ports when length(ports) > 10 ->
              ["Review excessive open ports (#{length(ports)}) on #{ip}" | acc]

            _ ->
              acc
          end

        acc
      end)

    # Subdomain recommendations
    subdomain_count = length(Map.get(dns, :subdomains, []))

    recommendations =
      if subdomain_count > 100 do
        ["High subdomain count (#{subdomain_count}) - audit for unauthorized subdomains" | recommendations]
      else
        recommendations
      end

    recommendations
    |> Enum.reverse()
    |> Enum.take(10)
  end

  @doc """
  Generate IP-specific recommendations.
  """
  @spec generate_ip_recommendations(map()) :: [String.t()]
  def generate_ip_recommendations(ip_analysis) do
    recommendations = []
    ip = Map.get(ip_analysis, :ip, "unknown")

    # Reputation warnings
    recommendations =
      case Map.get(ip_analysis, :reputation) do
        %{blacklists: [_ | _] = blacklists, risk_level: level} ->
          msg =
            "IP #{ip} blacklisted (#{level}): #{Enum.join(blacklists, ", ")} - immediate action required"

          [msg | recommendations]

        _ ->
          recommendations
      end

    # Vulnerability warnings
    recommendations =
      case Map.get(ip_analysis, :vulnerabilities, []) do
        [_ | _] = vulns ->
          ["#{length(vulns)} vulnerabilities detected on #{ip} - patch immediately" | recommendations]

        _ ->
          recommendations
      end

    # Proxy/TOR warnings
    recommendations =
      cond do
        Map.get(ip_analysis, :is_tor, false) ->
          ["IP #{ip} is a TOR exit node - high anonymity risk" | recommendations]

        Map.get(ip_analysis, :is_proxy, false) ->
          ["IP #{ip} is a proxy/VPN - verify legitimate use" | recommendations]

        true ->
          recommendations
      end

    Enum.reverse(recommendations)
  end

  @doc """
  Extract risk factors from IP analysis.
  """
  @spec extract_ip_risk_factors(map()) :: [risk_factor()]
  def extract_ip_risk_factors(ip_analysis) do
    factors = []

    # Reputation factor
    factors =
      case Map.get(ip_analysis, :reputation) do
        %{score: score, risk_level: level, blacklists: blacklists} ->
          [
            %{
              category: :reputation,
              score: 1.0 - score,
              description: "IP reputation (blacklists: #{length(blacklists)})",
              severity: level
            }
            | factors
          ]

        _ ->
          factors
      end

    # Geolocation factor
    factors =
      case Map.get(ip_analysis, :geolocation) do
        %{country_code: country} when country in ["CN", "RU", "KP", "IR"] ->
          [
            %{
              category: :geolocation,
              score: 0.3,
              description: "High-risk geolocation: #{country}",
              severity: :medium
            }
            | factors
          ]

        _ ->
          factors
      end

    Enum.reverse(factors)
  end

  # ===== PRIVATE FUNCTIONS =====

  defp calculate_certificate_risk(cert) do
    risk = 0.0

    # Expired certificate
    risk =
      if Map.get(cert, :is_expired, false) do
        risk + 0.5
      else
        risk
      end

    # Expiring soon
    days_until_expiry = Map.get(cert, :days_until_expiry)

    risk =
      if is_integer(days_until_expiry) do
        cond do
          days_until_expiry < 7 -> risk + 0.3
          days_until_expiry < 30 -> risk + 0.15
          true -> risk
        end
      else
        risk
      end

    risk
  end

  defp calculate_external_risk(external_data) do
    # Aggregate risk from external sources
    sources = Map.keys(external_data)

    risk =
      Enum.reduce(sources, 0.0, fn source, acc ->
        findings = Map.get(external_data, source, [])

        if is_list(findings) do
          high_risk_count =
            Enum.count(findings, fn finding ->
              Map.get(finding, :risk_level) in [:high, :critical]
            end)

          acc + min(high_risk_count * 0.1, 0.3)
        else
          acc
        end
      end)

    min(risk, 0.5)
  end

  defp calculate_port_risk(ports) when is_list(ports) do
    dangerous_ports = [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27017]

    open_dangerous =
      Enum.count(ports, fn port ->
        port_num = if is_map(port), do: Map.get(port, :port), else: port
        port_num in dangerous_ports
      end)

    min(open_dangerous * 0.1, 0.3)
  end

  defp calculate_port_risk(_), do: 0.0

  defp calculate_vulnerability_risk(vulns) when is_list(vulns) do
    min(length(vulns) * 0.15, 0.4)
  end

  defp calculate_vulnerability_risk(_), do: 0.0

  defp calculate_network_risk(graph) do
    stats = Map.get(graph, :statistics, %{})

    # High centralization = higher risk
    avg_degree = Map.get(stats, :average_degree, 0.0)
    density = Map.get(stats, :density, 0.0)

    risk =
      cond do
        avg_degree > 10 and density > 0.7 -> 0.4
        avg_degree > 5 and density > 0.5 -> 0.25
        true -> 0.1
      end

    risk
  end

  defp score_to_risk_level(score) when score < 0.2, do: :minimal
  defp score_to_risk_level(score) when score < 0.4, do: :low
  defp score_to_risk_level(score) when score < 0.6, do: :medium
  defp score_to_risk_level(score) when score < 0.8, do: :high
  defp score_to_risk_level(_), do: :critical

  defp score_to_severity(score) when score < 0.3, do: :low
  defp score_to_severity(score) when score < 0.6, do: :medium
  defp score_to_severity(score) when score < 0.8, do: :high
  defp score_to_severity(_), do: :critical
end

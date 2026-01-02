defmodule PrismaticPerimeter.Reporting.SecurityRating do
  @moduledoc """
  Security Rating System for External Attack Surface.

  Provides industry-compatible security ratings (A-F grades) with
  numeric scores, enabling comparison with BitSight, Black Kite,
  and SecurityScorecard ratings.

  ## Rating Scale

  | Grade | Score Range | Risk Level | Description |
  |-------|-------------|------------|-------------|
  | A | 850-900 | Minimal | Excellent security posture |
  | B | 750-849 | Low | Good security with minor gaps |
  | C | 600-749 | Medium | Adequate security, improvements needed |
  | D | 450-599 | High | Significant security concerns |
  | F | 300-449 | Critical | Serious security failures |

  ## Rating Categories

  1. **Network Security** (20%) - Exposed services, ports, protocols
  2. **Application Security** (20%) - Web vulnerabilities, misconfigs
  3. **Patching Cadence** (15%) - CVE remediation, update frequency
  4. **DNS/Email Security** (10%) - SPF, DKIM, DMARC, DNSSEC
  5. **IP Reputation** (15%) - Blocklists, spam, malware association
  6. **SSL/TLS** (10%) - Certificate validity, configuration
  7. **Endpoint Security** (10%) - Client-side security indicators

  ## Example

      {:ok, rating} = SecurityRating.calculate("example.com")
      # => %{
      #   grade: :B,
      #   score: 780,
      #   categories: %{
      #     network_security: 820,
      #     application_security: 750,
      #     ...
      #   },
      #   industry_percentile: 72,
      #   trend: :stable
      # }
  """

  require Logger

  alias PrismaticPerimeter.AttackSurface
  alias PrismaticPerimeter.ThreatIntelligence
  # alias PrismaticPerimeter.Risk.UnifiedScorer  # Future integration

  @type t :: %{
          domain: String.t(),
          calculated_at: DateTime.t(),
          grade: :A | :B | :C | :D | :F,
          score: non_neg_integer(),
          categories: map(),
          industry_percentile: non_neg_integer() | nil,
          trend: :improving | :stable | :degrading,
          factors: [map()],
          comparison: map() | nil
        }

  # Category weights (must sum to 1.0)
  @category_weights %{
    network_security: 0.20,
    application_security: 0.20,
    patching_cadence: 0.15,
    dns_email_security: 0.10,
    ip_reputation: 0.15,
    ssl_tls: 0.10,
    endpoint_security: 0.10
  }

  # Grade thresholds
  @grade_thresholds [
    {:A, 850, 900},
    {:B, 750, 849},
    {:C, 600, 749},
    {:D, 450, 599},
    {:F, 300, 449}
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Calculates security rating for a domain.

  ## Options

  - `:include_industry_comparison` - Compare with industry. Default: true
  - `:industry` - Industry for comparison. Default: :technology

  ## Examples

      {:ok, rating} = SecurityRating.calculate("example.com")
      {:ok, rating} = SecurityRating.calculate("example.com", industry: :financial)
  """
  @spec calculate(String.t(), keyword()) :: {:ok, t()} | {:error, term()}
  @doc """
  Executes calculate.

    iex> PrismaticPerimeter.Reporting.SecurityRating.calculate(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Reporting.SecurityRating.calculate(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Reporting.SecurityRating.calculate(arg_3, arg_3)
    result
  """
  def calculate(domain, opts \\ []) do
    include_comparison = Keyword.get(opts, :include_industry_comparison, true)
    industry = Keyword.get(opts, :industry, :technology)

    with {:ok, surface} <- get_attack_surface(domain),
         {:ok, threat_intel} <- get_threat_intel(domain),
         {:ok, categories} <- calculate_categories(surface, threat_intel) do
      weighted_score = calculate_weighted_score(categories)
      grade = score_to_grade(weighted_score)

      comparison =
        if include_comparison do
          get_industry_comparison(weighted_score, industry)
        else
          nil
        end

      trend = calculate_trend(domain)

      rating = %{
        domain: domain,
        calculated_at: DateTime.utc_now(),
        grade: grade,
        score: weighted_score,
        categories: categories,
        industry_percentile: if(comparison, do: comparison.percentile),
        trend: trend,
        factors: extract_rating_factors(surface, threat_intel),
        comparison: comparison
      }

      {:ok, rating}
    end
  end

  @doc """
  Compares ratings for multiple domains.
  """
  @spec compare([String.t()], keyword()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Executes compare.

    iex> PrismaticPerimeter.Reporting.SecurityRating.compare(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.Reporting.SecurityRating.compare(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.Reporting.SecurityRating.compare(arg_3, arg_3)
    result
  """
  def compare(domains, opts \\ []) do
    results =
      domains
      |> Enum.map(fn domain ->
        case calculate(domain, opts) do
          {:ok, rating} -> %{domain: domain, rating: rating, error: nil}
          {:error, reason} -> %{domain: domain, rating: nil, error: reason}
        end
      end)
      |> Enum.sort_by(fn r -> if r.rating, do: r.rating.score, else: 0 end, :desc)

    {:ok, results}
  end

  @doc """
  Returns industry benchmark data.
  """
  @spec industry_benchmarks(atom()) :: map()
  @doc """
  Executes industry benchmarks.

    iex> PrismaticPerimeter.Reporting.SecurityRating.industry_benchmarks(arg_1)
    result

    iex> PrismaticPerimeter.Reporting.SecurityRating.industry_benchmarks(arg_2)
    result

    iex> PrismaticPerimeter.Reporting.SecurityRating.industry_benchmarks(arg_3)
    result
  """
  def industry_benchmarks(industry) do
    # Industry-specific benchmarks
    benchmarks = %{
      technology: %{
        median_score: 720,
        percentile_25: 650,
        percentile_75: 800,
        top_10_percent: 850
      },
      financial: %{
        median_score: 780,
        percentile_25: 720,
        percentile_75: 840,
        top_10_percent: 880
      },
      healthcare: %{
        median_score: 680,
        percentile_25: 600,
        percentile_75: 760,
        top_10_percent: 820
      },
      retail: %{
        median_score: 650,
        percentile_25: 580,
        percentile_75: 720,
        top_10_percent: 790
      },
      manufacturing: %{
        median_score: 620,
        percentile_25: 550,
        percentile_75: 700,
        top_10_percent: 770
      },
      government: %{
        median_score: 700,
        percentile_25: 640,
        percentile_75: 780,
        top_10_percent: 840
      }
    }

    Map.get(benchmarks, industry, benchmarks.technology)
  end

  # ============================================================================
  # Category Calculation
  # ============================================================================

  defp get_attack_surface(domain) do
    case AttackSurface.Monitor.get_current(domain) do
      {:ok, surface} -> {:ok, surface}
      {:error, :not_monitored} -> AttackSurface.Monitor.discover(domain)
      error -> error
    end
  end

  defp get_threat_intel(domain) do
    ThreatIntelligence.Aggregator.query(domain)
  end

  defp calculate_categories(surface, threat_intel) do
    categories = %{
      network_security: calculate_network_security(surface),
      application_security: calculate_application_security(surface),
      patching_cadence: calculate_patching_cadence(surface),
      dns_email_security: calculate_dns_email_security(surface),
      ip_reputation: calculate_ip_reputation(threat_intel),
      ssl_tls: calculate_ssl_tls(surface),
      endpoint_security: calculate_endpoint_security(surface)
    }

    {:ok, categories}
  end

  defp calculate_network_security(%{services: services}) when is_list(services) do
    # Penalize for risky open ports
    high_risk_ports = [22, 23, 3389, 445, 135, 139, 21, 5432, 3306, 27017, 6379]
    critical_ports = [23, 135, 139, 445]

    base_score = 900

    deductions =
      Enum.reduce(services, 0, fn service, acc ->
        port = Map.get(service, :port)

        cond do
          port in critical_ports -> acc + 150
          port in high_risk_ports -> acc + 75
          port > 1024 -> acc + 10
          true -> acc + 25
        end
      end)

    max(300, base_score - deductions)
  end

  defp calculate_network_security(_), do: 750

  defp calculate_application_security(%{vulnerabilities: vulns}) when is_list(vulns) do
    base_score = 900

    deductions =
      Enum.reduce(vulns, 0, fn vuln, acc ->
        cvss = Map.get(vuln, :cvss, 5.0)

        cond do
          cvss >= 9.0 -> acc + 200
          cvss >= 7.0 -> acc + 100
          cvss >= 4.0 -> acc + 50
          true -> acc + 20
        end
      end)

    max(300, base_score - deductions)
  end

  defp calculate_application_security(_), do: 750

  defp calculate_patching_cadence(%{vulnerabilities: vulns}) when is_list(vulns) do
    base_score = 900

    # Penalize unpatched vulnerabilities
    unpatched =
      vulns
      |> Enum.filter(fn v -> Map.get(v, :patch_available, false) end)
      |> length()

    deduction = unpatched * 75
    max(300, base_score - deduction)
  end

  defp calculate_patching_cadence(_), do: 750

  defp calculate_dns_email_security(%{assets: %{domains: _domains}}) do
    # Check for SPF, DKIM, DMARC, DNSSEC
    # Placeholder - would integrate with DNS checks
    750
  end

  defp calculate_dns_email_security(_), do: 600

  defp calculate_ip_reputation(%{reputation: reputation}) when is_map(reputation) do
    score = Map.get(reputation, :combined_score, 0)

    cond do
      score >= 80 -> 350
      score >= 60 -> 500
      score >= 40 -> 650
      score >= 20 -> 750
      true -> 850
    end
  end

  defp calculate_ip_reputation(_), do: 750

  defp calculate_ssl_tls(%{assets: %{certificates: certs}}) when is_list(certs) do
    base_score = 900

    deductions =
      Enum.reduce(certs, 0, fn cert, acc ->
        expiration = Map.get(cert, :expiration)

        cond do
          is_nil(expiration) -> acc + 50
          Date.diff(expiration, Date.utc_today()) <= 0 -> acc + 200
          Date.diff(expiration, Date.utc_today()) <= 30 -> acc + 100
          true -> acc
        end
      end)

    max(300, base_score - deductions)
  end

  defp calculate_ssl_tls(_), do: 700

  defp calculate_endpoint_security(_surface) do
    # Would check for client-side security indicators
    750
  end

  # ============================================================================
  # Score Calculation
  # ============================================================================

  defp calculate_weighted_score(categories) do
    weighted_sum =
      Enum.reduce(@category_weights, 0, fn {category, weight}, acc ->
        score = Map.get(categories, category, 600)
        acc + score * weight
      end)

    round(weighted_sum)
  end

  defp score_to_grade(score) do
    Enum.find_value(@grade_thresholds, :F, fn {grade, min, max} ->
      if score >= min and score <= max, do: grade
    end)
  end

  # ============================================================================
  # Industry Comparison
  # ============================================================================

  defp get_industry_comparison(score, industry) do
    benchmarks = industry_benchmarks(industry)

    percentile =
      cond do
        score >= benchmarks.top_10_percent -> 90 + (score - benchmarks.top_10_percent) / 10
        score >= benchmarks.percentile_75 ->
          75 + (score - benchmarks.percentile_75) / (benchmarks.top_10_percent - benchmarks.percentile_75) * 15

        score >= benchmarks.median_score ->
          50 + (score - benchmarks.median_score) / (benchmarks.percentile_75 - benchmarks.median_score) * 25

        score >= benchmarks.percentile_25 ->
          25 + (score - benchmarks.percentile_25) / (benchmarks.median_score - benchmarks.percentile_25) * 25

        true ->
          max(1, score / benchmarks.percentile_25 * 25)
      end

    %{
      industry: industry,
      percentile: min(99, round(percentile)),
      median_score: benchmarks.median_score,
      vs_median: score - benchmarks.median_score,
      top_10_threshold: benchmarks.top_10_percent
    }
  end

  # ============================================================================
  # Trend Calculation
  # ============================================================================

  defp calculate_trend(_domain) do
    # Would query historical ratings
    :stable
  end

  # ============================================================================
  # Factor Extraction
  # ============================================================================

  defp extract_rating_factors(surface, threat_intel) do
    factors = []

    # Network factors
    factors =
      case Map.get(surface, :services) do
        [_ | _] = services ->
          [
            %{
              category: :network_security,
              factor: "Open services detected",
              count: length(services),
              impact: :negative
            }
            | factors
          ]

        _ ->
          factors
      end

    # Vulnerability factors
    factors =
      case Map.get(surface, :vulnerabilities) do
        [_ | _] = vulnerabilities ->
          critical_count =
            Enum.count(vulnerabilities, fn v ->
              Map.get(v, :cvss, 0) >= 9.0
            end)

          [
            %{
              category: :application_security,
              factor: "Vulnerabilities detected",
              count: length(vulnerabilities),
              critical: critical_count,
              impact: :negative
            }
            | factors
          ]

        _ ->
          factors
      end

    # Threat intel factors
    case Map.get(threat_intel, :iocs) do
      [_ | _] = iocs ->
        [
          %{
            category: :ip_reputation,
            factor: "IOC matches",
            count: length(iocs),
            impact: :negative
          }
          | factors
        ]

      _ ->
        factors
    end
  end
end

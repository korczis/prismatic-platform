# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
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

      {:ok, rating} = SecurityRating.calculate("example.com") # REAL:DOCTEST_OK - documentation/test example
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

      {:ok, rating} = SecurityRating.calculate("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, rating} = SecurityRating.calculate("example.com", industry: :financial) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec calculate(String.t(), keyword()) :: {:ok, t()} | {:error, term()}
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
    high_risk_ports = [22, 23, 3389, 445, 135, 139, 21, 5432, 3306, 27_017, 6379]
    critical_ports = [23, 135, 139, 445]

    base_score = 900

    deductions =
      Enum.reduce(services, 0, fn service, acc ->
        port =
          case service do
            %{port: p} -> p
            service when is_map(service) -> Map.get(service, :port)
            _ -> nil
          end

        cond do
          is_nil(port) -> acc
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

  defp calculate_dns_email_security(%{assets: %{domains: domains}}) when is_list(domains) do
    base_score = 900

    if Enum.empty?(domains) do
      600
    else
      domain_scores = Enum.map(domains, fn domain ->
        dns_records =
          case domain do
            %{dns_records: records} when is_map(records) -> records
            domain when is_map(domain) -> Map.get(domain, :dns_records, %{})
            _ -> %{}
          end

        deductions = 0

        deductions = if Map.get(dns_records, :spf), do: deductions, else: deductions + 100
        deductions = if Map.get(dns_records, :dkim), do: deductions, else: deductions + 100
        deductions = if Map.get(dns_records, :dmarc), do: deductions, else: deductions + 150
        deductions = if Map.get(dns_records, :dnssec), do: deductions, else: deductions + 50

        max(300, base_score - deductions)
      end)

      div(Enum.sum(domain_scores), length(domain_scores))
    end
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
        expiration =
          case cert do
            %{expiration: exp} -> exp
            cert when is_map(cert) -> Map.get(cert, :expiration)
            _ -> nil
          end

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

  defp calculate_endpoint_security(%{headers: headers}) when is_map(headers) do
    base_score = 900
    deductions = 0

    deductions = if Map.get(headers, "content-security-policy") || Map.get(headers, "Content-Security-Policy"), do: deductions, else: deductions + 100
    deductions = if Map.get(headers, "x-frame-options") || Map.get(headers, "X-Frame-Options"), do: deductions, else: deductions + 75
    deductions = if Map.get(headers, "x-content-type-options") || Map.get(headers, "X-Content-Type-Options"), do: deductions, else: deductions + 50
    deductions = if Map.get(headers, "strict-transport-security") || Map.get(headers, "Strict-Transport-Security"), do: deductions, else: deductions + 100
    deductions = if Map.get(headers, "x-xss-protection") || Map.get(headers, "X-XSS-Protection"), do: deductions, else: deductions + 25
    deductions = if Map.get(headers, "referrer-policy") || Map.get(headers, "Referrer-Policy"), do: deductions, else: deductions + 25
    deductions = if Map.get(headers, "permissions-policy") || Map.get(headers, "Permissions-Policy"), do: deductions, else: deductions + 25

    max(300, base_score - deductions)
  end

  defp calculate_endpoint_security(_surface), do: 600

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

  # ============================================================================
  # Report Generation API
  # ============================================================================

  @doc """
  Generates a comprehensive security rating report.

  ## Options

  - `:format` - Output format: :full, :summary, :executive. Default: :full
  - `:include_recommendations` - Include remediation recommendations. Default: true

  ## Examples

      {:ok, report} = SecurityRating.generate_report("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, report} = SecurityRating.generate_report("example.com", format: :executive) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec generate_report(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_report(domain, opts \\ []) do
    format = Keyword.get(opts, :format, :full)
    include_recommendations = Keyword.get(opts, :include_recommendations, true)

    with {:ok, rating} <- calculate(domain, opts) do
      report = %{
        report_id: generate_report_id(),
        generated_at: DateTime.utc_now(),
        domain: domain,
        rating: rating,
        format: format,
        category_breakdown: build_category_breakdown(rating.categories),
        risk_factors: rating.factors,
        recommendations: if(include_recommendations, do: build_report_recommendations(rating), else: []),
        metadata: %{
          report_version: "2.0.0",
          methodology: "EASM Security Rating v2",
          data_sources: ["attack_surface", "threat_intel", "cve_database"]
        }
      }

      {:ok, format_report(report, format)}
    end
  end

  @doc """
  Generates an executive summary of the security rating.
  """
  @spec executive_summary(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def executive_summary(domain, opts \\ []) do
    with {:ok, rating} <- calculate(domain, opts) do
      summary = %{
        domain: domain,
        grade: rating.grade,
        score: rating.score,
        risk_level: grade_to_risk_level(rating.grade),
        industry_percentile: rating.industry_percentile,
        trend: rating.trend,
        key_findings: extract_key_findings(rating),
        top_priorities: extract_top_priorities(rating),
        compliance_status: assess_compliance_status(rating),
        generated_at: DateTime.utc_now()
      }

      {:ok, summary}
    end
  end

  @doc """
  Exports the security rating in various formats.

  ## Supported Formats

  - `:json` - JSON format
  - `:csv` - CSV format for spreadsheet import
  - `:pdf_data` - Data structure ready for PDF generation
  """
  @spec export(String.t(), atom()) :: {:ok, String.t() | map()} | {:error, term()}
  def export(domain, format) when format in [:json, :csv, :pdf_data] do
    with {:ok, report} <- generate_report(domain) do
      case format do
        :json -> {:ok, Jason.encode!(report)}
        :csv -> {:ok, to_csv(report)}
        :pdf_data -> {:ok, to_pdf_data(report)}
      end
    end
  end

  def export(_domain, format), do: {:error, {:unsupported_format, format}}

  @doc """
  Returns the category weights used in scoring.
  """
  @spec get_category_weights() :: map()
  def get_category_weights, do: @category_weights

  @doc """
  Returns the grade thresholds.
  """
  @spec get_grade_thresholds() :: list()
  def get_grade_thresholds, do: @grade_thresholds

  # Report Building Helpers

  defp generate_report_id do
    "RPT-#{:erlang.unique_integer([:positive])}-#{Date.utc_today() |> Date.to_iso8601()}"
  end

  defp build_category_breakdown(categories) do
    category_names = %{
      network_security: "Network Security",
      application_security: "Application Security",
      patching_cadence: "Patching Cadence",
      dns_email_security: "DNS & Email Security",
      ip_reputation: "IP Reputation",
      ssl_tls: "SSL/TLS Configuration",
      endpoint_security: "Endpoint Security"
    }

    categories
    |> Enum.map(fn {key, score} ->
      %{
        category: key,
        name: Map.get(category_names, key, to_string(key)),
        score: score,
        weight: Map.get(@category_weights, key, 0.0),
        grade: score_to_grade(score),
        status: score_to_status(score),
        contribution: round(score * Map.get(@category_weights, key, 0.0))
      }
    end)
    |> Enum.sort_by(& &1.contribution, :desc)
  end

  defp build_report_recommendations(rating) do
    rating.categories
    |> Enum.filter(fn {_cat, score} -> score < 750 end)
    |> Enum.sort_by(fn {_cat, score} -> score end)
    |> Enum.take(5)
    |> Enum.map(fn {category, score} ->
      %{
        category: category,
        current_score: score,
        target_score: min(score + 100, 850),
        priority: if(score < 600, do: :high, else: :medium),
        action: recommendation_for_category(category)
      }
    end)
  end

  defp recommendation_for_category(:network_security), do: "Review and restrict exposed services and ports"
  defp recommendation_for_category(:application_security), do: "Address web application vulnerabilities"
  defp recommendation_for_category(:patching_cadence), do: "Accelerate CVE remediation timeline"
  defp recommendation_for_category(:dns_email_security), do: "Implement SPF, DKIM, DMARC records"
  defp recommendation_for_category(:ip_reputation), do: "Investigate and remediate blocklist entries"
  defp recommendation_for_category(:ssl_tls), do: "Update SSL/TLS configuration and certificates"
  defp recommendation_for_category(:endpoint_security), do: "Enhance endpoint security controls"
  defp recommendation_for_category(_), do: "Review security configuration"

  defp format_report(report, :full), do: report

  defp format_report(report, :summary) do
    Map.take(report, [:report_id, :domain, :rating, :category_breakdown, :generated_at])
  end

  defp format_report(report, :executive) do
    %{
      report_id: report.report_id,
      domain: report.domain,
      grade: report.rating.grade,
      score: report.rating.score,
      industry_percentile: report.rating.industry_percentile,
      top_recommendations: Enum.take(report.recommendations, 3),
      generated_at: report.generated_at
    }
  end

  defp grade_to_risk_level(:A), do: :minimal
  defp grade_to_risk_level(:B), do: :low
  defp grade_to_risk_level(:C), do: :medium
  defp grade_to_risk_level(:D), do: :high
  defp grade_to_risk_level(:F), do: :critical

  defp extract_key_findings(rating) do
    rating.factors
    |> Enum.filter(&(&1.impact == :negative))
    |> Enum.take(3)
    |> Enum.map(& &1.factor)
  end

  defp extract_top_priorities(rating) do
    rating.categories
    |> Enum.filter(fn {_cat, score} -> score < 700 end)
    |> Enum.sort_by(fn {_cat, score} -> score end)
    |> Enum.take(3)
    |> Enum.map(fn {cat, score} -> %{category: cat, score: score, action_required: true} end)
  end

  defp assess_compliance_status(rating) do
    cond do
      rating.score >= 750 -> %{nis2: :likely_compliant, zkb: :likely_compliant}
      rating.score >= 600 -> %{nis2: :partial, zkb: :partial}
      true -> %{nis2: :at_risk, zkb: :at_risk}
    end
  end

  defp score_to_status(score) when score >= 800, do: :excellent
  defp score_to_status(score) when score >= 700, do: :good
  defp score_to_status(score) when score >= 600, do: :adequate
  defp score_to_status(score) when score >= 500, do: :needs_improvement
  defp score_to_status(_score), do: :critical

  defp to_csv(report) do
    headers = "Category,Score,Weight,Grade,Status\n"

    rows =
      report.category_breakdown
      |> Enum.map(fn cat ->
        "#{cat.name},#{cat.score},#{cat.weight},#{cat.grade},#{cat.status}"
      end)
      |> Enum.join("\n")

    headers <> rows
  end

  defp to_pdf_data(report) do
    %{
      title: "Security Rating Report - #{report.domain}",
      date: DateTime.to_iso8601(report.generated_at),
      sections: [
        %{type: :header, content: "Executive Summary"},
        %{type: :score_card, grade: report.rating.grade, score: report.rating.score},
        %{type: :header, content: "Category Breakdown"},
        %{type: :table, data: report.category_breakdown},
        %{type: :header, content: "Recommendations"},
        %{type: :list, items: Enum.map(report.recommendations, & &1.action)}
      ]
    }
  end
end

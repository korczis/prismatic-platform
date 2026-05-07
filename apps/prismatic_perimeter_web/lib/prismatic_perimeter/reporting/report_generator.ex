# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Reporting.ReportGenerator do
  @moduledoc """
  Comprehensive Report Generation for External Attack Surface Management.

  Generates compliance reports, security assessments, and executive summaries
  in multiple formats (HTML, PDF, JSON) for EASM findings.

  ## Report Types

  - `:executive_summary` - High-level overview for leadership
  - `:technical_detail` - Detailed findings for security teams
  - `:compliance_audit` - Regulatory compliance documentation (NIS2/ZKB)
  - `:third_party_risk` - Third-party risk assessment report

  ## Formats

  - `:json` - JSON data structure (default)
  - `:html` - HTML report with styling
  - `:pdf` - PDF document (placeholder)

  ## Example

      {:ok, report} = ReportGenerator.generate("example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :compliance_audit,
        format: :json,
        frameworks: [:nis2, :zkb_264_2025]
      )
  """

  require Logger

  alias PrismaticPerimeterWeb.AttackSurface
  alias PrismaticPerimeterWeb.Compliance.Assessor
  alias PrismaticPerimeterWeb.Reporting.AuditSigner
  alias PrismaticPerimeterWeb.Reporting.EvidencePackager
  alias PrismaticPerimeterWeb.Reporting.PDFGenerator
  alias PrismaticPerimeterWeb.Reporting.SecurityRating
  alias PrismaticPerimeterWeb.ThreatIntelligence

  @type report_type :: :executive_summary | :technical_detail | :compliance_audit | :third_party_risk
  @type report_format :: :json | :html | :pdf
  @type report_opts :: keyword()

  @type report :: %{
          id: String.t(),
          domain: String.t(),
          type: report_type(),
          format: report_format(),
          generated_at: DateTime.t(),
          content: map(),
          metadata: map()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Generates a report for a domain.

  ## Options

  - `:type` - Report type. Default: `:executive_summary`
  - `:format` - Output format. Default: `:json`
  - `:frameworks` - Compliance frameworks (for compliance_audit). Default: `[:nis2, :zkb_264_2025]`
  - `:include_recommendations` - Include recommendations. Default: true
  - `:language` - Report language (:en, :cs). Default: :en
  - `:tenant_id` - Tenant context for multi-tenant isolation

  ## Examples

      {:ok, report} = ReportGenerator.generate("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, report} = ReportGenerator.generate("example.com", type: :technical_detail) # REAL:DOCTEST_OK - documentation/test example
      {:ok, report} = ReportGenerator.generate("example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :compliance_audit,
        format: :html,
        frameworks: [:nis2]
      )
  """
  @spec generate(String.t(), report_opts()) :: {:ok, report()} | {:error, term()}
  def generate(domain, opts \\ []) do
    # Validate input domain
    with :ok <- validate_domain(domain),
         :ok <- validate_opts(opts) do
      do_generate(domain, opts)
    else
      {:error, _reason} = error -> error
    end
  end

  defp do_generate(domain, opts) do
    report_type = Keyword.get(opts, :type, :executive_summary)
    format = Keyword.get(opts, :format, :json)

    :telemetry.execute(
      [:prismatic_perimeter, :reporting, :generate, :start],
      %{system_time: System.system_time()},
      %{domain: domain, type: report_type, format: format}
    )

    start_time = System.monotonic_time(:millisecond)

    with {:ok, content} <- generate_content(domain, report_type, opts),
         {:ok, formatted} <- format_output(content, format, report_type, opts) do
      report = %{
        id: generate_report_id(),
        domain: domain,
        type: report_type,
        format: format,
        generated_at: DateTime.utc_now(),
        content: formatted,
        metadata: %{
          generation_time_ms: System.monotonic_time(:millisecond) - start_time,
          frameworks: Keyword.get(opts, :frameworks, []),
          language: Keyword.get(opts, :language, :en),
          version: "1.0.0"
        }
      }

      :telemetry.execute(
        [:prismatic_perimeter, :reporting, :generate, :stop],
        %{duration: System.monotonic_time(:millisecond) - start_time},
        %{domain: domain, type: report_type, format: format}
      )

      {:ok, report}
    else
      {:error, reason} = error ->
        Logger.error("[ReportGenerator] Failed to generate report for #{domain}: #{inspect(reason)}")
        error
    end
  end

  # ============================================================================
  # Input Validation
  # ============================================================================

  defp validate_domain(domain) when is_binary(domain) and byte_size(domain) > 0, do: :ok
  defp validate_domain(domain) when is_binary(domain), do: {:error, :empty_domain}
  defp validate_domain(_), do: {:error, :invalid_domain_type}

  defp validate_opts(opts) when is_list(opts), do: :ok
  defp validate_opts(_), do: {:error, :invalid_opts_type}

  @doc """
  Lists available report types with descriptions.
  """
  @spec list_report_types() :: [map()]
  def list_report_types do
    [
      %{
        type: :executive_summary,
        name: "Executive Summary",
        description: "High-level overview for leadership",
        audience: "C-suite, Board"
      },
      %{
        type: :technical_detail,
        name: "Technical Detail Report",
        description: "Detailed findings for security teams",
        audience: "Security Operations, IT"
      },
      %{
        type: :compliance_audit,
        name: "Compliance Audit Report",
        description: "Regulatory compliance documentation",
        audience: "Compliance, Legal, Auditors"
      },
      %{
        type: :third_party_risk,
        name: "Third-Party Risk Assessment",
        description: "Vendor/supplier security assessment",
        audience: "Procurement, Risk Management"
      }
    ]
  end

  @doc """
  Lists supported output formats.
  """
  @spec list_formats() :: [atom()]
  def list_formats, do: [:json, :html, :pdf]

  @doc """
  Generates a comprehensive audit package with PDF report and evidence.

  Creates a complete audit artifact package including:
  - PDF/A-3 compliant report
  - Cryptographically signed evidence package
  - Chain of custody documentation
  - Deterministic replay capability

  ## Options

  All options from `generate/2` plus:
  - `:pdf_a` - Generate PDF/A-3 compliant document. Default: `true`
  - `:sign_pdf` - Digitally sign the PDF. Default: `true`
  - `:sign_evidence` - Sign evidence package. Default: `true`
  - `:include_replay` - Include replay capability. Default: `true`

  ## Example

      {:ok, audit_package} = ReportGenerator.generate_audit_package("example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :compliance_audit,
        frameworks: [:nis2, :zkb_264_2025],
        language: :cs,
        classification: :confidential
      )

      # Save audit artifacts
      File.write!("audit_report.pdf", audit_package.pdf_data)
      {:ok, _} = EvidencePackager.export(audit_package.evidence_package,
        path: "audit_evidence.tar.gz"
      )
  """
  @spec generate_audit_package(String.t(), report_opts()) :: {:ok, map()} | {:error, term()}
  def generate_audit_package(domain, opts \\ []) do
    # Set audit-specific defaults
    audit_opts = Keyword.merge(opts, [
      format: :pdf,
      pdf_a: true,
      sign_pdf: true,
      include_evidence: true,
      sign_evidence: true
    ])

    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic_perimeter, :reporting, :audit_package, :start],
      %{system_time: System.system_time()},
      %{domain: domain, type: Keyword.get(opts, :type, :compliance_audit)}
    )

    with {:ok, report} <- generate(domain, audit_opts),
         {:ok, replay} <- maybe_create_replay(report, audit_opts),
         {:ok, audit_signature} <- create_audit_signature(report, audit_opts) do

      audit_package = %{
        package_id: generate_audit_package_id(domain),
        domain: domain,
        created_at: DateTime.utc_now(),
        report: report,
        pdf_data: report.content.pdf_data,
        pdf_hash: report.content.pdf_hash,
        evidence_package: report.content.evidence_package,
        replay_capability: replay,
        audit_signature: audit_signature,
        metadata: %{
          generation_time_ms: System.monotonic_time(:millisecond) - start_time,
          report_type: report.type,
          language: Keyword.get(opts, :language, :en),
          classification: Keyword.get(opts, :classification, :public),
          frameworks: Keyword.get(opts, :frameworks, [])
        }
      }

      :telemetry.execute(
        [:prismatic_perimeter, :reporting, :audit_package, :stop],
        %{duration: System.monotonic_time(:millisecond) - start_time},
        %{domain: domain, package_id: audit_package.package_id}
      )

      {:ok, audit_package}
    else
      {:error, reason} = error ->
        Logger.error("[ReportGenerator] Failed to generate audit package: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Batch generates multiple reports efficiently.

  ## Example

      domains = ["example1.com", "example2.com", "example3.com"]

      {:ok, reports} = ReportGenerator.batch_generate(domains,
        type: :executive_summary,
        format: :pdf
      )
  """
  @spec batch_generate([String.t()], report_opts()) :: {:ok, [report()]} | {:error, term()}
  def batch_generate(domains, opts \\ []) when is_list(domains) do
    format = Keyword.get(opts, :format, :json)

    if format == :pdf do
      # Use PDFGenerator batch processing for efficiency
      batch_generate_pdf(domains, opts)
    else
      # Standard parallel generation
      batch_generate_standard(domains, opts)
    end
  end

  defp batch_generate_standard(domains, opts) do
    results =
      domains
      |> Task.async_stream(
        fn domain ->
          generate(domain, opts)
        end,
        max_concurrency: 5,
        timeout: 60_000
      )
      |> Enum.map(fn
        {:ok, {:ok, report}} -> {:ok, report}
        {:ok, error} -> error
        {:exit, reason} -> {:error, {:task_failed, reason}}
      end)

    # Check if all succeeded
    case Enum.find(results, &match?({:error, _}, &1)) do
      nil ->
        reports = Enum.map(results, &elem(&1, 1))
        {:ok, reports}

      error ->
        error
    end
  end

  defp batch_generate_pdf(domains, opts) do
    # First generate all content
    with {:ok, contents} <- batch_generate_contents(domains, opts),
         {:ok, pdf_results} <- PDFGenerator.batch_generate(
           Enum.map(contents, fn content ->
             {content, [
               template: Keyword.get(opts, :type, :executive_summary),
               language: Keyword.get(opts, :language, :en),
               sign: Keyword.get(opts, :sign_pdf, false)
             ]}
           end)
         ) do

      reports =
        Enum.zip(domains, pdf_results)
        |> Enum.map(fn {domain, pdf_result} ->
          %{
            id: pdf_result.report_id,
            domain: domain,
            type: Keyword.get(opts, :type, :executive_summary),
            format: :pdf,
            generated_at: DateTime.utc_now(),
            content: pdf_result,
            metadata: pdf_result.metadata
          }
        end)

      {:ok, reports}
    end
  end

  defp batch_generate_contents(domains, opts) do
    report_type = Keyword.get(opts, :type, :executive_summary)

    contents =
      domains
      |> Task.async_stream(
        fn domain ->
          generate_content(domain, report_type, opts)
        end,
        max_concurrency: 5,
        timeout: 30_000
      )
      |> Enum.map(fn
        {:ok, {:ok, content}} -> {:ok, content}
        {:ok, error} -> error
        {:exit, reason} -> {:error, {:task_failed, reason}}
      end)

    case Enum.find(contents, &match?({:error, _}, &1)) do
      nil ->
        {:ok, Enum.map(contents, &elem(&1, 1))}

      error ->
        error
    end
  end

  defp maybe_create_replay(%{content: %{evidence_package: nil}}, _opts), do: {:ok, nil}

  defp maybe_create_replay(%{content: %{evidence_package: evidence_package}}, opts) do
    if Keyword.get(opts, :include_replay, true) do
      EvidencePackager.create_replay(evidence_package)
    else
      {:ok, nil}
    end
  end

  defp maybe_create_replay(_, _), do: {:ok, nil}

  defp create_audit_signature(report, opts) do
    if Keyword.get(opts, :create_audit_signature, true) do
      # Create comprehensive audit signature
      audit_data = %{
        report_id: report.id,
        domain: report.domain,
        type: report.type,
        generated_at: report.generated_at,
        content_hash: calculate_content_hash(report.content)
      }

      AuditSigner.sign_data(
        Jason.encode!(audit_data),
        algorithm: :rsa,
        timestamp: true
      )
    else
      {:ok, nil}
    end
  end

  defp generate_audit_package_id(domain) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:microsecond)
    hash = :crypto.hash(:md5, domain) |> Base.encode16(case: :lower) |> String.slice(0..7)
    "audit_#{hash}_#{timestamp}"
  end

  defp calculate_content_hash(content) when is_map(content) do
    content
    |> Jason.encode!()
    |> (&:crypto.hash(:sha256, &1)).()
    |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # Content Generation
  # ============================================================================

  defp generate_content(domain, :executive_summary, opts) do
    with {:ok, rating} <- SecurityRating.calculate(domain, opts),
         {:ok, surface} <- get_attack_surface(domain),
         {:ok, threat_intel} <- get_threat_intel(domain) do
      content = %{
        overview: %{
          domain: domain,
          security_grade: rating.grade,
          security_score: rating.score,
          industry_percentile: rating.industry_percentile,
          trend: rating.trend,
          assessed_at: DateTime.utc_now()
        },
        key_metrics: %{
          total_assets: count_assets(surface),
          exposed_services: count_services(surface),
          vulnerabilities_found: count_vulnerabilities(surface),
          threat_indicators: count_iocs(threat_intel)
        },
        risk_summary: %{
          level: score_to_risk_level(rating.score),
          top_concerns: extract_top_concerns(rating, surface),
          positive_factors: extract_positive_factors(rating)
        },
        category_breakdown: format_category_breakdown(rating.categories),
        recommendations: generate_executive_recommendations(rating, surface)
      }

      {:ok, content}
    end
  end

  defp generate_content(domain, :technical_detail, opts) do
    with {:ok, rating} <- SecurityRating.calculate(domain, opts),
         {:ok, surface} <- get_attack_surface(domain),
         {:ok, threat_intel} <- get_threat_intel(domain) do
      content = %{
        summary: %{
          domain: domain,
          security_grade: rating.grade,
          security_score: rating.score,
          assessed_at: DateTime.utc_now()
        },
        attack_surface: %{
          domains: get_in(surface, [:assets, :domains]) || [],
          subdomains: get_in(surface, [:assets, :subdomains]) || [],
          hosts: get_in(surface, [:assets, :hosts]) || [],
          services: Map.get(surface, :services, []),
          certificates: get_in(surface, [:assets, :certificates]) || [],
          cloud_resources: get_in(surface, [:assets, :cloud_resources]) || []
        },
        vulnerabilities: %{
          findings: Map.get(surface, :vulnerabilities, []),
          by_severity: group_vulnerabilities_by_severity(surface),
          cvss_distribution: calculate_cvss_distribution(surface)
        },
        threat_intelligence: %{
          iocs: Map.get(threat_intel, :iocs, []),
          threat_actors: Map.get(threat_intel, :threat_actors, []),
          dark_web_mentions: Map.get(threat_intel, :dark_web_mentions, []),
          reputation: Map.get(threat_intel, :reputation, %{})
        },
        security_controls: %{
          rating_factors: rating.factors,
          category_scores: rating.categories,
          improvement_areas: identify_improvement_areas(rating)
        },
        detailed_recommendations: generate_technical_recommendations(rating, surface, threat_intel)
      }

      {:ok, content}
    end
  end

  defp generate_content(domain, :compliance_audit, opts) do
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb_264_2025])

    with {:ok, assessment} <- Assessor.assess(domain, frameworks, opts),
         {:ok, rating} <- SecurityRating.calculate(domain, opts) do
      content = %{
        audit_info: %{
          domain: domain,
          frameworks_assessed: frameworks,
          assessment_date: DateTime.utc_now(),
          overall_compliance: assessment.overall_status,
          overall_score: assessment.overall_score
        },
        security_posture: %{
          grade: rating.grade,
          score: rating.score,
          trend: rating.trend
        },
        framework_results: Enum.map(assessment.frameworks, fn fa ->
          %{
            framework: fa.framework_id,
            framework_name: fa.framework_name,
            status: fa.status,
            score: fa.score,
            requirements_assessed: length(fa.requirements),
            compliant_requirements: Enum.count(fa.requirements, &(&1.status == :compliant)),
            critical_gaps: fa.critical_gaps,
            requirement_details: fa.requirements
          }
        end),
        findings: assessment.findings,
        evidence_summary: %{
          total_evidence_points: assessment.evidence_count,
          evidence_by_type: group_evidence_by_type(assessment)
        },
        remediation_plan: generate_remediation_plan(assessment),
        recommendations: assessment.recommendations,
        certification_readiness: calculate_certification_readiness(assessment)
      }

      {:ok, content}
    end
  end

  defp generate_content(domain, :third_party_risk, opts) do
    with {:ok, rating} <- SecurityRating.calculate(domain, opts),
         {:ok, surface} <- get_attack_surface(domain),
         {:ok, threat_intel} <- get_threat_intel(domain) do
      content = %{
        vendor_profile: %{
          domain: domain,
          assessed_at: DateTime.utc_now(),
          data_classification: :confidential
        },
        risk_assessment: %{
          overall_risk: score_to_risk_level(rating.score),
          security_rating: %{
            grade: rating.grade,
            score: rating.score,
            percentile: rating.industry_percentile
          },
          risk_factors: extract_risk_factors(rating, surface, threat_intel)
        },
        security_posture: %{
          categories: rating.categories,
          strengths: extract_strengths(rating),
          weaknesses: extract_weaknesses(rating)
        },
        attack_surface_summary: %{
          total_assets: count_assets(surface),
          external_services: count_services(surface),
          vulnerability_count: count_vulnerabilities(surface),
          exposed_technologies: extract_technologies(surface)
        },
        threat_landscape: %{
          ioc_matches: length(Map.get(threat_intel, :iocs, [])),
          reputation_score: get_in(threat_intel, [:reputation, :combined_score]) || 0,
          threat_actor_links: length(Map.get(threat_intel, :threat_actors, []))
        },
        due_diligence_checklist: generate_due_diligence_checklist(rating, surface),
        vendor_recommendation: generate_vendor_recommendation(rating),
        monitoring_requirements: generate_monitoring_requirements(rating)
      }

      {:ok, content}
    end
  end

  # ============================================================================
  # Format Output
  # ============================================================================

  defp format_output(content, :json, _report_type, _opts), do: {:ok, content}

  defp format_output(content, :html, report_type, opts) do
    language = Keyword.get(opts, :language, :en)
    html = generate_html_report(content, report_type, language)
    {:ok, %{html: html, raw_data: content}}
  end

  defp format_output(content, :pdf, report_type, opts) do
    # Use the new PDFGenerator module for production-ready PDF generation
    language = Keyword.get(opts, :language, :en)
    sign? = Keyword.get(opts, :sign_pdf, false)
    include_evidence? = Keyword.get(opts, :include_evidence, false)

    with {:ok, pdf_result} <- PDFGenerator.generate(content,
           template: report_type,
           language: language,
           sign: sign?,
           format: if(Keyword.get(opts, :pdf_a, false), do: :pdfa, else: :standard),
           classification: Keyword.get(opts, :classification, :public),
           metadata: %{
             report_type: report_type,
             tenant_id: Keyword.get(opts, :tenant_id),
             generated_by: "PrismaticPerimeterWeb.ReportGenerator"
           }
         ),
         {:ok, evidence_package} <- maybe_create_evidence_package(content, opts, include_evidence?) do

      result = %{
        pdf: pdf_result.pdf_data,  # Add :pdf key for backwards compatibility
        pdf_data: pdf_result.pdf_data,
        pdf_hash: pdf_result.hash,
        pdf_signed: pdf_result.signed,
        report_id: pdf_result.report_id,
        evidence_package: evidence_package,
        raw_data: content,
        report_type: report_type,
        language: language,
        metadata: pdf_result.metadata,
        note: "PDF generation complete",
        suggested_workflow: [
          "Download PDF report",
          "Review findings with stakeholders",
          "Implement recommendations",
          "Schedule follow-up assessment"
        ]
      }

      {:ok, result}
    else
      {:error, reason} = _error ->
        Logger.warning("[ReportGenerator] PDF generation failed, using fallback: #{inspect(reason)}")
        # Fallback to HTML format
        format_output(content, :html, report_type, opts)
    end
  end

  defp maybe_create_evidence_package(_content, _opts, false), do: {:ok, nil}

  defp maybe_create_evidence_package(content, opts, true) do
    domain = get_domain_from_content(content)

    # Collect evidence from content
    evidence = collect_evidence_from_content(content)

    EvidencePackager.create_package(
      domain: domain,
      evidence: evidence,
      sign: Keyword.get(opts, :sign_evidence, true),
      compress: true,
      metadata: %{
        report_type: Keyword.get(opts, :type, :unknown),
        generated_at: DateTime.utc_now(),
        tenant_id: Keyword.get(opts, :tenant_id)
      }
    )
  end

  defp collect_evidence_from_content(content) do
    []
    |> maybe_add_attack_surface_evidence(content)
    |> maybe_add_vulnerability_evidence(content)
    |> maybe_add_threat_intel_evidence(content)
    |> maybe_add_compliance_evidence(content)
  end

  defp maybe_add_attack_surface_evidence(evidence, content) do
    case get_in(content, [:attack_surface]) do
      nil -> evidence
      surface ->
        [%{
          type: :osint_data,
          source: "attack_surface",
          data: surface,
          collected_at: DateTime.utc_now()
        } | evidence]
    end
  end

  defp maybe_add_vulnerability_evidence(evidence, content) do
    case get_in(content, [:vulnerabilities]) do
      nil -> evidence
      vulns ->
        [%{
          type: :scan_results,
          source: "vulnerability_scanner",
          data: vulns,
          collected_at: DateTime.utc_now()
        } | evidence]
    end
  end

  defp maybe_add_threat_intel_evidence(evidence, content) do
    case get_in(content, [:threat_intelligence]) do
      nil -> evidence
      threat_intel ->
        [%{
          type: :threat_intelligence,
          source: "threat_feeds",
          data: threat_intel,
          collected_at: DateTime.utc_now()
        } | evidence]
    end
  end

  defp maybe_add_compliance_evidence(evidence, content) do
    case get_in(content, [:framework_results]) do
      nil -> evidence
      compliance ->
        [%{
          type: :compliance_artifacts,
          source: "compliance_assessor",
          data: compliance,
          collected_at: DateTime.utc_now()
        } | evidence]
    end
  end

  # ============================================================================
  # HTML Generation
  # ============================================================================

  defp generate_html_report(content, :executive_summary, language) do
    title = if language == :cs, do: "Bezpečnostní Přehled", else: "Security Executive Summary"

    """
    <!DOCTYPE html>
    <html lang="#{language}">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>#{title} - #{content.overview.domain}</title>
      <style>
        #{html_base_styles()}
      </style>
    </head>
    <body>
      <div class="container">
        <header>
          <h1>#{title}</h1>
          <p class="domain">#{content.overview.domain}</p>
          <p class="date">Generated: #{DateTime.to_iso8601(content.overview.assessed_at)}</p>
        </header>

        <section class="grade-section">
          <div class="grade grade-#{String.downcase(to_string(content.overview.security_grade))}">
            #{content.overview.security_grade}
          </div>
          <div class="score-info">
            <p class="score">Score: #{content.overview.security_score}/900</p>
            <p class="percentile">Industry Percentile: #{content.overview.industry_percentile || "N/A"}%</p>
            <p class="trend">Trend: #{content.overview.trend}</p>
          </div>
        </section>

        <section class="metrics">
          <h2>Key Metrics</h2>
          <div class="metric-grid">
            <div class="metric">
              <span class="metric-value">#{content.key_metrics.total_assets}</span>
              <span class="metric-label">Total Assets</span>
            </div>
            <div class="metric">
              <span class="metric-value">#{content.key_metrics.exposed_services}</span>
              <span class="metric-label">Exposed Services</span>
            </div>
            <div class="metric">
              <span class="metric-value">#{content.key_metrics.vulnerabilities_found}</span>
              <span class="metric-label">Vulnerabilities</span>
            </div>
            <div class="metric">
              <span class="metric-value">#{content.key_metrics.threat_indicators}</span>
              <span class="metric-label">Threat Indicators</span>
            </div>
          </div>
        </section>

        <section class="recommendations">
          <h2>Recommendations</h2>
          <ul>
            #{Enum.map_join(content.recommendations, "\n", fn rec -> "<li>#{rec}</li>" end)}
          </ul>
        </section>

        <footer>
          <p>Generated by Prismatic Perimeter EASM</p>
        </footer>
      </div>
    </body>
    </html>
    """
  end

  defp generate_html_report(content, report_type, language) do
    title =
      case {report_type, language} do
        {:technical_detail, :cs} -> "Technická Bezpečnostní Zpráva"
        {:technical_detail, _} -> "Technical Security Report"
        {:compliance_audit, :cs} -> "Zpráva o Souladu"
        {:compliance_audit, _} -> "Compliance Audit Report"
        {:third_party_risk, :cs} -> "Hodnocení Rizika Třetí Strany"
        {:third_party_risk, _} -> "Third-Party Risk Assessment"
        _ -> "Security Report"
      end

    domain = get_domain_from_content(content)

    """
    <!DOCTYPE html>
    <html lang="#{language}">
    <head>
      <meta charset="UTF-8">
      <title>#{title} - #{domain}</title>
      <style>#{html_base_styles()}</style>
    </head>
    <body>
      <div class="container">
        <header>
          <h1>#{title}</h1>
          <p class="domain">#{domain}</p>
        </header>
        <section class="content">
          <pre>#{Jason.encode!(content, pretty: true)}</pre>
        </section>
        <footer>
          <p>Generated by Prismatic Perimeter EASM</p>
        </footer>
      </div>
    </body>
    </html>
    """
  end

  defp get_domain_from_content(%{summary: %{domain: domain}}), do: domain
  defp get_domain_from_content(%{audit_info: %{domain: domain}}), do: domain
  defp get_domain_from_content(%{vendor_profile: %{domain: domain}}), do: domain
  defp get_domain_from_content(%{overview: %{domain: domain}}), do: domain
  defp get_domain_from_content(_), do: "Unknown"

  defp html_base_styles do
    """
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #333; background: #f5f5f5; }
    .container { max-width: 1200px; margin: 0 auto; padding: 2rem; background: white; min-height: 100vh; }
    header { text-align: center; padding: 2rem 0; border-bottom: 2px solid #eee; margin-bottom: 2rem; }
    h1 { font-size: 2rem; color: #1a1a1a; }
    h2 { font-size: 1.5rem; color: #333; margin: 1.5rem 0 1rem; }
    .domain { font-size: 1.25rem; color: #666; margin-top: 0.5rem; }
    .date { color: #999; font-size: 0.875rem; }
    .grade-section { display: flex; align-items: center; justify-content: center; gap: 2rem; padding: 2rem; background: #fafafa; border-radius: 8px; margin: 2rem 0; }
    .grade { width: 100px; height: 100px; border-radius: 50%; display: flex; align-items: center; justify-content: center; font-size: 3rem; font-weight: bold; color: white; }
    .grade-a { background: #22c55e; }
    .grade-b { background: #84cc16; }
    .grade-c { background: #eab308; }
    .grade-d { background: #f97316; }
    .grade-f { background: #ef4444; }
    .score-info { text-align: left; }
    .score { font-size: 1.5rem; font-weight: 600; }
    .percentile, .trend { color: #666; }
    .metrics { padding: 1rem 0; }
    .metric-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(150px, 1fr)); gap: 1rem; margin-top: 1rem; }
    .metric { background: #f8f9fa; padding: 1.5rem; border-radius: 8px; text-align: center; }
    .metric-value { display: block; font-size: 2rem; font-weight: 700; color: #1a1a1a; }
    .metric-label { display: block; font-size: 0.875rem; color: #666; margin-top: 0.5rem; }
    .recommendations ul { list-style: none; }
    .recommendations li { padding: 0.75rem 1rem; background: #f0f9ff; border-left: 4px solid #0ea5e9; margin-bottom: 0.5rem; border-radius: 0 4px 4px 0; }
    footer { margin-top: 3rem; padding-top: 1rem; border-top: 1px solid #eee; text-align: center; color: #999; font-size: 0.875rem; }
    pre { background: #f8f9fa; padding: 1rem; border-radius: 4px; overflow-x: auto; font-size: 0.875rem; }
    """
  end

  # ============================================================================
  # Helper Functions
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

  defp generate_report_id do
    "rpt_" <> (:crypto.strong_rand_bytes(12) |> Base.url_encode64(padding: false))
  end

  defp count_assets(surface) do
    domains = length(get_in(surface, [:assets, :domains]) || [])
    subdomains = length(get_in(surface, [:assets, :subdomains]) || [])
    hosts = length(get_in(surface, [:assets, :hosts]) || [])
    certs = length(get_in(surface, [:assets, :certificates]) || [])
    cloud = length(get_in(surface, [:assets, :cloud_resources]) || [])
    domains + subdomains + hosts + certs + cloud
  end

  defp count_services(surface) do
    services = Map.get(surface, :services, [])

    case services do
      # If services is a list, count it directly
      list when is_list(list) ->
        length(list)

      # If services is a map (categorized services), count all items across all categories
      map when is_map(map) ->
        map
        |> Map.values()
        |> Enum.flat_map(fn
          list when is_list(list) -> list
          _other -> []
        end)
        |> length()

      # Fallback for any other type
      _ ->
        0
    end
  end

  defp count_vulnerabilities(surface) do
    length(Map.get(surface, :vulnerabilities, []))
  end

  defp count_iocs(threat_intel) do
    length(Map.get(threat_intel, :iocs, []))
  end

  defp score_to_risk_level(score) when score >= 850, do: :minimal
  defp score_to_risk_level(score) when score >= 750, do: :low
  defp score_to_risk_level(score) when score >= 600, do: :medium
  defp score_to_risk_level(score) when score >= 450, do: :high
  defp score_to_risk_level(_), do: :critical

  defp extract_top_concerns(rating, surface) do
    concerns = []

    concerns =
      if count_vulnerabilities(surface) > 0 do
        ["#{count_vulnerabilities(surface)} vulnerabilities detected" | concerns]
      else
        concerns
      end

    concerns =
      rating.categories
      |> Enum.filter(fn {_k, v} -> v < 600 end)
      |> Enum.map(fn {k, v} -> "#{format_category_name(k)} score: #{v}" end)
      |> Kernel.++(concerns)

    Enum.take(concerns, 5)
  end

  defp extract_positive_factors(rating) do
    rating.categories
    |> Enum.filter(fn {_k, v} -> v >= 800 end)
    |> Enum.map(fn {k, _v} -> "Strong #{format_category_name(k)}" end)
  end

  defp format_category_breakdown(categories) do
    Enum.map(categories, fn {category, score} ->
      %{
        category: category,
        name: format_category_name(category),
        score: score,
        rating: score_to_category_rating(score)
      }
    end)
  end

  defp format_category_name(category) do
    category
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp score_to_category_rating(score) when score >= 850, do: :excellent
  defp score_to_category_rating(score) when score >= 750, do: :good
  defp score_to_category_rating(score) when score >= 600, do: :fair
  defp score_to_category_rating(score) when score >= 450, do: :poor
  defp score_to_category_rating(_), do: :critical

  defp generate_executive_recommendations(rating, surface) do
    recs = []

    recs =
      if rating.score < 750 do
        ["Prioritize security improvements to achieve Grade B or higher" | recs]
      else
        recs
      end

    recs =
      if count_vulnerabilities(surface) > 0 do
        ["Address #{count_vulnerabilities(surface)} identified vulnerabilities" | recs]
      else
        recs
      end

    weak_categories =
      rating.categories
      |> Enum.filter(fn {_k, v} -> v < 650 end)
      |> Enum.map(fn {k, _v} -> "Improve #{format_category_name(k)}" end)

    (recs ++ weak_categories)
    |> Enum.take(5)
  end

  defp group_vulnerabilities_by_severity(surface) do
    vulns = Map.get(surface, :vulnerabilities, [])

    %{
      critical: Enum.count(vulns, fn v -> Map.get(v, :cvss, 0) >= 9.0 end),
      high: Enum.count(vulns, fn v -> cvss = Map.get(v, :cvss, 0); cvss >= 7.0 and cvss < 9.0 end),
      medium: Enum.count(vulns, fn v -> cvss = Map.get(v, :cvss, 0); cvss >= 4.0 and cvss < 7.0 end),
      low: Enum.count(vulns, fn v -> Map.get(v, :cvss, 0) < 4.0 end)
    }
  end

  defp calculate_cvss_distribution(surface) do
    vulns = Map.get(surface, :vulnerabilities, [])

    case vulns do
      [] ->
        %{min: 0, max: 0, avg: 0, count: 0}

      _ ->
        scores = Enum.map(vulns, &Map.get(&1, :cvss, 0))

        %{
          min: Enum.min(scores),
          max: Enum.max(scores),
          avg: Float.round(Enum.sum(scores) / length(scores), 2),
          count: length(scores)
        }
    end
  end

  defp identify_improvement_areas(rating) do
    rating.categories
    |> Enum.filter(fn {_k, v} -> v < 750 end)
    |> Enum.sort_by(fn {_k, v} -> v end)
    |> Enum.map(fn {k, v} ->
      %{
        area: format_category_name(k),
        current_score: v,
        target_score: 750,
        gap: 750 - v,
        priority: if(v < 500, do: :high, else: :medium)
      }
    end)
  end

  defp generate_technical_recommendations(rating, surface, threat_intel) do
    recs = []

    # Vulnerability recommendations
    vulns = Map.get(surface, :vulnerabilities, [])
    critical_vulns = Enum.filter(vulns, fn v -> Map.get(v, :cvss, 0) >= 9.0 end)

    recs =
      case critical_vulns do
        [_ | _] ->
          [%{priority: :critical, action: "Patch #{length(critical_vulns)} critical vulnerabilities immediately"} | recs]
        [] ->
          recs
      end

    # IOC recommendations
    iocs = Map.get(threat_intel, :iocs, [])

    recs =
      case iocs do
        [_ | _] ->
          [%{priority: :high, action: "Investigate #{length(iocs)} threat intelligence indicators"} | recs]
        [] ->
          recs
      end

    # Category-specific recommendations
    category_recs =
      rating.categories
      |> Enum.filter(fn {_k, v} -> v < 700 end)
      |> Enum.map(fn {k, v} ->
        %{
          priority: if(v < 500, do: :high, else: :medium),
          action: "Improve #{format_category_name(k)} (current: #{v}, target: 750+)"
        }
      end)

    recs ++ category_recs
  end

  defp group_evidence_by_type(_assessment) do
    %{
      osint_data: 0,
      analysis: 0,
      scan_results: 0,
      documentation: 0
    }
  end

  defp generate_remediation_plan(assessment) do
    assessment.findings
    |> Enum.group_by(& &1.severity)
    |> Enum.map(fn {severity, findings} ->
      %{
        severity: severity,
        finding_count: length(findings),
        actions: Enum.map(findings, & &1.remediation) |> Enum.uniq() |> Enum.take(5)
      }
    end)
    |> Enum.sort_by(fn item -> severity_order(item.severity) end)
  end

  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 3
  defp severity_order(_), do: 4

  defp calculate_certification_readiness(assessment) do
    %{
      nis2: %{
        ready: assessment.overall_score >= 0.85,
        score: assessment.overall_score,
        gaps_to_address: length(Enum.filter(assessment.findings, &(&1.severity in [:critical, :high])))
      }
    }
  end

  defp extract_risk_factors(rating, surface, threat_intel) do
    factors = []

    factors =
      if rating.score < 600 do
        [%{factor: "Low security rating", impact: :high} | factors]
      else
        factors
      end

    factors =
      if count_vulnerabilities(surface) > 5 do
        [%{factor: "Multiple vulnerabilities", impact: :high} | factors]
      else
        factors
      end

    factors =
      if match?([_ | _], Map.get(threat_intel, :iocs, [])) do
        [%{factor: "Threat intelligence matches", impact: :high} | factors]
      else
        factors
      end

    factors
  end

  defp extract_strengths(rating) do
    rating.categories
    |> Enum.filter(fn {_k, v} -> v >= 800 end)
    |> Enum.map(fn {k, v} -> %{area: format_category_name(k), score: v} end)
  end

  defp extract_weaknesses(rating) do
    rating.categories
    |> Enum.filter(fn {_k, v} -> v < 600 end)
    |> Enum.map(fn {k, v} -> %{area: format_category_name(k), score: v} end)
  end

  defp extract_technologies(surface) do
    services = Map.get(surface, :services, [])

    technologies =
      case services do
        # If services is a list of service maps
        list when is_list(list) ->
          Enum.map(list, fn s -> Map.get(s, :service, "unknown") end)

        # If services is a map with categorized services
        map when is_map(map) ->
          map
          |> Map.values()
          |> Enum.flat_map(fn
            list when is_list(list) ->
              Enum.map(list, fn
                s when is_map(s) -> Map.get(s, :service, "unknown")
                _ -> "unknown"
              end)

            _ ->
              []
          end)

        # Fallback for any other type
        _ ->
          []
      end

    Enum.uniq(technologies)
  end

  defp generate_due_diligence_checklist(rating, surface) do
    [
      %{item: "Security rating reviewed", status: true, details: "Grade: #{rating.grade}"},
      %{item: "Attack surface mapped", status: true, details: "#{count_assets(surface)} assets"},
      %{item: "Vulnerabilities assessed", status: true, details: "#{count_vulnerabilities(surface)} found"},
      %{item: "Compliance verified", status: rating.score >= 750, details: if(rating.score >= 750, do: "Meets baseline", else: "Below baseline")},
      %{item: "Continuous monitoring", status: false, details: "Recommended for ongoing assessment"}
    ]
  end

  defp generate_vendor_recommendation(rating) do
    cond do
      rating.score >= 850 ->
        %{decision: :approve, reason: "Excellent security posture", conditions: []}

      rating.score >= 750 ->
        %{decision: :approve_with_conditions, reason: "Good security with minor gaps", conditions: ["Quarterly security review", "Monitor for improvements"]}

      rating.score >= 600 ->
        %{decision: :conditional, reason: "Adequate security, improvements needed", conditions: ["Security improvement plan required", "Monthly monitoring", "Limit data exposure"]}

      true ->
        %{decision: :reject, reason: "Significant security concerns", conditions: ["Address critical issues before engagement"]}
    end
  end

  defp generate_monitoring_requirements(rating) do
    frequency =
      cond do
        rating.score >= 850 -> :quarterly
        rating.score >= 750 -> :monthly
        rating.score >= 600 -> :biweekly
        true -> :weekly
      end

    %{
      frequency: frequency,
      alerts: [:grade_change, :new_vulnerability, :ioc_match],
      reports: [:security_rating, :vulnerability_summary],
      escalation: if(rating.score < 600, do: :immediate, else: :standard)
    }
  end
end

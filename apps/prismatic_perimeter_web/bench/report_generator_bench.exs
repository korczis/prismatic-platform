# ReportGenerator Benchmark Suite
#
# Run with: mix run bench/report_generator_bench.exs
#
# Benchmarks comprehensive report generation across:
# - All report types (executive_summary, technical_detail, compliance_audit, third_party_risk)
# - All output formats (json, html, pdf)
# - Various domain complexities

alias PrismaticPerimeter.Reporting.ReportGenerator

# Test domains with varying complexity
test_domains = [
  "simple-example.com",
  "complex-enterprise.example.org",
  "multi-subdomain.test.net"
]

test_domain = hd(test_domains)

IO.puts("""

========================================
ReportGenerator Benchmark Suite
========================================
Domain: #{test_domain}

""")

# Ensure required services are started
Application.ensure_all_started(:prismatic_perimeter)

Benchee.run(
  %{
    # Report Type Benchmarks
    "generate_executive_summary_json" => fn ->
      ReportGenerator.generate(test_domain, type: :executive_summary, format: :json)
    end,
    "generate_executive_summary_html" => fn ->
      ReportGenerator.generate(test_domain, type: :executive_summary, format: :html)
    end,
    "generate_technical_detail_json" => fn ->
      ReportGenerator.generate(test_domain, type: :technical_detail, format: :json)
    end,
    "generate_technical_detail_html" => fn ->
      ReportGenerator.generate(test_domain, type: :technical_detail, format: :html)
    end,
    "generate_compliance_audit_nis2" => fn ->
      ReportGenerator.generate(test_domain,
        type: :compliance_audit,
        frameworks: [:nis2],
        format: :json
      )
    end,
    "generate_compliance_audit_nis2_zkb" => fn ->
      ReportGenerator.generate(test_domain,
        type: :compliance_audit,
        frameworks: [:nis2, :zkb_264_2025],
        format: :json
      )
    end,
    "generate_compliance_audit_html" => fn ->
      ReportGenerator.generate(test_domain,
        type: :compliance_audit,
        frameworks: [:nis2],
        format: :html
      )
    end,
    "generate_third_party_risk_json" => fn ->
      ReportGenerator.generate(test_domain, type: :third_party_risk, format: :json)
    end,
    "generate_third_party_risk_html" => fn ->
      ReportGenerator.generate(test_domain, type: :third_party_risk, format: :html)
    end,

    # Format Comparison
    "format_json" => fn ->
      ReportGenerator.generate(test_domain, format: :json)
    end,
    "format_html" => fn ->
      ReportGenerator.generate(test_domain, format: :html)
    end,
    "format_pdf" => fn ->
      ReportGenerator.generate(test_domain, format: :pdf)
    end,

    # Language Variants
    "language_en" => fn ->
      ReportGenerator.generate(test_domain, format: :html, language: :en)
    end,
    "language_cs" => fn ->
      ReportGenerator.generate(test_domain, format: :html, language: :cs)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.HTML, file: "bench/output/report_generator_benchmark.html"}
  ],
  print: [
    benchmarking: true,
    configuration: true,
    fast_warning: true
  ]
)

IO.puts("""

========================================
Benchmark Analysis
========================================

Key Metrics to Monitor:
1. Generation time by report type
2. Memory usage per format
3. HTML vs JSON overhead
4. Compliance framework impact

Performance Targets:
- Executive Summary: < 100ms
- Technical Detail: < 200ms
- Compliance Audit: < 300ms (per framework)
- Third-Party Risk: < 150ms

""")

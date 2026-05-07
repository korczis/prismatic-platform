defmodule PrismaticPerimeter.MVPPerformanceBench do
  @moduledoc """
  BRAVO SQUAD - Comprehensive MVP Performance Benchmarks

  Mission: Measure performance of critical MVP operations
  Authority: BENCHMARKING AUTHORITY

  Performance Targets:
  - Domain scan: <30 seconds for standard depth
  - Risk assessment: <5 seconds
  - Threat correlation: <10 seconds
  - Recommendations: <3 seconds
  - Compliance assessment: <8 seconds
  """

  alias PrismaticPerimeter.AttackSurface.RealScanner
  alias PrismaticPerimeter.Compliance.Assessor
  alias PrismaticPerimeter.Remediation.Recommender
  alias PrismaticPerimeter.Reporting.ReportGenerator
  alias PrismaticPerimeter.Reporting.SecurityRating
  alias PrismaticPerimeter.Risk.UnifiedScorer
  alias PrismaticPerimeter.ThreatIntelligence.Aggregator

  require Logger

  # =============================================================================
  # BENCHMARK DATA GENERATORS
  # =============================================================================

  defp generate_attack_surface(asset_count \\ 50) do
    %{
      target: "example.com",
      assets: generate_assets(asset_count),
      findings: generate_findings(25),
      scan_metadata: %{
        scan_id: UUID.uuid4(),
        scan_type: :deep,
        timestamp: DateTime.utc_now(),
        duration_ms: 5000
      }
    }
  end

  defp generate_assets(count) do
    Enum.map(1..count, fn i ->
      types = [:domain, :subdomain, :ip_address, :certificate, :cloud_resource]

      %{
        type: Enum.random(types),
        value: "asset-#{i}.example.com",
        metadata: %{
          discovered_at: DateTime.utc_now(),
          ports: [80, 443, 22],
          services: ["http", "https", "ssh"],
          technologies: ["nginx", "php", "mysql"]
        }
      }
    end)
  end

  defp generate_findings(count) do
    Enum.map(1..count, fn i ->
      severities = [:critical, :high, :medium, :low, :informational]
      categories = [:vulnerability, :misconfiguration, :exposure, :compliance]

      %{
        id: "finding-#{i}",
        type: Enum.random(categories),
        severity: Enum.random(severities),
        title: "Security Finding #{i}",
        description: "Description of security issue #{i}",
        evidence: %{
          affected_asset: "asset-#{rem(i, 10) + 1}.example.com",
          detection_time: DateTime.utc_now(),
          confidence: 0.7 + :rand.uniform() * 0.3
        }
      }
    end)
  end

  defp generate_threat_intel(ioc_count \\ 100) do
    %{
      workspace_id: "bench-workspace-#{:rand.uniform(10000)}",
      iocs: generate_iocs(ioc_count),
      threat_actors: generate_threat_actors(5),
      vulnerabilities: generate_vulnerabilities(20),
      dark_web_mentions: generate_dark_web_mentions(10)
    }
  end

  defp generate_iocs(count) do
    Enum.map(1..count, fn i ->
      types = [:ip_address, :domain, :url, :email, :hash]

      %{
        type: Enum.random(types),
        value: "ioc-value-#{i}",
        threat_level: Enum.random([:critical, :high, :medium, :low]),
        source: Enum.random(["virustotal", "shodan", "alienvault", "abuseipdb"]),
        confidence: 0.6 + :rand.uniform() * 0.4,
        observed_at: DateTime.utc_now()
      }
    end)
  end

  defp generate_threat_actors(count) do
    Enum.map(1..count, fn i ->
      %{
        name: "APT-#{28 + i}",
        sophistication: Enum.random([:nation_state, :organized_crime, :hacktivist]),
        ttps: ["T1566", "T1055", "T1003"],
        targets: ["financial", "healthcare", "government"],
        active: true
      }
    end)
  end

  defp generate_vulnerabilities(count) do
    Enum.map(1..count, fn i ->
      %{
        cve_id: "CVE-2024-#{1000 + i}",
        cvss_score: 4.0 + :rand.uniform() * 6.0,
        severity: Enum.random([:critical, :high, :medium, :low]),
        exploited_in_wild: :rand.uniform() > 0.7,
        patch_available: :rand.uniform() > 0.3,
        affected_products: ["product-#{i}", "library-#{i}"]
      }
    end)
  end

  defp generate_dark_web_mentions(count) do
    Enum.map(1..count, fn i ->
      %{
        source: Enum.random(["forum", "marketplace", "paste_site"]),
        content_type: Enum.random([:credential, :exploit, :data_breach]),
        relevance_score: 0.5 + :rand.uniform() * 0.5,
        detected_at: DateTime.utc_now(),
        verified: :rand.uniform() > 0.5
      }
    end)
  end

  defp generate_compliance_data do
    %{
      organization: "example.com",
      frameworks: [:nis2, :zkb_264_2025, :iso27001, :gdpr],
      evidence: %{
        policies: generate_policies(20),
        controls: generate_controls(50),
        audits: generate_audits(10)
      },
      metadata: %{
        last_assessment: DateTime.utc_now(),
        next_assessment: DateTime.utc_now() |> DateTime.add(90, :day)
      }
    }
  end

  defp generate_policies(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "policy-#{i}",
        name: "Security Policy #{i}",
        status: Enum.random([:implemented, :partial, :planned, :not_applicable]),
        last_updated: DateTime.utc_now(),
        compliant: :rand.uniform() > 0.3
      }
    end)
  end

  defp generate_controls(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "control-#{i}",
        category: Enum.random([:technical, :administrative, :physical]),
        effectiveness: 0.6 + :rand.uniform() * 0.4,
        maturity: Enum.random([1, 2, 3, 4, 5]),
        automated: :rand.uniform() > 0.5
      }
    end)
  end

  defp generate_audits(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "audit-#{i}",
        type: Enum.random([:internal, :external, :certification]),
        findings: :rand.uniform(20),
        critical_findings: :rand.uniform(3),
        completed_at: DateTime.utc_now() |> DateTime.add(-i * 30, :day)
      }
    end)
  end

  # =============================================================================
  # ATTACK SURFACE SCANNER BENCHMARKS
  # =============================================================================

  def bench_attack_surface_scanner do
    Logger.info("🎯 BRAVO SQUAD - Attack Surface Scanner Benchmarks")

    domains = [
      "example.com",
      "test.example.com",
      "api.example.com",
      "app.example.com",
      "staging.example.com"
    ]

    Benchee.run(
      %{
        "RealScanner.discover (standard depth)" => fn ->
          domain = Enum.random(domains)
          RealScanner.discover(domain, depth: :standard)
        end,
        "RealScanner.discover (deep scan)" => fn ->
          domain = Enum.random(domains)
          RealScanner.discover(domain, depth: :deep)
        end,
        "RealScanner.discover (quick scan)" => fn ->
          domain = Enum.random(domains)
          RealScanner.discover(domain, depth: :quick)
        end,
        "RealScanner.analyze_ports" => fn ->
          RealScanner.analyze_ports("192.0.2.1", [80, 443, 22, 3306, 8080])
        end,
        "RealScanner.enumerate_subdomains" => fn ->
          RealScanner.enumerate_subdomains("example.com")
        end,
        "RealScanner.check_certificates" => fn ->
          RealScanner.check_certificates(["example.com", "api.example.com"])
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 3,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ],
      print: [
        fast_warning: false
      ]
    )
  end

  # =============================================================================
  # RISK ASSESSMENT BENCHMARKS
  # =============================================================================

  def bench_risk_assessment do
    Logger.info("🎯 BRAVO SQUAD - Risk Assessment Benchmarks")

    # Generate test data of varying sizes
    small_surface = generate_attack_surface(10)
    medium_surface = generate_attack_surface(50)
    large_surface = generate_attack_surface(200)

    small_intel = generate_threat_intel(50)
    medium_intel = generate_threat_intel(500)
    large_intel = generate_threat_intel(2000)

    Benchee.run(
      %{
        "UnifiedScorer.calculate (small dataset)" => fn ->
          UnifiedScorer.calculate_risk_score(small_surface, small_intel)
        end,
        "UnifiedScorer.calculate (medium dataset)" => fn ->
          UnifiedScorer.calculate_risk_score(medium_surface, medium_intel)
        end,
        "UnifiedScorer.calculate (large dataset)" => fn ->
          UnifiedScorer.calculate_risk_score(large_surface, large_intel)
        end,
        "UnifiedScorer.trend_analysis" => fn ->
          historical_scores = Enum.map(1..30, fn _ ->
            0.3 + :rand.uniform() * 0.5
          end)
          UnifiedScorer.analyze_trend(historical_scores)
        end,
        "UnifiedScorer.risk_factors" => fn ->
          UnifiedScorer.identify_risk_factors(medium_surface, medium_intel)
        end,
        "UnifiedScorer.risk_matrix" => fn ->
          UnifiedScorer.generate_risk_matrix(medium_surface)
        end
      },
      warmup: 2,
      time: 8,
      memory_time: 2,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # THREAT INTELLIGENCE BENCHMARKS
  # =============================================================================

  def bench_threat_intelligence do
    Logger.info("🎯 BRAVO SQUAD - Threat Intelligence Aggregation Benchmarks")

    workspace_id = "bench-workspace-#{:rand.uniform(10000)}"

    # Different sizes of IOC databases
    small_iocs = generate_iocs(100)
    medium_iocs = generate_iocs(1_000)
    large_iocs = generate_iocs(10_000)

    surface = generate_attack_surface(50)

    Benchee.run(
      %{
        "Aggregator.aggregate_intel (100 IOCs)" => fn ->
          Aggregator.aggregate_threat_intelligence(workspace_id, small_iocs)
        end,
        "Aggregator.aggregate_intel (1K IOCs)" => fn ->
          Aggregator.aggregate_threat_intelligence(workspace_id, medium_iocs)
        end,
        "Aggregator.aggregate_intel (10K IOCs)" => fn ->
          Aggregator.aggregate_threat_intelligence(workspace_id, large_iocs)
        end,
        "Aggregator.correlate_with_surface" => fn ->
          Aggregator.correlate_with_attack_surface(medium_iocs, surface)
        end,
        "Aggregator.threat_actor_mapping" => fn ->
          actors = generate_threat_actors(10)
          Aggregator.map_threat_actors(actors, medium_iocs)
        end,
        "Aggregator.vulnerability_correlation" => fn ->
          vulns = generate_vulnerabilities(100)
          Aggregator.correlate_vulnerabilities(vulns, surface)
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 3,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # REMEDIATION RECOMMENDATION BENCHMARKS
  # =============================================================================

  def bench_remediation_recommendations do
    Logger.info("🎯 BRAVO SQUAD - Remediation Recommendation Benchmarks")

    # Generate findings of different severities
    critical_findings = generate_findings(10) |> Enum.map(&Map.put(&1, :severity, :critical))
    high_findings = generate_findings(25) |> Enum.map(&Map.put(&1, :severity, :high))
    mixed_findings = generate_findings(50)

    surface = generate_attack_surface(30)

    Benchee.run(
      %{
        "Recommender.generate (critical only)" => fn ->
          Recommender.generate_recommendations(critical_findings, surface)
        end,
        "Recommender.generate (high priority)" => fn ->
          Recommender.generate_recommendations(high_findings, surface)
        end,
        "Recommender.generate (mixed severity)" => fn ->
          Recommender.generate_recommendations(mixed_findings, surface)
        end,
        "Recommender.prioritize" => fn ->
          recommendations = Recommender.generate_recommendations(mixed_findings, surface)
          Recommender.prioritize_recommendations(recommendations)
        end,
        "Recommender.estimate_effort" => fn ->
          recommendations = Recommender.generate_recommendations(high_findings, surface)
          Recommender.estimate_remediation_effort(recommendations)
        end,
        "Recommender.playbook_generation" => fn ->
          Recommender.generate_remediation_playbook(critical_findings)
        end
      },
      warmup: 2,
      time: 6,
      memory_time: 2,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # COMPLIANCE ASSESSMENT BENCHMARKS
  # =============================================================================

  def bench_compliance_assessment do
    Logger.info("🎯 BRAVO SQUAD - Compliance Assessment Benchmarks")

    compliance_data = generate_compliance_data()
    surface = generate_attack_surface(50)

    frameworks = [:nis2, :zkb_264_2025, :iso27001, :gdpr, :pci_dss]

    Benchee.run(
      %{
        "Assessor.assess (NIS2)" => fn ->
          Assessor.assess_compliance(:nis2, compliance_data, surface)
        end,
        "Assessor.assess (ZKB 264/2025)" => fn ->
          Assessor.assess_compliance(:zkb_264_2025, compliance_data, surface)
        end,
        "Assessor.assess (all frameworks)" => fn ->
          Assessor.assess_multiple_frameworks(frameworks, compliance_data, surface)
        end,
        "Assessor.gap_analysis" => fn ->
          Assessor.perform_gap_analysis(:nis2, compliance_data)
        end,
        "Assessor.maturity_assessment" => fn ->
          Assessor.assess_maturity_level(compliance_data)
        end,
        "Assessor.control_effectiveness" => fn ->
          Assessor.evaluate_control_effectiveness(compliance_data.evidence.controls)
        end
      },
      warmup: 2,
      time: 8,
      memory_time: 3,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # SECURITY RATING BENCHMARKS
  # =============================================================================

  def bench_security_rating do
    Logger.info("🎯 BRAVO SQUAD - Security Rating Benchmarks")

    surface = generate_attack_surface(50)
    intel = generate_threat_intel(500)
    compliance = generate_compliance_data()

    rating_data = %{
      attack_surface: surface,
      threat_intelligence: intel,
      compliance: compliance,
      historical_ratings: Enum.map(1..90, fn i ->
        %{
          date: DateTime.utc_now() |> DateTime.add(-i, :day),
          score: 650 + :rand.uniform(200),
          grade: Enum.random([:A, :B, :C, :D, :F])
        }
      end)
    }

    Benchee.run(
      %{
        "SecurityRating.calculate" => fn ->
          SecurityRating.calculate_rating(rating_data)
        end,
        "SecurityRating.grade_assignment" => fn ->
          score = 600 + :rand.uniform(300)
          SecurityRating.assign_grade(score)
        end,
        "SecurityRating.industry_comparison" => fn ->
          SecurityRating.compare_to_industry(rating_data, :technology)
        end,
        "SecurityRating.trend_analysis" => fn ->
          SecurityRating.analyze_rating_trend(rating_data.historical_ratings)
        end,
        "SecurityRating.category_scores" => fn ->
          SecurityRating.calculate_category_scores(rating_data)
        end
      },
      warmup: 2,
      time: 5,
      memory_time: 2,
      parallel: 4,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # REPORT GENERATION BENCHMARKS
  # =============================================================================

  def bench_report_generation do
    Logger.info("🎯 BRAVO SQUAD - Report Generation Benchmarks")

    surface = generate_attack_surface(100)
    intel = generate_threat_intel(1000)
    compliance = generate_compliance_data()
    findings = generate_findings(50)

    report_data = %{
      attack_surface: surface,
      threat_intelligence: intel,
      compliance: compliance,
      findings: findings,
      metadata: %{
        report_id: UUID.uuid4(),
        generated_at: DateTime.utc_now(),
        organization: "Example Corp"
      }
    }

    Benchee.run(
      %{
        "ReportGenerator.executive_summary" => fn ->
          ReportGenerator.generate_executive_summary(report_data)
        end,
        "ReportGenerator.technical_report" => fn ->
          ReportGenerator.generate_technical_report(report_data)
        end,
        "ReportGenerator.compliance_report" => fn ->
          ReportGenerator.generate_compliance_report(report_data)
        end,
        "ReportGenerator.json_export" => fn ->
          ReportGenerator.export_to_json(report_data)
        end,
        "ReportGenerator.pdf_generation" => fn ->
          ReportGenerator.generate_pdf_report(report_data)
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 3,
      parallel: 2,  # PDF generation may be resource intensive
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # CONCURRENT LOAD TESTING
  # =============================================================================

  def bench_concurrent_operations do
    Logger.info("🎯 BRAVO SQUAD - Concurrent Load Testing Benchmarks")

    surface = generate_attack_surface(50)
    intel = generate_threat_intel(500)

    Benchee.run(
      %{
        "10 concurrent risk assessments" => fn ->
          1..10
          |> Task.async_stream(fn _ ->
            UnifiedScorer.calculate_risk_score(surface, intel)
          end, max_concurrency: 10, timeout: 30_000)
          |> Enum.to_list()
        end,
        "25 concurrent discoveries" => fn ->
          1..25
          |> Task.async_stream(fn i ->
            RealScanner.discover("site-#{i}.example.com", depth: :quick)
          end, max_concurrency: 25, timeout: 60_000)
          |> Enum.to_list()
        end,
        "50 concurrent compliance checks" => fn ->
          compliance_data = generate_compliance_data()
          1..50
          |> Task.async_stream(fn _ ->
            Assessor.assess_compliance(:nis2, compliance_data, surface)
          end, max_concurrency: 50, timeout: 30_000)
          |> Enum.to_list()
        end,
        "100 concurrent intel correlations" => fn ->
          1..100
          |> Task.async_stream(fn _ ->
            Aggregator.correlate_with_attack_surface(intel.iocs, surface)
          end, max_concurrency: 100, timeout: 30_000)
          |> Enum.to_list()
        end
      },
      warmup: 3,
      time: 15,
      memory_time: 5,
      parallel: 1,  # Already testing concurrency internally
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # =============================================================================
  # PERFORMANCE VALIDATION AGAINST TARGETS
  # =============================================================================

  def validate_performance_targets do
    Logger.info("🎯 BRAVO SQUAD - Validating Performance Against Targets")

    results = %{
      domain_scan: measure_operation(fn ->
        RealScanner.discover("example.com", depth: :standard)
      end),
      risk_assessment: measure_operation(fn ->
        surface = generate_attack_surface(50)
        intel = generate_threat_intel(500)
        UnifiedScorer.calculate_risk_score(surface, intel)
      end),
      threat_correlation: measure_operation(fn ->
        intel = generate_threat_intel(1000)
        surface = generate_attack_surface(50)
        Aggregator.correlate_with_attack_surface(intel.iocs, surface)
      end),
      recommendations: measure_operation(fn ->
        findings = generate_findings(30)
        surface = generate_attack_surface(30)
        Recommender.generate_recommendations(findings, surface)
      end),
      compliance_assessment: measure_operation(fn ->
        compliance = generate_compliance_data()
        surface = generate_attack_surface(50)
        Assessor.assess_compliance(:nis2, compliance, surface)
      end)
    }

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("PERFORMANCE TARGET VALIDATION")
    IO.puts(String.duplicate("=", 60))

    targets = %{
      domain_scan: 30_000,           # 30 seconds
      risk_assessment: 5_000,        # 5 seconds
      threat_correlation: 10_000,    # 10 seconds
      recommendations: 3_000,        # 3 seconds
      compliance_assessment: 8_000   # 8 seconds
    }

    Enum.each(results, fn {operation, duration_ms} ->
      target = Map.get(targets, operation)
      status = if duration_ms <= target, do: "✅ PASS", else: "❌ FAIL"

      IO.puts("#{String.pad_trailing(to_string(operation), 25)}: " <>
              "#{String.pad_leading(to_string(round(duration_ms)), 8)}ms " <>
              "(target: #{target}ms) #{status}")
    end)

    IO.puts(String.duplicate("=", 60))

    all_pass = Enum.all?(results, fn {op, duration} ->
      Map.get(targets, op) >= duration
    end)

    if all_pass do
      IO.puts("🎯 ALL PERFORMANCE TARGETS MET!")
    else
      IO.puts("⚠️  SOME TARGETS NOT MET - OPTIMIZATION NEEDED")
    end

    results
  end

  defp measure_operation(func) do
    {duration_us, _result} = :timer.tc(func)
    duration_us / 1000  # Convert to milliseconds
  end

  # =============================================================================
  # MAIN BENCHMARK SUITE
  # =============================================================================

  def run_all_benchmarks do
    IO.puts("\n" <> String.duplicate("*", 60))
    IO.puts("BRAVO SQUAD - MVP PERFORMANCE BENCHMARK SUITE")
    IO.puts("Mission: Comprehensive Performance Analysis")
    IO.puts("Authority: BENCHMARKING AUTHORITY")
    IO.puts(String.duplicate("*", 60) <> "\n")

    # Run each benchmark category
    bench_attack_surface_scanner()
    bench_risk_assessment()
    bench_threat_intelligence()
    bench_remediation_recommendations()
    bench_compliance_assessment()
    bench_security_rating()
    bench_report_generation()
    bench_concurrent_operations()

    # Validate against performance targets
    validate_performance_targets()

    IO.puts("\n" <> String.duplicate("*", 60))
    IO.puts("BENCHMARK MISSION COMPLETE")
    IO.puts("Status: Performance metrics captured")
    IO.puts(String.duplicate("*", 60) <> "\n")
  end

  def run_quick_validation do
    IO.puts("\n🎯 BRAVO SQUAD - Quick Performance Validation")
    validate_performance_targets()
  end
end

# Helper module for UUID generation
defmodule UUID do
  def uuid4 do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 8) <> "-" <>
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 4) <> "-" <>
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 4) <> "-" <>
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 12)
  end
end

# Execute benchmarks based on command line arguments
case System.argv() do
  ["quick"] ->
    PrismaticPerimeter.MVPPerformanceBench.run_quick_validation()

  ["full"] ->
    PrismaticPerimeter.MVPPerformanceBench.run_all_benchmarks()

  [category] when category in ["scanner", "risk", "intel", "remediation", "compliance", "rating", "report", "concurrent"] ->
    case category do
      "scanner" -> PrismaticPerimeter.MVPPerformanceBench.bench_attack_surface_scanner()
      "risk" -> PrismaticPerimeter.MVPPerformanceBench.bench_risk_assessment()
      "intel" -> PrismaticPerimeter.MVPPerformanceBench.bench_threat_intelligence()
      "remediation" -> PrismaticPerimeter.MVPPerformanceBench.bench_remediation_recommendations()
      "compliance" -> PrismaticPerimeter.MVPPerformanceBench.bench_compliance_assessment()
      "rating" -> PrismaticPerimeter.MVPPerformanceBench.bench_security_rating()
      "report" -> PrismaticPerimeter.MVPPerformanceBench.bench_report_generation()
      "concurrent" -> PrismaticPerimeter.MVPPerformanceBench.bench_concurrent_operations()
    end

  _ ->
    IO.puts("""
    Usage: mix run bench/mvp_performance_bench.exs [option]

    Options:
      quick      - Run quick performance validation against targets
      full       - Run complete benchmark suite
      scanner    - Benchmark attack surface scanner
      risk       - Benchmark risk assessment
      intel      - Benchmark threat intelligence
      remediation - Benchmark remediation recommendations
      compliance - Benchmark compliance assessment
      rating     - Benchmark security rating
      report     - Benchmark report generation
      concurrent - Benchmark concurrent operations

    Example:
      mix run bench/mvp_performance_bench.exs quick
    """)
end

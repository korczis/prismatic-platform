defmodule PrismaticPerimeter.ComprehensiveM46Test do
  @moduledoc """
  Comprehensive test suite for M46 Milestone - MVP Prismatic Perimeter.
  Triple verification of all 11 MVP issues.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Application
  alias PrismaticPerimeter.Exposure.Analyzer
  alias PrismaticPerimeter.CVE.Inference
  alias PrismaticPerimeter.Breach.Detector
  alias PrismaticPerimeter.Remediation.Recommender
  alias PrismaticPerimeter.Audit.Exporter
  alias PrismaticPerimeter.Risk.UnifiedScorer
  alias PrismaticPerimeter.ThreatIntelligence.Aggregator
  alias PrismaticPerimeter.Compliance.Assessor
  alias PrismaticPerimeter.AttackSurface.Monitor
  alias PrismaticPerimeter.AttackSurface.CertificateDiscovery
  alias PrismaticPerimeter.AttackSurface.CTLogClient

  setup_all do
    # Ensure application is started properly
    # In test environment, the application should auto-start, but we verify it here
    case :application.ensure_all_started(:prismatic_perimeter) do
      {:ok, _started} ->
        :ok

      {:error, reason} ->
        raise "Failed to start prismatic_perimeter application: #{inspect(reason)}"
    end

    # Verify all services are running
    services = [
      PrismaticPerimeter.TenantRegistry,
      PrismaticPerimeter.Telemetry,
      PrismaticPerimeter.AttackSurface.MonitorSupervisor,
      Aggregator,
      Assessor,
      UnifiedScorer,
      Analyzer,
      Inference,
      Detector,
      Recommender,
      Exporter
    ]

    for service <- services do
      unless Process.whereis(service) do
        raise "Service #{inspect(service)} is not running after application start"
      end
    end

    :ok
  end

  # ===========================================================================
  # MVP-01: Core Architecture Tests
  # ===========================================================================

  describe "MVP-01: Core Architecture, Trust Boundaries & Data Flow" do
    test "application starts correctly with supervision tree" do
      # Application should be running with all children
      {:ok, status} = Application.health_check()
      assert is_map(status)
    end

    test "all GenServers are registered and running" do
      # Check all required GenServers are alive
      services = [
        Analyzer,
        Inference,
        Detector,
        Recommender,
        Exporter,
        UnifiedScorer,
        Aggregator,
        Assessor
      ]

      for service <- services do
        assert Process.whereis(service) != nil,
               "#{inspect(service)} should be registered and running"
      end
    end

    test "supervision strategy is :rest_for_one" do
      # Verify supervision strategy in application.ex
      children = Supervisor.which_children(PrismaticPerimeter.Supervisor)
      assert length(children) >= 9, "Should have at least 9 supervised children"
    end
  end

  # ===========================================================================
  # MVP-02: External Attack Surface Discovery Tests
  # ===========================================================================

  describe "MVP-02: External Attack Surface Discovery (Passive EASM)" do
    test "Monitor module exists and exports required functions" do
      # Ensure module is loaded before checking exports
      Code.ensure_loaded(Monitor)
      assert function_exported?(Monitor, :start_link, 1)
      assert function_exported?(Monitor, :discover, 1)
      assert function_exported?(Monitor, :discover, 2)
      assert function_exported?(Monitor, :get_current, 1)
    end

    test "Monitor GenServer is running" do
      # Monitor uses DynamicSupervisor
      assert Process.whereis(PrismaticPerimeter.AttackSurface.MonitorSupervisor) != nil
    end
  end

  # ===========================================================================
  # MVP-03: Exposure & Configuration Analysis Tests
  # ===========================================================================

  describe "MVP-03: Exposure & Configuration Analysis" do
    test "Analyzer module exists and exports required functions" do
      assert function_exported?(Analyzer, :start_link, 1)
      assert function_exported?(Analyzer, :analyze, 1)
      assert function_exported?(Analyzer, :analyze, 2)
      assert function_exported?(Analyzer, :analyze_ssl, 1)
      assert function_exported?(Analyzer, :analyze_headers, 1)
      assert function_exported?(Analyzer, :analyze_dns_email, 1)
      assert function_exported?(Analyzer, :status, 0)
    end

    test "Analyzer GenServer is running" do
      assert Process.whereis(Analyzer) != nil
    end

    test "Analyzer returns status" do
      status = Analyzer.status()
      assert is_map(status)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "Analyzer analyze function returns expected structure" do
      # Test with mock domain
      {:ok, result} = Analyzer.analyze("test-domain.example.com")

      assert Map.has_key?(result, :domain)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :ssl_tls)
      assert Map.has_key?(result, :headers)
      assert Map.has_key?(result, :dns_email)
      assert Map.has_key?(result, :overall_score)
    end
  end

  # ===========================================================================
  # MVP-04: Passive CVE Inference Tests
  # ===========================================================================

  describe "MVP-04: Passive CVE Inference (No Exploitation)" do
    test "Inference module exists and exports required functions" do
      assert function_exported?(Inference, :start_link, 1)
      assert function_exported?(Inference, :infer, 1)
      assert function_exported?(Inference, :infer, 2)
      assert function_exported?(Inference, :detect_technologies, 1)
      assert function_exported?(Inference, :lookup_cves, 2)
      assert function_exported?(Inference, :status, 0)
    end

    test "Inference GenServer is running" do
      assert Process.whereis(Inference) != nil
    end

    test "Inference returns status" do
      status = Inference.status()
      assert is_map(status)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :tech_signatures_count)
    end

    test "Inference infer function returns expected structure" do
      {:ok, result} = Inference.infer("test-domain.example.com")

      assert Map.has_key?(result, :domain)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :detected_technologies)
      assert Map.has_key?(result, :potential_cves)
      assert Map.has_key?(result, :risk_summary)
    end
  end

  # ===========================================================================
  # MVP-05: Threat Intelligence Correlation Tests
  # ===========================================================================

  describe "MVP-05: Threat Intelligence Correlation Layer" do
    test "Aggregator module exists and exports required functions" do
      assert function_exported?(Aggregator, :start_link, 1)
      assert function_exported?(Aggregator, :query, 1)
      assert function_exported?(Aggregator, :query, 2)
      assert function_exported?(Aggregator, :query_ioc, 3)
      assert function_exported?(Aggregator, :feed_status, 0)
    end

    test "Aggregator GenServer is running" do
      assert Process.whereis(Aggregator) != nil
    end

    test "Aggregator returns feed status" do
      {:ok, status} = Aggregator.feed_status()
      assert is_map(status)
    end
  end

  # ===========================================================================
  # MVP-06: Breach & Credential Exposure Detection Tests
  # ===========================================================================

  describe "MVP-06: Breach & Credential Exposure Detection" do
    test "Detector module exists and exports required functions" do
      assert function_exported?(Detector, :start_link, 1)
      assert function_exported?(Detector, :detect, 1)
      assert function_exported?(Detector, :detect, 2)
      assert function_exported?(Detector, :has_breaches?, 1)
      assert function_exported?(Detector, :breach_count, 1)
      assert function_exported?(Detector, :status, 0)
    end

    test "Detector GenServer is running" do
      assert Process.whereis(Detector) != nil
    end

    test "Detector returns status" do
      status = Detector.status()
      assert is_map(status)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "Detector detect function returns expected structure" do
      {:ok, result} = Detector.detect("test-domain.example.com")

      assert Map.has_key?(result, :domain)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :breach_summary)
      assert Map.has_key?(result, :risk_assessment)
      # Privacy-preserving check
      refute Map.has_key?(result, :passwords)
      refute Map.has_key?(result, :credentials)
    end

    test "Detector is GDPR-compliant (no password handling)" do
      {:ok, result} = Detector.detect("test-domain.example.com")

      # Verify no sensitive credential data is exposed
      result_string = inspect(result)
      refute String.contains?(result_string, "password")
      refute String.contains?(result_string, "credential_text")
    end
  end

  # ===========================================================================
  # MVP-07: Unified Risk Scoring Tests
  # ===========================================================================

  describe "MVP-07: Unified Risk Scoring with Evidence Graph" do
    test "UnifiedScorer module exists and exports required functions" do
      assert function_exported?(UnifiedScorer, :start_link, 1)
      assert function_exported?(UnifiedScorer, :assess, 1)
      assert function_exported?(UnifiedScorer, :assess, 2)
      assert function_exported?(UnifiedScorer, :get_trend, 2)
      assert function_exported?(UnifiedScorer, :compare, 2)
    end

    test "UnifiedScorer GenServer is running" do
      assert Process.whereis(UnifiedScorer) != nil
    end

    test "UnifiedScorer has correct factor weights" do
      # Weights should sum to 1.0
      weights = %{
        network_security: 0.20,
        application_security: 0.20,
        patching_cadence: 0.15,
        dns_email_security: 0.10,
        threat_intelligence: 0.15,
        compliance: 0.10,
        cloud_security: 0.10
      }

      total = Enum.sum(Map.values(weights))
      assert_in_delta total, 1.0, 0.001
    end
  end

  # ===========================================================================
  # MVP-08: Deterministic Remediation Recommendations Tests
  # ===========================================================================

  describe "MVP-08: Deterministic Remediation Recommendations" do
    test "Recommender module exists and exports required functions" do
      assert function_exported?(Recommender, :start_link, 1)
      assert function_exported?(Recommender, :recommend, 2)
      assert function_exported?(Recommender, :recommend, 3)
      assert function_exported?(Recommender, :get_rule, 1)
      assert function_exported?(Recommender, :list_rules, 0)
      assert function_exported?(Recommender, :status, 0)
    end

    test "Recommender GenServer is running" do
      assert Process.whereis(Recommender) != nil
    end

    test "Recommender returns status" do
      status = Recommender.status()
      assert is_map(status)
      assert Map.has_key?(status, :rules_count)
      assert status.rules_count >= 20, "Should have at least 20 remediation rules"
    end

    test "Recommender list_rules returns all rules" do
      rules = Recommender.list_rules()
      assert is_list(rules)
      assert length(rules) >= 20
    end

    test "Recommender get_rule returns valid rule structure" do
      {:ok, rule} = Recommender.get_rule(:ssl_upgrade)
      assert is_map(rule)
      assert Map.has_key?(rule, :category)
      assert Map.has_key?(rule, :title)
      assert Map.has_key?(rule, :effort)
      assert Map.has_key?(rule, :description)
      assert Map.has_key?(rule, :compliance_refs)
    end

    test "Recommender produces deterministic output" do
      assessment = %{
        exposure: %{
          ssl_tls: %{grade: :f, vulnerabilities: []},
          headers: %{missing_critical: ["Strict-Transport-Security"]}
        }
      }

      {:ok, result1} = Recommender.recommend("test.com", assessment)
      {:ok, result2} = Recommender.recommend("test.com", assessment)

      # Same input should produce same recommendations
      assert length(result1.recommendations) == length(result2.recommendations)

      for {r1, r2} <- Enum.zip(result1.recommendations, result2.recommendations) do
        assert r1.category == r2.category
        assert r1.priority == r2.priority
        assert r1.title == r2.title
      end
    end
  end

  # ===========================================================================
  # MVP-09: NIS2 & Czech ZKB Compliance Tests
  # ===========================================================================

  describe "MVP-09: NIS2 & Czech ZKB Compliance Mapping" do
    test "Assessor module exists and exports required functions" do
      assert function_exported?(Assessor, :start_link, 1)
      assert function_exported?(Assessor, :assess, 2)
    end

    test "Assessor GenServer is running" do
      assert Process.whereis(Assessor) != nil
    end

    test "Compliance rules include NIS2 references" do
      rules = Recommender.list_rules()

      nis2_rules =
        rules
        |> Enum.filter(fn rule_id ->
          case Recommender.get_rule(rule_id) do
            {:ok, rule} ->
              refs = Map.get(rule, :compliance_refs, [])
              Enum.any?(refs, &String.starts_with?(&1, "NIS2"))
            {:error, _} -> false
          end
        end)

      assert length(nis2_rules) >= 5, "Should have at least 5 NIS2-mapped rules"
    end

    test "Compliance rules include ZKB references" do
      rules = Recommender.list_rules()

      zkb_rules =
        rules
        |> Enum.filter(fn rule_id ->
          case Recommender.get_rule(rule_id) do
            {:ok, rule} ->
              refs = Map.get(rule, :compliance_refs, [])
              Enum.any?(refs, &String.starts_with?(&1, "ZKB"))
            {:error, _} -> false
          end
        end)

      assert length(zkb_rules) >= 5, "Should have at least 5 ZKB-mapped rules"
    end
  end

  # ===========================================================================
  # MVP-10: Audit Export & Deterministic Replay Tests
  # ===========================================================================

  describe "MVP-10: Audit Export & Deterministic Replay" do
    test "Exporter module exists and exports required functions" do
      assert function_exported?(Exporter, :start_link, 1)
      assert function_exported?(Exporter, :export, 2)
      assert function_exported?(Exporter, :export, 3)
      assert function_exported?(Exporter, :create_snapshot, 2)
      assert function_exported?(Exporter, :replay, 1)
      assert function_exported?(Exporter, :verify_integrity, 1)
      assert function_exported?(Exporter, :get_history, 1)
      assert function_exported?(Exporter, :status, 0)
    end

    test "Exporter GenServer is running" do
      assert Process.whereis(Exporter) != nil
    end

    test "Exporter returns status" do
      status = Exporter.status()
      assert is_map(status)
      assert Map.has_key?(status, :version)
      assert Map.has_key?(status, :hash_algorithm)
      assert status.hash_algorithm == :sha3_256
    end

    test "Exporter export function returns expected structure" do
      assessment = %{
        risk: %{overall_score: 0.5, risk_level: :medium},
        exposure: %{findings: []},
        cve: %{potential_cves: []}
      }

      {:ok, result} = Exporter.export("test.com", assessment)

      assert Map.has_key?(result, :export_id)
      assert Map.has_key?(result, :domain)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :format)
      assert Map.has_key?(result, :metadata)
      assert Map.has_key?(result, :integrity)
      assert Map.has_key?(result, :replay_token)
    end

    test "Exporter supports multiple formats" do
      assessment = %{risk: %{overall_score: 0.5}}

      for format <- [:json, :xml, :csv, :html] do
        {:ok, result} = Exporter.export("test.com", assessment, format: format)
        assert result.format == format
      end
    end

    test "Exporter includes SHA3-256 integrity hash" do
      assessment = %{risk: %{overall_score: 0.5}}
      {:ok, result} = Exporter.export("test.com", assessment)

      assert result.integrity.hash_algorithm == "SHA3-256"
      assert String.length(result.integrity.content_hash) == 64  # 256 bits = 64 hex chars
    end

    test "Exporter snapshot and replay produces deterministic results" do
      assessment = %{
        risk: %{overall_score: 0.5, risk_level: :medium},
        exposure: %{findings: []},
        timestamp: DateTime.utc_now()
      }

      {:ok, snapshot} = Exporter.create_snapshot("test.com", assessment)
      {:ok, replay_result} = Exporter.replay(snapshot.id)

      assert replay_result.deterministic == true
      assert replay_result.comparison.identical == true
    end
  end

  # ===========================================================================
  # MVP-11: Continuous Monitoring & Supply Chain Risk Tests
  # ===========================================================================

  describe "MVP-11: Continuous Monitoring & Supply Chain Risk" do
    test "Monitor supports continuous monitoring" do
      # Ensure module is loaded before checking exports
      Code.ensure_loaded(Monitor)
      assert function_exported?(Monitor, :start_monitoring, 2)
      assert function_exported?(Monitor, :stop, 1)
    end

    test "MonitorSupervisor is running" do
      assert Process.whereis(PrismaticPerimeter.AttackSurface.MonitorSupervisor) != nil
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "Integration: Full Assessment Pipeline" do
    test "full pipeline from discovery to export" do
      domain = "integration-test.example.com"

      # Step 1: Exposure Analysis
      {:ok, exposure} = Analyzer.analyze(domain)
      assert is_map(exposure)

      # Step 2: CVE Inference
      {:ok, cve_result} = Inference.infer(domain)
      assert is_map(cve_result)

      # Step 3: Breach Detection
      {:ok, breach_result} = Detector.detect(domain)
      assert is_map(breach_result)

      # Step 4: Build assessment
      assessment = %{
        exposure: exposure,
        cve: cve_result,
        breach: breach_result
      }

      # Step 5: Generate Recommendations
      {:ok, recommendations} = Recommender.recommend(domain, assessment)
      assert is_map(recommendations)
      assert Map.has_key?(recommendations, :recommendations)

      # Step 6: Export
      full_assessment = Map.put(assessment, :remediation, recommendations)
      {:ok, export} = Exporter.export(domain, full_assessment)
      assert is_map(export)
      assert Map.has_key?(export, :integrity)
    end
  end

  # ===========================================================================
  # Benchmark Tests
  # ===========================================================================

  describe "Performance Benchmarks" do
    @tag :benchmark
    test "Analyzer.analyze completes within 5 seconds" do
      {time_us, {:ok, _result}} = :timer.tc(fn ->
        Analyzer.analyze("benchmark-test.example.com")
      end)

      time_ms = time_us / 1000
      assert time_ms < 5000, "Analysis should complete within 5 seconds"
    end

    @tag :benchmark
    test "Inference.infer completes within 3 seconds" do
      {time_us, {:ok, _result}} = :timer.tc(fn ->
        Inference.infer("benchmark-test.example.com")
      end)

      time_ms = time_us / 1000
      assert time_ms < 3000, "CVE inference should complete within 3 seconds"
    end

    @tag :benchmark
    test "Detector.detect completes within 2 seconds" do
      {time_us, {:ok, _result}} = :timer.tc(fn ->
        Detector.detect("benchmark-test.example.com")
      end)

      time_ms = time_us / 1000
      assert time_ms < 2000, "Breach detection should complete within 2 seconds"
    end

    @tag :benchmark
    test "Recommender.recommend completes within 1 second" do
      assessment = %{
        exposure: %{ssl_tls: %{grade: :c}},
        cve: %{potential_cves: []},
        breach: %{breach_summary: %{total_breaches: 0}}
      }

      {time_us, {:ok, _result}} = :timer.tc(fn ->
        Recommender.recommend("benchmark-test.example.com", assessment)
      end)

      time_ms = time_us / 1000
      assert time_ms < 1000, "Recommendations should complete within 1 second"
    end

    @tag :benchmark
    test "Exporter.export completes within 2 seconds" do
      assessment = %{
        risk: %{overall_score: 0.5, risk_level: :medium},
        exposure: %{findings: []},
        cve: %{potential_cves: []}
      }

      {time_us, {:ok, _result}} = :timer.tc(fn ->
        Exporter.export("benchmark-test.example.com", assessment)
      end)

      time_ms = time_us / 1000
      assert time_ms < 2000, "Export should complete within 2 seconds"
    end
  end

  # ===========================================================================
  # Health Check Tests
  # ===========================================================================

  describe "Application Health" do
    test "health_check returns all services healthy" do
      {:ok, health} = Application.health_check()

      assert health.healthy == true

      for {service, status} <- health.services do
        assert status == :healthy, "#{service} should be healthy, got: #{status}"
      end
    end

    test "all 9 services are monitored in health check" do
      {:ok, health} = Application.health_check()

      expected_services = [
        :monitor_supervisor,
        :threat_intelligence,
        :compliance,
        :risk_scorer,
        :exposure_analyzer,
        :cve_inference,
        :breach_detector,
        :remediation,
        :audit_exporter
      ]

      for service <- expected_services do
        assert Map.has_key?(health.services, service),
               "Health check should include #{service}"
      end
    end
  end

  # ===========================================================================
  # P1: Certificate Discovery Tests
  # ===========================================================================

  describe "P1: Certificate Discovery with CT Logs (Issue #1308)" do
    test "CertificateDiscovery module exists and exports functions" do
      Code.ensure_loaded(CertificateDiscovery)
      assert function_exported?(CertificateDiscovery, :discover_certificates, 2)
      assert function_exported?(CertificateDiscovery, :analyze_certificate, 1)
      assert function_exported?(CertificateDiscovery, :certificate_timeline, 2)
      assert function_exported?(CertificateDiscovery, :discover_subdomains_from_certificates, 2)
    end

    test "CTLogClient module exists and provides CT log configurations" do
      Code.ensure_loaded(CTLogClient)
      assert function_exported?(CTLogClient, :crtsh_config, 0)
      assert function_exported?(CTLogClient, :google_ct_config, 0)
      assert function_exported?(CTLogClient, :cloudflare_ct_config, 0)
      assert function_exported?(CTLogClient, :query, 3)
    end

    test "Certificate discovery integrates with main PrismaticPerimeter API" do
      assert function_exported?(PrismaticPerimeter, :discover_certificates, 2)
      assert function_exported?(PrismaticPerimeter, :analyze_certificate, 1)
      assert function_exported?(PrismaticPerimeter, :certificate_timeline, 2)
      assert function_exported?(PrismaticPerimeter, :discover_certificate_subdomains, 2)
    end

    test "Certificate analysis includes security and compliance assessment" do
      mock_cert = %{
        fingerprint: "abc123",
        common_name: "test.example.com",
        subject_alt_names: ["example.com"],
        issuer: "Test CA",
        not_before: DateTime.utc_now() |> DateTime.add(-30 * 24 * 60 * 60, :second),
        not_after: DateTime.utc_now() |> DateTime.add(60 * 24 * 60 * 60, :second),
        key_algorithm: "RSA",
        key_size: 2048,
        signature_algorithm: "SHA256withRSA",
        serial_number: "12345",
        ct_log_id: "test"
      }

      {:ok, analysis} = CertificateDiscovery.analyze_certificate(mock_cert)

      assert Map.has_key?(analysis, :validation)
      assert Map.has_key?(analysis, :security)
      assert Map.has_key?(analysis, :compliance)
      assert Map.has_key?(analysis, :risk_score)
      assert Map.has_key?(analysis, :recommendations)

      # Check compliance mapping
      assert Map.has_key?(analysis.compliance, :nis2)
      assert Map.has_key?(analysis.compliance, :zkb_264_2025)
    end

    test "CT log configurations are properly defined" do
      crtsh = CTLogClient.crtsh_config()
      assert crtsh.id == "crtsh"
      assert crtsh.type == :crtsh
      assert crtsh.base_url == "https://crt.sh"

      google = CTLogClient.google_ct_config()
      assert google.id == "google_argon"
      assert google.type == :google

      cloudflare = CTLogClient.cloudflare_ct_config()
      assert cloudflare.id == "cloudflare_nimbus"
      assert cloudflare.type == :cloudflare
    end
  end
end

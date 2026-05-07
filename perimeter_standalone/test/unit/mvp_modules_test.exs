defmodule PrismaticPerimeterWeb.MVPModulesTest do
  @moduledoc """
  Focused tests for MVP modules created for M46 milestone.
  Tests module existence, function exports, and basic functionality.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.Exposure.Analyzer
  alias PrismaticPerimeterWeb.CVE.Inference
  alias PrismaticPerimeterWeb.Breach.Detector
  alias PrismaticPerimeterWeb.Remediation.Recommender
  alias PrismaticPerimeterWeb.Audit.Exporter

  setup_all do
    # Start the GenServers for testing
    for module <- [Analyzer, Inference, Detector, Recommender, Exporter] do
      case Process.whereis(module) do
        nil -> start_supervised!(module)
        _pid -> :already_running
      end
    end

    :ok
  end

  # ===========================================================================
  # MVP-03: Exposure & Configuration Analysis Tests
  # ===========================================================================

  describe "MVP-03: Exposure.Analyzer" do
    test "module exports required functions" do
      assert function_exported?(Analyzer, :start_link, 1)
      assert function_exported?(Analyzer, :analyze, 1)
      assert function_exported?(Analyzer, :analyze, 2)
      assert function_exported?(Analyzer, :analyze_ssl, 1)
      assert function_exported?(Analyzer, :analyze_headers, 1)
      assert function_exported?(Analyzer, :analyze_dns_email, 1)
      assert function_exported?(Analyzer, :status, 0)
    end

    test "GenServer is running" do
      assert Process.whereis(Analyzer) != nil
    end

    test "status returns map with uptime" do
      status = Analyzer.status()
      assert is_map(status)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "analyze returns expected structure" do
      {:ok, result} = Analyzer.analyze("test.example.com")

      assert is_map(result)
      assert result.domain == "test.example.com"
      assert Map.has_key?(result, :ssl_tls)
      assert Map.has_key?(result, :headers)
      assert Map.has_key?(result, :dns_email)
      assert Map.has_key?(result, :overall_score)
      assert Map.has_key?(result, :findings)
    end

    test "analyze_ssl returns SSL configuration" do
      {:ok, ssl} = Analyzer.analyze_ssl("test.example.com")

      assert is_map(ssl)
      assert Map.has_key?(ssl, :grade)
      assert Map.has_key?(ssl, :protocol_version)
    end

    test "analyze_headers returns header analysis" do
      {:ok, headers} = Analyzer.analyze_headers("test.example.com")

      assert is_map(headers)
      assert Map.has_key?(headers, :present)
      assert Map.has_key?(headers, :missing_critical)
      assert Map.has_key?(headers, :score)
    end
  end

  # ===========================================================================
  # MVP-04: Passive CVE Inference Tests
  # ===========================================================================

  describe "MVP-04: CVE.Inference" do
    test "module exports required functions" do
      assert function_exported?(Inference, :start_link, 1)
      assert function_exported?(Inference, :infer, 1)
      assert function_exported?(Inference, :infer, 2)
      assert function_exported?(Inference, :detect_technologies, 1)
      assert function_exported?(Inference, :lookup_cves, 2)
      assert function_exported?(Inference, :status, 0)
    end

    test "GenServer is running" do
      assert Process.whereis(Inference) != nil
    end

    test "status returns map with signature count" do
      status = Inference.status()
      assert is_map(status)
      assert Map.has_key?(status, :tech_signatures_count)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "infer returns expected structure" do
      {:ok, result} = Inference.infer("test.example.com")

      assert is_map(result)
      assert result.domain == "test.example.com"
      assert Map.has_key?(result, :detected_technologies)
      assert Map.has_key?(result, :potential_cves)
      assert Map.has_key?(result, :risk_summary)
    end

    test "detect_technologies returns technology list" do
      {:ok, techs} = Inference.detect_technologies("test.example.com")

      assert is_list(techs)
    end
  end

  # ===========================================================================
  # MVP-06: Breach & Credential Exposure Detection Tests
  # ===========================================================================

  describe "MVP-06: Breach.Detector" do
    test "module exports required functions" do
      assert function_exported?(Detector, :start_link, 1)
      assert function_exported?(Detector, :detect, 1)
      assert function_exported?(Detector, :detect, 2)
      assert function_exported?(Detector, :has_breaches?, 1)
      assert function_exported?(Detector, :breach_count, 1)
      assert function_exported?(Detector, :status, 0)
    end

    test "GenServer is running" do
      assert Process.whereis(Detector) != nil
    end

    test "status returns privacy mode and GDPR compliance" do
      status = Detector.status()

      assert is_map(status)
      assert status.privacy_mode == :enabled
      assert status.gdpr_compliant == true
    end

    test "detect returns expected structure" do
      {:ok, result} = Detector.detect("test.example.com")

      assert is_map(result)
      assert result.domain == "test.example.com"
      assert Map.has_key?(result, :breach_summary)
      assert Map.has_key?(result, :breaches)
      assert Map.has_key?(result, :dark_web_mentions)
      assert Map.has_key?(result, :risk_assessment)
    end

    test "has_breaches? returns boolean" do
      result = Detector.has_breaches?("test.example.com")
      assert is_boolean(result)
    end

    test "breach_count returns integer" do
      count = Detector.breach_count("test.example.com")
      assert is_integer(count)
      assert count >= 0
    end
  end

  # ===========================================================================
  # MVP-08: Deterministic Remediation Recommendations Tests
  # ===========================================================================

  describe "MVP-08: Remediation.Recommender" do
    test "module exports required functions" do
      assert function_exported?(Recommender, :start_link, 1)
      assert function_exported?(Recommender, :recommend, 1)
      assert function_exported?(Recommender, :recommend, 2)
      assert function_exported?(Recommender, :get_recommendations, 1)
      assert function_exported?(Recommender, :prioritize, 1)
      assert function_exported?(Recommender, :status, 0)
      assert function_exported?(Recommender, :list_rules, 0)
      assert function_exported?(Recommender, :get_rule, 1)
    end

    test "GenServer is running" do
      assert Process.whereis(Recommender) != nil
    end

    test "status returns template count" do
      status = Recommender.status()

      assert is_map(status)
      assert Map.has_key?(status, :template_count)
      assert status.template_count > 0
    end

    test "recommend returns expected structure" do
      {:ok, result} = Recommender.recommend("test.example.com")

      assert is_map(result)
      assert result.domain == "test.example.com"
      assert Map.has_key?(result, :recommendations)
      assert Map.has_key?(result, :priority_summary)
      assert Map.has_key?(result, :compliance_alignment)
    end

    test "list_rules returns all templates" do
      rules = Recommender.list_rules()

      assert is_list(rules)
      refute Enum.empty?(rules)
    end

    test "get_rule returns specific rule" do
      {:ok, rule} = Recommender.get_rule(:ssl_upgrade)

      assert is_map(rule)
      assert rule.id == :ssl_upgrade
      assert Map.has_key?(rule, :title)
      assert Map.has_key?(rule, :category)
    end

    test "get_rule returns error for unknown rule" do
      assert {:error, :not_found} = Recommender.get_rule(:nonexistent_rule)
    end
  end

  # ===========================================================================
  # MVP-10: Audit Export & Deterministic Replay Tests
  # ===========================================================================

  describe "MVP-10: Audit.Exporter" do
    test "module exports required functions" do
      assert function_exported?(Exporter, :start_link, 1)
      assert function_exported?(Exporter, :export, 1)
      assert function_exported?(Exporter, :export, 2)
      assert function_exported?(Exporter, :export_json, 1)
      assert function_exported?(Exporter, :export_csv, 1)
      assert function_exported?(Exporter, :verify_integrity, 1)
      assert function_exported?(Exporter, :replay, 3)
      assert function_exported?(Exporter, :status, 0)
      assert function_exported?(Exporter, :create_snapshot, 2)
    end

    test "GenServer is running" do
      assert Process.whereis(Exporter) != nil
    end

    test "status returns supported formats and hash algorithm" do
      status = Exporter.status()

      assert is_map(status)
      assert Map.has_key?(status, :supported_formats)
      assert Map.has_key?(status, :hash_algorithm)
      assert :json in status.supported_formats
      assert :csv in status.supported_formats
      assert status.hash_algorithm == :sha3_256
    end

    test "export returns expected structure" do
      {:ok, result} = Exporter.export("test-workspace")

      assert is_map(result)
      assert result.workspace_id == "test-workspace"
      assert Map.has_key?(result, :records)
      assert Map.has_key?(result, :integrity)
      assert Map.has_key?(result, :metadata)
    end

    test "export_json returns JSON string" do
      {:ok, json} = Exporter.export_json("test-workspace")

      assert is_binary(json)
      # Should be valid JSON
      assert {:ok, _} = Jason.decode(json)
    end

    test "export_csv returns CSV string" do
      {:ok, csv} = Exporter.export_csv("test-workspace")

      assert is_binary(csv)
      assert String.contains?(csv, "id,timestamp,action,domain,actor")
    end

    test "verify_integrity validates hash format" do
      valid_hash = "a" |> String.duplicate(64)
      {:ok, verified} = Exporter.verify_integrity(valid_hash)
      assert verified == true

      {:ok, not_verified} = Exporter.verify_integrity("invalid")
      assert not_verified == false
    end

    test "create_snapshot returns snapshot with hash" do
      assessment = %{score: 85, findings: []}
      {:ok, snapshot} = Exporter.create_snapshot("test.example.com", assessment)

      assert is_map(snapshot)
      assert Map.has_key?(snapshot, :id)
      assert Map.has_key?(snapshot, :hash)
      assert Map.has_key?(snapshot, :timestamp)
      assert snapshot.domain == "test.example.com"
      assert String.length(snapshot.hash) == 64
    end
  end
end

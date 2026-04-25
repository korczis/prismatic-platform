defmodule PrismaticPerimeterWeb.E2E.M46CompleteTest do
  @moduledoc """
  End-to-end tests for M46 milestone completion.
  Tests all MVP capabilities with performance benchmarks.

  Issue #1309 - E2E workflow tests and performance benchmarks
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias PrismaticPerimeterWeb

  @test_domain "example.com"
  @performance_threshold_ms 5_000

  describe "E2E MVP Capabilities" do
    setup do
      # Services will be started as needed by the API calls
      :ok
    end

    test "complete asset discovery workflow with performance benchmark" do
      start_time = System.monotonic_time(:millisecond)

      # Phase 1: Discovery
      assert {:ok, surface} = PrismaticPerimeterWeb.discover(@test_domain, depth: :deep)
      assert surface.domain == @test_domain
      assert surface.assets != []
      assert surface.discovered_at

      # Phase 2: Risk Assessment
      assert {:ok, risk} = PrismaticPerimeterWeb.assess_risk(@test_domain)
      assert risk.score >= 0 and risk.score <= 1
      assert risk.level in [:minimal, :low, :medium, :high, :critical]
      assert risk.evidence_chain != []

      # Phase 3: Security Rating
      assert {:ok, rating} = PrismaticPerimeterWeb.security_rating(@test_domain)
      assert rating.grade in [:A, :B, :C, :D, :F]
      assert rating.score >= 300 and rating.score <= 900
      assert rating.industry_percentile >= 0 and rating.industry_percentile <= 100

      # Performance check
      elapsed_ms = System.monotonic_time(:millisecond) - start_time

      assert elapsed_ms < @performance_threshold_ms,
             "Discovery workflow took #{elapsed_ms}ms, expected < #{@performance_threshold_ms}ms"
    end

    test "continuous monitoring workflow with change detection" do
      # Start monitoring
      assert {:ok, monitor_id} =
               PrismaticPerimeterWeb.start_monitoring(@test_domain,
                 check_interval: 5,
                 alert_threshold: :medium
               )

      # Verify monitoring is active
      assert {:ok, status} = PrismaticPerimeterWeb.get_monitoring_status(monitor_id)
      assert status.active == true
      assert status.domain == @test_domain

      # Simulate change detection
      :timer.sleep(100)

      # Get attack surface
      assert {:ok, surface} = PrismaticPerimeterWeb.get_attack_surface(@test_domain)
      assert surface.last_scan

      # Stop monitoring
      assert :ok = PrismaticPerimeterWeb.stop_monitoring(monitor_id)

      # Verify stopped
      assert {:error, :monitor_not_found} = PrismaticPerimeterWeb.get_monitoring_status(monitor_id)
    end

    test "threat intelligence aggregation workflow" do
      start_time = System.monotonic_time(:millisecond)

      # Query threat intelligence
      assert {:ok, intel} = PrismaticPerimeterWeb.threat_intelligence(@test_domain)

      # Verify aggregated data
      assert is_list(intel.iocs)
      assert is_list(intel.threat_actors)
      assert is_list(intel.vulnerabilities)
      assert is_list(intel.data_leaks)
      assert intel.aggregated_at
      assert intel.sources != []

      # Performance check
      elapsed_ms = System.monotonic_time(:millisecond) - start_time
      assert elapsed_ms < 3000, "TI aggregation took #{elapsed_ms}ms, expected < 3000ms"
    end

    test "compliance assessment workflow for NIS2 and ZKB" do
      # Multi-framework assessment
      assert {:ok, assessment} =
               PrismaticPerimeterWeb.assess_compliance(
                 @test_domain,
                 [:nis2, :zkb_264_2025]
               )

      # Verify NIS2 compliance
      nis2 = assessment.nis2
      assert nis2.compliant in [true, false]
      assert nis2.score >= 0 and nis2.score <= 100
      assert nis2.requirements != []
      assert length(nis2.gaps) >= 0

      # Verify ZKB compliance
      zkb = assessment.zkb_264_2025
      assert zkb.compliant in [true, false]
      assert zkb.score >= 0 and zkb.score <= 100
      assert zkb.requirements != []
      assert length(zkb.gaps) >= 0

      # Individual assessments
      assert {:ok, _} = PrismaticPerimeterWeb.nis2_compliance(@test_domain)
      assert {:ok, _} = PrismaticPerimeterWeb.zkb_compliance(@test_domain)
    end

    test "risk scoring with evidence chain" do
      # Get risk assessment with evidence
      assert {:ok, risk} = PrismaticPerimeterWeb.assess_risk(@test_domain)

      # Verify evidence chain
      assert risk.score >= 0 and risk.score <= 1
      assert risk.evidence_chain != []

      Enum.each(risk.evidence_chain, fn evidence ->
        assert evidence.type in [:vulnerability, :exposure, :threat, :compliance]
        assert evidence.impact in [:minimal, :low, :medium, :high, :critical]
        assert evidence.confidence >= 0 and evidence.confidence <= 1
        assert evidence.source
      end)

      # Verify explainability
      assert risk.explanation
      assert String.length(risk.explanation) > 50
    end
  end

  describe "Performance Benchmarks" do
    @tag :benchmark
    test "discovery performance under load" do
      domains = Enum.map(1..10, fn i -> "test#{i}.example.com" end)

      # Parallel discovery
      tasks =
        Enum.map(domains, fn domain ->
          Task.async(fn ->
            start = System.monotonic_time(:millisecond)
            result = PrismaticPerimeterWeb.discover(domain, depth: :shallow)
            elapsed = System.monotonic_time(:millisecond) - start
            {domain, result, elapsed}
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # Verify all succeeded
      Enum.each(results, fn {domain, result, elapsed} ->
        assert {:ok, _} = result
        assert elapsed < 5000, "Discovery for #{domain} took #{elapsed}ms"
      end)

      # Calculate average
      avg_time =
        results
        |> Enum.map(fn {_, _, elapsed} -> elapsed end)
        |> Enum.sum()
        |> Kernel./(length(results))

      assert avg_time < 3000, "Average discovery time #{avg_time}ms exceeds threshold"
    end

    @tag :benchmark
    test "monitoring scalability" do
      # Start multiple monitors
      monitor_ids =
        Enum.map(1..50, fn i ->
          domain = "monitor#{i}.example.com"

          {:ok, id} =
            PrismaticPerimeterWeb.start_monitoring(domain,
              check_interval: 60,
              alert_threshold: :high
            )

          {domain, id}
        end)

      # Verify all active
      Enum.each(monitor_ids, fn {domain, id} ->
        assert {:ok, status} = PrismaticPerimeterWeb.get_monitoring_status(id)
        assert status.active == true
        assert status.domain == domain
      end)

      # Stop all monitors
      Enum.each(monitor_ids, fn {_, id} ->
        assert :ok = PrismaticPerimeterWeb.stop_monitoring(id)
      end)
    end

    @tag :benchmark
    test "threat intelligence aggregation performance" do
      # Measure aggregation time for various domains
      domains = ["google.com", "microsoft.com", "amazon.com", "cloudflare.com"]

      results =
        Enum.map(domains, fn domain ->
          start = System.monotonic_time(:millisecond)
          {:ok, intel} = PrismaticPerimeterWeb.threat_intelligence(domain)
          elapsed = System.monotonic_time(:millisecond) - start

          {domain, length(intel.iocs), elapsed}
        end)

      # Verify performance
      Enum.each(results, fn {domain, ioc_count, elapsed} ->
        assert elapsed < 5000,
               "TI aggregation for #{domain} (#{ioc_count} IOCs) took #{elapsed}ms"
      end)
    end

    @tag :benchmark
    test "concurrent security rating calculations" do
      domains = Enum.map(1..20, fn i -> "rating#{i}.example.com" end)

      # Concurrent rating calculations
      tasks =
        Enum.map(domains, fn domain ->
          Task.async(fn ->
            start = System.monotonic_time(:millisecond)
            result = PrismaticPerimeterWeb.security_rating(domain)
            elapsed = System.monotonic_time(:millisecond) - start
            {result, elapsed}
          end)
        end)

      results = Task.await_many(tasks, 30_000)

      # Verify all succeeded within time limit
      Enum.each(results, fn {result, elapsed} ->
        assert {:ok, rating} = result
        assert rating.grade in [:A, :B, :C, :D, :F]
        assert elapsed < 2000, "Rating calculation took #{elapsed}ms"
      end)
    end
  end

  describe "Integration Stress Tests" do
    @tag :stress
    test "full workflow under heavy load" do
      # Simulate 100 concurrent requests
      tasks =
        Enum.map(1..100, fn i ->
          Task.async(fn ->
            domain = "stress#{i}.example.com"

            # Full workflow
            with {:ok, _} <- PrismaticPerimeterWeb.discover(domain, depth: :shallow),
                 {:ok, _} <- PrismaticPerimeterWeb.assess_risk(domain),
                 {:ok, _} <- PrismaticPerimeterWeb.security_rating(domain),
                 {:ok, _} <- PrismaticPerimeterWeb.assess_compliance(domain, [:nis2]) do
              :ok
            else
              error -> {:error, error}
            end
          end)
        end)

      results = Task.await_many(tasks, 60_000)

      # Calculate success rate
      success_count = Enum.count(results, &(&1 == :ok))
      success_rate = success_count / length(results) * 100

      assert success_rate >= 95.0,
             "Success rate #{success_rate}% below 95% threshold"
    end
  end
end

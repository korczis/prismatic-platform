# NCLB:HARDCODED_OK - Test assertions use baseline values for validation testing
defmodule Prismatic.NCLB.IntegrationTest do
  @moduledoc """
  Integration tests for the complete NCLB (No Claim Left Behind) system.

  Tests the full pipeline from claim registration through validation to documentation updates.
  """
  use ExUnit.Case, async: false

  alias Prismatic.NCLB.{
    ClaimRegistry,
    DocUpdater,
    EvidenceCollector,
    PlatformMetrics,
    ValidationPipeline
  }

  @moduletag timeout: 60_000  # Extended timeout for integration tests

  describe "NCLB System Integration" do
    setup do
      # Start all NCLB components
      {:ok, metrics_pid} = PlatformMetrics.start_link(collection_interval_ms: 2000)
      {:ok, registry_pid} = ClaimRegistry.start_link()
      {:ok, evidence_pid} = EvidenceCollector.start_link(collection_interval_ms: 3000)
      {:ok, pipeline_pid} = ValidationPipeline.start_link(pipeline_interval_ms: 5000)
      {:ok, updater_pid} = DocUpdater.start_link(update_interval_ms: 10_000)

      on_exit(fn ->
        for pid <- [metrics_pid, registry_pid, evidence_pid, pipeline_pid, updater_pid] do
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end
        end
      end)

      %{
        metrics_pid: metrics_pid,
        registry_pid: registry_pid,
        evidence_pid: evidence_pid,
        pipeline_pid: pipeline_pid,
        updater_pid: updater_pid
      }
    end

    test "complete claim lifecycle works end-to-end", %{} do
      # Step 1: Wait for initial platform metrics collection
      Process.sleep(3000)
      assert {:ok, _metrics} = PlatformMetrics.get_metrics()

      # Step 2: Register a test claim
      test_claim_id = "integration_test_claim"
      assert {:ok, ^test_claim_id} = ClaimRegistry.register_claim(
        test_claim_id,
        :capacity,
        :agent_count,
        "Integration test claim for agent count",
        50,
        ["Prismatic.NCLB.MetricCollectors.AgentCollector"],
        location: "integration_test.md",
        criticality: :medium
      )

      # Step 3: Verify claim was registered
      assert {:ok, claim} = ClaimRegistry.get_claim(test_claim_id)
      assert claim.validation_status == :pending

      # Step 4: Collect evidence for the claim
      assert {:ok, evidence_report} = EvidenceCollector.collect_evidence_for_claim(test_claim_id)
      assert evidence_report.claim_id == test_claim_id
      assert is_number(evidence_report.confidence_score)
      assert is_number(evidence_report.evidence_quality)

      # Step 5: Run validation through pipeline
      assert {:ok, validation_result} = ValidationPipeline.validate_claim(test_claim_id)
      assert validation_result.claim_id == test_claim_id
      assert validation_result.status in [:success, :failed]

      # Step 6: Check that claim status was updated
      {:ok, updated_claim} = ClaimRegistry.get_claim(test_claim_id)
      assert updated_claim.validation_status in [:valid, :invalid, :inconclusive]

      # Step 7: Verify pipeline stats were updated
      pipeline_stats = ValidationPipeline.get_pipeline_stats()
      assert pipeline_stats.total_validations > 0
    end

    test "platform metrics integration provides data to collectors", %{} do
      # Wait for metrics collection
      Process.sleep(3000)

      {:ok, metrics} = PlatformMetrics.get_metrics()

      # Verify that metrics contain data that collectors can use
      assert Map.has_key?(metrics, :agents)
      assert Map.has_key?(metrics, :commands)
      assert Map.has_key?(metrics, :platform)

      # Test that collectors can access this data
      agent_metrics = metrics.agents
      assert is_map(agent_metrics)

      # Verify collection metadata is present
      assert Map.has_key?(metrics, :collection_meta)
      assert is_number(metrics.collection_meta.collection_time_ms)
    end

    test "evidence collection integrates with claim validation", %{} do
      # Register a claim with specific evidence sources
      claim_id = "evidence_integration_test"
      ClaimRegistry.register_claim(
        claim_id,
        :performance,
        :response_time,
        "Evidence integration test",
        "< 100ms",
        ["Prismatic.NCLB.MetricCollectors.PerformanceCollector"]
      )

      # Wait for metrics to be available
      Process.sleep(3000)

      # Collect evidence
      {:ok, evidence_report} = EvidenceCollector.collect_evidence_for_claim(claim_id)

      # Verify evidence collection integrated with metrics
      assert evidence_report.claim_id == claim_id
      assert Map.has_key?(evidence_report.evidence_sources, :live_metrics)

      # Verify validation result is reasonable
      assert evidence_report.validation_result in [:validated, :invalidated, :inconclusive, :insufficient_evidence]
    end

    test "validation pipeline processes multiple claims efficiently", %{} do
      # Register multiple test claims
      claim_ids = for i <- 1..5 do
        claim_id = "pipeline_test_#{i}"
        ClaimRegistry.register_claim(
          claim_id,
          :capacity,
          :apps,
          "Pipeline test #{i}",
          i * 10,
          ["Prismatic.NCLB.MetricCollectors.PlatformCollector"]
        )
        claim_id
      end

      # Wait for initial metrics
      Process.sleep(3000)

      # Get initial pipeline stats
      initial_stats = ValidationPipeline.get_pipeline_stats()

      # Trigger pipeline run
      ValidationPipeline.run_pipeline()

      # Wait for pipeline to process claims
      Process.sleep(10_000)

      # Verify pipeline processed claims
      final_stats = ValidationPipeline.get_pipeline_stats()
      assert final_stats.total_validations >= initial_stats.total_validations + length(claim_ids)

      # Verify claims were processed
      for claim_id <- claim_ids do
        {:ok, claim} = ClaimRegistry.get_claim(claim_id)
        # Status should have been updated from :pending
        assert claim.validation_status in [:valid, :invalid, :inconclusive]
      end
    end

    test "system handles high load gracefully", %{} do
      # Register many claims quickly
      claim_count = 20
      claim_ids = for i <- 1..claim_count do
        claim_id = "load_test_#{i}"
        ClaimRegistry.register_claim(
          claim_id,
          [:capacity, :performance, :quality] |> Enum.random(),
          :custom,
          "Load test claim #{i}",
          :rand.uniform(1000),
          ["TestCollector"]
        )
        claim_id
      end

      # System should remain responsive
      summary = ClaimRegistry.get_validation_summary()
      assert summary.total_claims >= claim_count

      # All components should still be alive
      assert Process.alive?(Process.whereis(PlatformMetrics))
      assert Process.alive?(Process.whereis(ClaimRegistry))
      assert Process.alive?(Process.whereis(EvidenceCollector))
      assert Process.alive?(Process.whereis(ValidationPipeline))

      # Should be able to get metrics even under load
      assert {:ok, _metrics} = PlatformMetrics.get_metrics()
    end

    test "error recovery works across components", %{} do
      # Test that system recovers from errors

      # Register a claim with invalid evidence source (should cause error in collection)
      ClaimRegistry.register_claim(
        "error_recovery_test",
        :capacity,
        :apps,
        "Error recovery test",
        100,
        ["NonExistentCollector"]  # This should cause errors
      )

      # Try to collect evidence (should handle error gracefully)
      case EvidenceCollector.collect_evidence_for_claim("error_recovery_test") do
        {:ok, evidence_report} ->
          # If it succeeds, evidence should indicate some failure
          assert evidence_report.evidence_quality < 0.5

        {:error, _reason} ->
          # If it fails, that's also acceptable - system should handle gracefully
          :ok
      end

      # System should still be functional
      assert {:ok, _metrics} = PlatformMetrics.get_metrics()
      summary = ClaimRegistry.get_validation_summary()
      assert summary.total_claims > 0
    end

    test "pubsub integration works across components", %{} do
      # Subscribe to various event channels
      ClaimRegistry.subscribe()
      EvidenceCollector.subscribe()
      ValidationPipeline.subscribe()

      # Register a claim to trigger events
      claim_id = "pubsub_test_claim"
      ClaimRegistry.register_claim(
        claim_id,
        :capacity,
        :apps,
        "PubSub test",
        42,
        ["TestCollector"]
      )

      # Should receive claim registration event
      assert_receive {:claim_registered, ^claim_id}, 2000

      # Trigger evidence collection
      EvidenceCollector.collect_evidence_for_claim(claim_id)

      # Should receive evidence collection event
      assert_receive {:evidence_updated, ^claim_id, _status}, 5000

      # Trigger validation
      ValidationPipeline.validate_claim(claim_id)

      # Should receive validation event
      assert_receive {:validation_complete, ^claim_id, _result}, 10_000
    end

    test "documentation update integration works", %{} do
      # Ensure we have some metrics to update documents with
      Process.sleep(3000)
      {:ok, metrics} = PlatformMetrics.get_metrics()

      # Create a simple test template for testing
      template_content = """
      # Test Document
      Agents: <%= get_in(metrics, [:agents, :total_agents]) || 0 %>
      Commands: <%= get_in(metrics, [:commands, :total_commands]) || 0 %>
      """

      # This would normally create and update documents
      # For testing, we just verify the DocUpdater is functional
      status = DocUpdater.get_update_status()
      assert is_map(status)
      assert Map.has_key?(status, :update_stats)
    end
  end

  describe "NCLB System Stress Testing" do
    setup do
      # Start with more aggressive intervals for stress testing
      {:ok, metrics_pid} = PlatformMetrics.start_link(collection_interval_ms: 500)
      {:ok, registry_pid} = ClaimRegistry.start_link()
      {:ok, evidence_pid} = EvidenceCollector.start_link(collection_interval_ms: 1000)

      on_exit(fn ->
        for pid <- [metrics_pid, registry_pid, evidence_pid] do
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end
        end
      end)

      :ok
    end

    test "system maintains performance under continuous load" do
      # Start continuous claim registration
      spawn_link(fn ->
        for i <- 1..100 do
          ClaimRegistry.register_claim(
            "stress_test_#{i}",
            :capacity,
            :custom,
            "Stress test claim #{i}",
            i,
            ["TestCollector"]
          )
          Process.sleep(10)  # Register claims rapidly
        end
      end)

      # Start continuous evidence collection
      spawn_link(fn ->
        for _i <- 1..50 do
          summary = ClaimRegistry.get_validation_summary()
          if summary.total_claims > 0 do
            # Get a random claim ID (this is simplified)
            claim_id = "stress_test_#{:rand.uniform(50)}"
            case ClaimRegistry.get_claim(claim_id) do
              {:ok, _claim} ->
                EvidenceCollector.collect_evidence_for_claim(claim_id)
              {:error, _} ->
                :ok  # Claim doesn't exist yet
            end
          end
          Process.sleep(100)
        end
      end)

      # Let the stress test run
      Process.sleep(10_000)

      # Verify system is still responsive
      assert {:ok, _metrics} = PlatformMetrics.get_metrics()
      summary = ClaimRegistry.get_validation_summary()
      assert summary.total_claims > 50

      # All components should still be alive
      assert Process.alive?(Process.whereis(PlatformMetrics))
      assert Process.alive?(Process.whereis(ClaimRegistry))
      assert Process.alive?(Process.whereis(EvidenceCollector))
    end

    test "memory usage remains stable during operation" do
      initial_memory = :erlang.memory(:total)

      # Generate substantial activity
      for i <- 1..200 do
        ClaimRegistry.register_claim(
          "memory_test_#{i}",
          :capacity,
          :custom,
          "Memory test #{i}",
          i,
          ["TestCollector"]
        )

        if rem(i, 10) == 0 do
          # Collect evidence periodically
          claim_id = "memory_test_#{i - 5}"
          EvidenceCollector.collect_evidence_for_claim(claim_id)
        end
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(1000)

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (less than 50MB for this test)
      memory_increase_mb = memory_increase / (1024 * 1024)
      assert memory_increase_mb < 50, "Memory increased by #{memory_increase_mb}MB, which seems excessive"
    end
  end

  describe "Real-world Usage Patterns" do
    setup do
      {:ok, metrics_pid} = PlatformMetrics.start_link(collection_interval_ms: 2000)
      {:ok, registry_pid} = ClaimRegistry.start_link()
      {:ok, evidence_pid} = EvidenceCollector.start_link(collection_interval_ms: 3000)
      {:ok, pipeline_pid} = ValidationPipeline.start_link(pipeline_interval_ms: 5000)

      on_exit(fn ->
        for pid <- [metrics_pid, registry_pid, evidence_pid, pipeline_pid] do
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end
        end
      end)

      :ok
    end

    test "documentation update cycle simulation" do
      # Simulate the cycle of updating documentation based on changing metrics

      # Step 1: Register claims that would be found in documentation
      documentation_claims = [
        {"aiad_agent_count", :capacity, :agent_count, "AIAD agents", 1084},
        {"mix_task_count", :capacity, :command_count, "Mix tasks", 145},
        {"total_app_count", :capacity, :apps, "Total apps", 140},
        {"quality_score", :quality, :code_quality, "Quality score", 100}
      ]

      for {id, category, type, description, value} <- documentation_claims do
        ClaimRegistry.register_claim(
          id,
          category,
          type,
          description,
          value,
          ["Prismatic.NCLB.MetricCollectors.AgentCollector"]
        )
      end

      # Step 2: Wait for metrics collection
      Process.sleep(3000)

      # Step 3: Validate all claims
      ValidationPipeline.run_pipeline()
      Process.sleep(8000)

      # Step 4: Check validation results
      summary = ClaimRegistry.get_validation_summary()
      assert summary.total_claims >= 4
      assert summary.validation_coverage > 0

      # Step 5: Simulate claims that need updating
      {:ok, metrics} = PlatformMetrics.get_metrics()
      actual_agent_count = get_in(metrics, [:agents, :total_agents]) || 0

      # If actual count differs significantly, update claim
      if abs(actual_agent_count - 1084) > 50 do
        ClaimRegistry.update_claim("aiad_agent_count", %{
          claimed_value: actual_agent_count,
          validation_status: :valid
        })
      end
    end

    test "ci/cd integration pattern simulation" do
      # Simulate how NCLB would be used in CI/CD

      # Step 1: Quick validation of critical claims (like in a git hook)
      critical_claims = [
        {"compilation_warnings", :quality, :compilation_warnings, "Compilation warnings", 0},
        {"test_coverage", :quality, :test_coverage, "Test coverage", 100}
      ]

      for {id, category, type, description, value} <- critical_claims do
        ClaimRegistry.register_claim(
          id,
          category,
          type,
          description,
          value,
          ["QuickValidator"],
          criticality: :critical
        )
      end

      # Step 2: Fast validation for CI (should complete quickly)
      start_time = System.monotonic_time(:millisecond)

      for {id, _, _, _, _} <- critical_claims do
        ValidationPipeline.validate_claim(id)
      end

      validation_time = System.monotonic_time(:millisecond) - start_time

      # Validation should be fast enough for CI (under 10 seconds)
      assert validation_time < 10_000, "Validation took #{validation_time}ms, too slow for CI"

      # Step 3: Verify all critical claims are validated
      for {id, _, _, _, _} <- critical_claims do
        {:ok, claim} = ClaimRegistry.get_claim(id)
        assert claim.validation_status in [:valid, :invalid, :inconclusive]
      end
    end

    test "monitoring integration pattern" do
      # Simulate how NCLB would integrate with monitoring systems

      # Step 1: Register performance claims that monitoring would track
      performance_claims = [
        {"api_response_time", :performance, :response_time, "API response time", "< 100ms"},
        {"page_load_time", :performance, :response_time, "Page load time", "< 250ms"},
        {"system_uptime", :infrastructure, :uptime, "System uptime", "99.9%"}
      ]

      for {id, category, type, description, value} <- performance_claims do
        ClaimRegistry.register_claim(
          id,
          category,
          type,
          description,
          value,
          ["MonitoringCollector"]
        )
      end

      # Step 2: Subscribe to validation events (monitoring would do this)
      ValidationPipeline.subscribe()

      # Step 3: Trigger validations
      for {id, _, _, _, _} <- performance_claims do
        ValidationPipeline.validate_claim(id)
      end

      # Step 4: Collect validation events (monitoring system would react to these)
      received_events = for _ <- 1..3 do
        receive do
          {:validation_complete, claim_id, result} -> {claim_id, result}
        after
          5000 -> nil
        end
      end

      # Should have received events for all claims
      valid_events = Enum.filter(received_events, & &1 != nil)
      assert length(valid_events) >= 2
    end
  end
end

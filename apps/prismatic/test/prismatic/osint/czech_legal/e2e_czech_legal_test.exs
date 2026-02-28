defmodule Prismatic.OSINT.CzechLegal.E2ETest do
  @moduledoc """
  End-to-end integration tests for Czech Legal OSINT MVP.

  Tests complete investigation workflows from initiation through
  aggregation, validating MCP Blackboard coordination, agent execution,
  and result synthesis.

  ## Test Categories

  1. Full Investigation Workflow - Complete happy path
  2. Agent Coordination - MCP Blackboard integration
  3. Error Recovery - Resilience and fallback handling
  4. Performance Validation - Timing and concurrency
  5. Data Consistency - Cross-agent result integrity
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.Test.CzechLegalTestHelpers

  # Helper for timing measurements (replaces E2ECase.measure_time/1)
  defp measure_time(fun) when is_function(fun, 0) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    end_time = System.monotonic_time(:millisecond)
    {end_time - start_time, result}
  end

  @moduletag :e2e
  @moduletag :czech_legal

  # Test configuration
  @test_timeout 10_000
  @standard_ico "12345678"
  @real_test_ico "21893641"

  setup do
    # Ensure blackboard is available
    {:ok, _} = ensure_blackboard_running()

    investigation_id = "e2e_test_#{System.unique_integer([:positive])}"

    on_exit(fn ->
      # Cleanup investigation frame
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end)

    {:ok, investigation_id: investigation_id}
  end

  # ============================================================================
  # 1. Full Investigation Workflow Tests
  # ============================================================================

  describe "full investigation workflow" do
    @tag timeout: @test_timeout
    test "completes company investigation with all agents", %{investigation_id: inv_id} do
      # Phase 1: Start Investigation
      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      assert metadata.investigation_id == inv_id
      assert metadata.entity_id == @standard_ico
      assert metadata.status == :in_progress
      assert length(metadata.agents_pending) == 4

      # Phase 2: Simulate Agent Executions
      isir_data = CzechLegalTestHelpers.generate_isir_data(count: 2, total_debt: 500_000)

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", isir_data,
          confidence: 0.92
        )

      court_data = CzechLegalTestHelpers.generate_court_cases_data(civil_count: 3)

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", court_data,
          confidence: 0.88
        )

      executors_data = CzechLegalTestHelpers.generate_executors_data(count: 1)

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", executors_data,
          confidence: 0.90
        )

      commercial_data = %{company_name: "Test Entity s.r.o.", ico: @standard_ico, active: true}

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(
          inv_id,
          "commercial_register_agent",
          commercial_data,
          confidence: 1.0
        )

      # Phase 3: Verify Investigation Complete
      assert BlackboardPublisher.investigation_complete?(inv_id) == true

      {:ok, final_metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert final_metadata.status == :ready_for_aggregation
      assert Enum.empty?(final_metadata.agents_pending)
      assert length(final_metadata.agents_complete) == 4

      # Phase 4: Retrieve All Results
      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      assert Map.has_key?(results, "isir_agent")
      assert Map.has_key?(results, "court_cases_agent")
      assert Map.has_key?(results, "executors_agent")
      assert Map.has_key?(results, "commercial_register_agent")

      # Phase 5: Verify Data Integrity
      isir_result = results["isir_agent"]
      assert isir_result.result.proceedings != nil
      assert isir_result.confidence == 0.92

      court_result = results["court_cases_agent"]
      assert court_result.result.civil != nil
      assert court_result.confidence == 0.88
    end

    @tag timeout: @test_timeout
    test "handles individual entity type investigation", %{investigation_id: inv_id} do
      # Start with individual entity type
      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "Jan Novák", entity_type: :individual)

      assert metadata.entity_type == :individual
      assert metadata.status == :in_progress

      # Complete with limited agent set for individual
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{proceedings: []})

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{civil: []})

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{proceedings: []})

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "commercial_register_agent", %{
          associations: []
        })

      assert BlackboardPublisher.investigation_complete?(inv_id) == true
    end

    @tag timeout: @test_timeout
    test "supports partial investigation completion", %{investigation_id: inv_id} do
      {:ok, _} =
        BlackboardPublisher.start_investigation(inv_id, @standard_ico,
          agents: [:isir, :executors]
        )

      # Complete only specified agents
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{proceedings: []})

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{proceedings: []})

      # Should be complete with just 2 agents
      assert BlackboardPublisher.investigation_complete?(inv_id) == true

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert map_size(results) == 2
    end
  end

  # ============================================================================
  # 2. Agent Coordination Tests
  # ============================================================================

  describe "MCP blackboard coordination" do
    test "agents can see each other's results during investigation", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      # First agent publishes
      isir_data = %{proceedings: [%{case_number: "INS 1/2024"}]}
      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", isir_data)

      # Second agent can query first agent's results
      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert Map.has_key?(results, "isir_agent")
      assert results["isir_agent"].result.proceedings != nil
    end

    test "concurrent agent publishing maintains data integrity", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      # Simulate concurrent publishing
      tasks =
        Enum.map(
          ["isir_agent", "court_cases_agent", "executors_agent", "commercial_register_agent"],
          fn agent_id ->
            Task.async(fn ->
              data = %{agent: agent_id, timestamp: DateTime.utc_now()}
              BlackboardPublisher.publish_agent_result(inv_id, agent_id, data)
            end)
          end
        )

      # Wait for all tasks
      results = Task.await_many(tasks, 5000)

      # Verify all succeeded
      assert Enum.all?(results, fn {:ok, _} -> true end)

      # Verify all results stored
      {:ok, stored_results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert map_size(stored_results) == 4
    end

    test "investigation status transitions correctly", %{investigation_id: inv_id} do
      {:ok, meta1} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)
      assert meta1.status == :in_progress

      # Partial completion
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{})

      {:ok, meta2} = BlackboardPublisher.get_metadata(inv_id)
      assert meta2.status == :in_progress
      assert length(meta2.agents_complete) == 2

      # Full completion
      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{})
      BlackboardPublisher.publish_agent_result(inv_id, "commercial_register_agent", %{})

      {:ok, meta3} = BlackboardPublisher.get_metadata(inv_id)
      assert meta3.status == :ready_for_aggregation
    end
  end

  # ============================================================================
  # 3. Error Recovery Tests
  # ============================================================================

  describe "error recovery and resilience" do
    test "handles missing investigation gracefully" do
      non_existent_id = "non_existent_#{System.unique_integer([:positive])}"

      # Should return error, not crash
      result = BlackboardPublisher.get_metadata(non_existent_id)
      assert {:error, _} = result
    end

    test "handles duplicate agent publishing", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      # First publish
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{version: 1})

      # Second publish (should update, not fail)
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{version: 2})

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      # Should have latest version
      assert results["isir_agent"].result.version == 2
    end

    test "investigation continues with partial agent failures", %{investigation_id: inv_id} do
      {:ok, _} =
        BlackboardPublisher.start_investigation(inv_id, @standard_ico,
          agents: [:isir, :executors]
        )

      # Only one agent completes successfully
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{status: :success})

      # Mark investigation as partially complete (manual intervention)
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{
          status: :failed,
          error: "API unavailable"
        })

      # Investigation should still be queryable
      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert map_size(results) == 2

      # Verify we can see the failure
      assert results["executors_agent"].result.status == :failed
    end

    test "cleanup removes all investigation data", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)
      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{data: "test"})

      # Cleanup
      :ok = BlackboardPublisher.cleanup_investigation(inv_id)

      # Should be gone
      result = BlackboardPublisher.get_metadata(inv_id)
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # 4. Performance Validation Tests
  # ============================================================================

  describe "performance validation" do
    test "investigation start completes within acceptable time", %{investigation_id: inv_id} do
      {time_ms, {:ok, _}} =
        measure_time(fn ->
          BlackboardPublisher.start_investigation(inv_id, @standard_ico)
        end)

      # Should complete in under 100ms
      assert time_ms < 100, "Investigation start took #{time_ms}ms, expected < 100ms"
    end

    test "agent result publishing is fast", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      large_data = %{
        proceedings: Enum.map(1..100, fn i -> %{case_number: "INS #{i}/2024"} end)
      }

      {time_ms, {:ok, _}} =
        measure_time(fn ->
          BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", large_data)
        end)

      # Should complete in under 50ms even with large data
      assert time_ms < 50, "Publishing took #{time_ms}ms, expected < 50ms"
    end

    test "handles multiple concurrent investigations", %{investigation_id: base_inv_id} do
      # Create 10 concurrent investigations
      investigation_ids = Enum.map(1..10, fn i -> "#{base_inv_id}_#{i}" end)

      tasks =
        Enum.map(investigation_ids, fn inv_id ->
          Task.async(fn ->
            {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

            {:ok, _} =
              BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{inv: inv_id})

            {:ok, _} =
              BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{inv: inv_id})

            {:ok, _} =
              BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{inv: inv_id})

            {:ok, _} =
              BlackboardPublisher.publish_agent_result(inv_id, "commercial_register_agent", %{
                inv: inv_id
              })

            {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
            {inv_id, map_size(results)}
          end)
        end)

      # Measure total time
      {total_time, results} = measure_time(fn -> Task.await_many(tasks, 30_000) end)

      # All should complete with 4 results each
      assert Enum.all?(results, fn {_inv_id, count} -> count == 4 end)

      # Should complete all 10 in under 5 seconds
      assert total_time < 5000, "10 investigations took #{total_time}ms, expected < 5000ms"

      # Cleanup
      Enum.each(investigation_ids, &BlackboardPublisher.cleanup_investigation/1)
    end
  end

  # ============================================================================
  # 5. Data Consistency Tests
  # ============================================================================

  describe "data consistency and integrity" do
    test "preserves confidence scores across operations", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      # Publish with specific confidence
      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{data: "test"},
          confidence: 0.95
        )

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert results["isir_agent"].confidence == 0.95
    end

    test "maintains timestamp ordering", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      # Publish in order with delays
      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{order: 1})
      Process.sleep(1100)

      {:ok, _} =
        BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{order: 2})

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      isir_ts = results["isir_agent"].timestamp
      court_ts = results["court_cases_agent"].timestamp

      # Timestamps should be in order (or equal due to second precision)
      assert DateTime.compare(isir_ts, court_ts) in [:lt, :eq]
    end

    test "generates valid aggregated result structure", %{investigation_id: inv_id} do
      # Create complete investigation
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, @standard_ico)

      isir_data = CzechLegalTestHelpers.generate_isir_data(count: 1, total_debt: 200_000)
      court_data = CzechLegalTestHelpers.generate_court_cases_data(civil_count: 2)
      executors_data = CzechLegalTestHelpers.generate_executors_data(count: 1, total_debt: 50_000)

      commercial_data = %{
        company_name: "Test Company s.r.o.",
        ico: @standard_ico,
        active: true
      }

      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", isir_data)
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", court_data)
      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", executors_data)

      BlackboardPublisher.publish_agent_result(
        inv_id,
        "commercial_register_agent",
        commercial_data
      )

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      # Verify all agent results have required structure
      Enum.each(results, fn {_agent_id, result} ->
        assert Map.has_key?(result, :timestamp)
        assert Map.has_key?(result, :result)
      end)

      # Verify total results count
      assert map_size(results) == 4
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp ensure_blackboard_running do
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil ->
        # Blackboard not running, but tests should still work with fallback
        {:ok, :fallback_mode}

      pid ->
        {:ok, pid}
    end
  end
end

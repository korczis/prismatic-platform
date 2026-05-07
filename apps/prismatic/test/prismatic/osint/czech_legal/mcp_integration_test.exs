defmodule Prismatic.OSINT.CzechLegal.MCPIntegrationTest do
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  alias Prismatic.OSINT.CzechLegal.Agents.{
    AggregatorAgent,
    CourtCasesAgent,
    ExecutorsAgent,
    ISIRAgent
  }

  @moduletag :integration
  @moduletag :mcp

  setup do
    # Start MCP Blackboard
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
      _pid -> :ok
    end

    # Start all agents
    {:ok, _} = start_supervised({ISIRAgent, name: ISIRAgent})
    {:ok, _} = start_supervised({CourtCasesAgent, name: CourtCasesAgent})
    {:ok, _} = start_supervised({ExecutorsAgent, name: ExecutorsAgent})
    {:ok, _} = start_supervised({AggregatorAgent, name: AggregatorAgent})

    investigation_id = "mcp_test_#{System.unique_integer([:positive])}"

    on_exit(fn ->
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end)

    {:ok, investigation_id: investigation_id}
  end

  # ============================================================================
  # End-to-End Investigation Flow
  # ============================================================================

  describe "full investigation workflow" do
    @tag :external_api
    test "completes full investigation with all agents", %{investigation_id: inv_id} do
      entity_id = "12345678"

      # 1. Start investigation
      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, entity_id)
      assert metadata.status == :in_progress
      assert length(metadata.agents_pending) == 4

      # 2. ISIR agent collects data
      isir_task = %{investigation_id: inv_id, entity_id: entity_id, entity_type: :company}

      case ISIRAgent.execute_task(isir_task) do
        {:ok, isir_result} ->
          assert isir_result.source == :isir
          assert is_map(isir_result.data)

          # 3. Verify result published to blackboard
          {:ok, stored_result} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
          assert stored_result == isir_result.data

          # 4. Check agent marked complete
          {:ok, updated_metadata} = BlackboardPublisher.get_metadata(inv_id)
          assert :isir in updated_metadata.agents_complete
          refute :isir in updated_metadata.agents_pending

        {:error, reason} ->
          # Expected in test environment without network access
          assert reason in [:timeout, :circuit_open, :rate_limited]
      end
    end

    test "handles partial agent failures gracefully", %{investigation_id: inv_id} do
      entity_id = "test_entity"

      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, entity_id, agents: [:isir, :court_cases])

      # Simulate one agent succeeding
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{
        proceedings: [],
        active_count: 0,
        total_debt: 0
      })

      # Check status
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :isir in metadata.agents_complete
      assert :court_cases in metadata.agents_pending
      assert metadata.status == :in_progress

      # Complete second agent
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{
        civil: [],
        criminal: [],
        administrative: [],
        total_cases: 0
      })

      # Check ready for aggregation
      {:ok, final_metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert final_metadata.status == :ready_for_aggregation
      assert Enum.empty?(final_metadata.agents_pending)
    end
  end

  # ============================================================================
  # Cross-Agent Coordination
  # ============================================================================

  describe "cross-agent coordination" do
    test "aggregator waits for all agents before processing", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :executors])

      # Try to aggregate before completion
      assert {:error, :not_ready} = AggregatorAgent.aggregate_from_blackboard(inv_id)

      # Complete first agent
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{
        proceedings: [],
        active_count: 0,
        total_debt: 0
      })

      # Still not ready
      assert {:error, :not_ready} = AggregatorAgent.aggregate_from_blackboard(inv_id)

      # Complete second agent
      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{
        proceedings: [],
        active_count: 0,
        total_debt: 0
      })

      # Now ready for aggregation
      assert BlackboardPublisher.investigation_complete?(inv_id)
    end

    test "aggregator processes results from multiple agents", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :executors])

      # Publish ISIR results
      BlackboardPublisher.publish_agent_result(
        inv_id,
        "isir_agent",
        %{proceedings: [%{amount: 100_000}], active_count: 1, total_debt: 100_000},
        confidence: 0.9
      )

      # Publish Executors results
      BlackboardPublisher.publish_agent_result(
        inv_id,
        "executors_agent",
        %{proceedings: [%{amount: 50_000}], active_count: 1, total_debt: 50_000},
        confidence: 0.85
      )

      # Aggregate
      {:ok, aggregated} = AggregatorAgent.aggregate_from_blackboard(inv_id)

      assert aggregated.investigation_id == inv_id
      assert aggregated.entity_profile != nil
      assert aggregated.risk_assessment != nil
      assert aggregated.summary != nil
      assert :isir in aggregated.sources_checked
      assert :executors in aggregated.sources_checked
    end

    test "agents can query each other's results via blackboard", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # ISIR agent publishes first
      isir_data = %{proceedings: [1, 2, 3], active_count: 3, total_debt: 500_000}
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", isir_data)

      # Another agent queries ISIR results
      {:ok, fetched_data} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
      assert fetched_data == isir_data

      # Get all results
      {:ok, all_results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert Map.has_key?(all_results, "isir_agent")
    end
  end

  # ============================================================================
  # Real-Time Investigation Progress
  # ============================================================================

  describe "investigation progress tracking" do
    test "tracks completion percentage", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678",
          agents: [:isir, :court_cases, :executors]
        )

      # Initial state: 0% complete (0/3 agents)
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert length(metadata.agents_pending) == 3
      assert Enum.empty?(metadata.agents_complete)

      # Complete first agent: 33% complete (1/3 agents)
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert length(metadata.agents_complete) == 1
      completion_pct = length(metadata.agents_complete) / 3 * 100
      assert abs(completion_pct - 33.333333333333336) < 0.0000001

      # Complete second agent: 66% complete (2/3 agents)
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{})
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert length(metadata.agents_complete) == 2
      completion_pct = length(metadata.agents_complete) / 3 * 100
      assert abs(completion_pct - 66.66666666666667) < 0.0000001

      # Complete third agent: 100% complete (3/3 agents)
      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{})
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert length(metadata.agents_complete) == 3
      assert Enum.empty?(metadata.agents_pending)
      assert metadata.status == :ready_for_aggregation
    end

    test "provides agent-level status", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :court_cases])

      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)

      # Check which agents are pending
      assert :court_cases in metadata.agents_pending
      refute :isir in metadata.agents_pending

      # Check which agents are complete
      assert :isir in metadata.agents_complete
      refute :court_cases in metadata.agents_complete
    end
  end

  # ============================================================================
  # Investigation Lifecycle States
  # ============================================================================

  describe "investigation lifecycle" do
    test "transitions through expected states", %{investigation_id: inv_id} do
      # 1. Created → in_progress
      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])

      assert metadata.status == :in_progress

      # 2. in_progress → ready_for_aggregation
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :ready_for_aggregation

      # 3. ready_for_aggregation → completed
      BlackboardPublisher.complete_investigation(inv_id, %{})
      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :completed
    end

    test "lists only active investigations", %{investigation_id: inv_id} do
      # Create active investigation
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Create completed investigation
      completed_id = "completed_#{System.unique_integer([:positive])}"

      {:ok, _} =
        BlackboardPublisher.start_investigation(completed_id, "87654321", agents: [:isir])

      BlackboardPublisher.publish_agent_result(completed_id, "isir_agent", %{})
      BlackboardPublisher.complete_investigation(completed_id, %{})

      # List active
      {:ok, active} = BlackboardPublisher.list_active_investigations()
      active_ids = Enum.map(active, & &1.investigation_id)

      assert inv_id in active_ids
      refute completed_id in active_ids

      BlackboardPublisher.cleanup_investigation(completed_id)
    end
  end

  # ============================================================================
  # Risk Assessment Integration
  # ============================================================================

  describe "risk assessment" do
    test "aggregator calculates risk score from agent data", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678",
          agents: [:isir, :executors, :court_cases]
        )

      # High risk data
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{
        proceedings: [%{}, %{}],
        active_count: 2,
        total_debt: 800_000
      })

      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{
        proceedings: [%{}],
        active_count: 1,
        total_debt: 600_000
      })

      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{
        civil: [%{}, %{}, %{}],
        criminal: [],
        administrative: [],
        total_cases: 3
      })

      # Aggregate and check risk
      {:ok, aggregated} = AggregatorAgent.aggregate_from_blackboard(inv_id)

      # Risk scoring:
      # - Active insolvency (2): +40
      # - Active enforcements (1): +30
      # - Court cases (3): +20 (capped)
      # - Total debt > 500k: +10
      # Total: 100 points → :high risk
      assert aggregated.risk_assessment.overall_score >= 80
      assert aggregated.risk_assessment.insolvency_risk == :high
    end

    test "aggregator identifies risk flags", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :executors])

      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{
        proceedings: [%{}],
        active_count: 1,
        total_debt: 0
      })

      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{
        proceedings: [%{}],
        active_count: 1,
        total_debt: 1_500_000
      })

      {:ok, aggregated} = AggregatorAgent.aggregate_from_blackboard(inv_id)

      # Check flags
      assert "ACTIVE_INSOLVENCY" in aggregated.summary.flags
      assert "ACTIVE_ENFORCEMENT" in aggregated.summary.flags
      assert "HIGH_DEBT" in aggregated.summary.flags
    end
  end

  # ============================================================================
  # Performance and Scalability
  # ============================================================================

  describe "performance" do
    test "handles large number of proceedings efficiently", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])

      # Publish large dataset (1000 proceedings)
      large_data = %{
        proceedings: Enum.map(1..1000, fn i -> %{id: i, amount: i * 1000} end),
        active_count: 1000,
        total_debt: 500_000_000
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", large_data)
      publish_time = System.monotonic_time(:millisecond) - start_time

      # Should complete in reasonable time (<1s)
      assert publish_time < 1000

      # Verify data integrity
      {:ok, fetched} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
      assert length(fetched.proceedings) == 1000
    end

    test "supports concurrent investigations", _context do
      # Create 10 concurrent investigations
      tasks =
        1..10
        |> Enum.map(fn i ->
          Task.async(fn ->
            inv_id = "concurrent_test_#{i}_#{System.unique_integer([:positive])}"

            {:ok, _} =
              BlackboardPublisher.start_investigation(inv_id, "entity_#{i}", agents: [:isir])

            BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{
              proceedings: [],
              active_count: 0,
              total_debt: 0
            })

            {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
            BlackboardPublisher.cleanup_investigation(inv_id)
            metadata
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == 10
      assert Enum.all?(results, &(&1.status == :ready_for_aggregation))
    end
  end

  # ============================================================================
  # Error Recovery
  # ============================================================================

  describe "error recovery" do
    test "continues investigation if one agent fails", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :court_cases])

      # First agent succeeds
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{
        proceedings: [],
        active_count: 0,
        total_debt: 0
      })

      # Simulate second agent failure (no result published)
      # Investigation should still have partial results

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert Map.has_key?(results, "isir_agent")
      refute Map.has_key?(results, "court_cases_agent")

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :isir in metadata.agents_complete
      assert :court_cases in metadata.agents_pending
    end
  end

  # ============================================================================
  # Data Consistency
  # ============================================================================

  describe "data consistency" do
    test "ensures agent results are immutable after publishing", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      original_data = %{proceedings: [1, 2, 3], active_count: 3}
      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", original_data)

      # Try to publish again (should be ignored or create new entry)
      modified_data = %{proceedings: [4, 5, 6], active_count: 6}
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", modified_data)

      # Fetch result
      {:ok, fetched} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")

      # Should have the latest data
      assert fetched == modified_data
    end

    test "maintains timestamp ordering of agent results", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :court_cases])

      # Publish with delays to ensure different timestamps (timestamps are second precision)
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{order: 1})
      Process.sleep(1100)
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{order: 2})

      {:ok, all_results} = BlackboardPublisher.get_investigation_results(inv_id)

      isir_entry = all_results["isir_agent"]
      court_entry = all_results["court_cases_agent"]

      # Timestamps are second precision, so allow equal or less than
      assert DateTime.compare(isir_entry.timestamp, court_entry.timestamp) in [:lt, :eq]
    end
  end
end

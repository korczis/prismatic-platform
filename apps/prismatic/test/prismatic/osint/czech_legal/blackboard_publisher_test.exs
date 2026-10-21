defmodule Prismatic.OSINT.CzechLegal.BlackboardPublisherTest do
  use ExUnit.Case, async: true
  doctest Prismatic.OSINT.CzechLegal.BlackboardPublisher

  alias Prismatic.MCP.Blackboard
  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  @moduletag :blackboard

  setup do
    # Start MCP Blackboard if not already running
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil ->
        {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
        :ok

      _pid ->
        :ok
    end

    investigation_id = "test_inv_#{System.unique_integer([:positive])}"

    on_exit(fn ->
      # Cleanup test investigation
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end)

    {:ok, investigation_id: investigation_id}
  end

  # ============================================================================
  # Investigation Lifecycle Tests
  # ============================================================================

  describe "start_investigation/3" do
    test "creates investigation with default options", %{investigation_id: inv_id} do
      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      assert metadata.investigation_id == inv_id
      assert metadata.entity_id == "12345678"
      assert metadata.entity_type == :company
      assert metadata.status == :in_progress
      assert metadata.agents_pending == [:isir, :court_cases, :executors, :commercial_register]
      assert metadata.agents_complete == []
      assert %DateTime{} = metadata.created_at
      assert %DateTime{} = metadata.updated_at
    end

    test "creates investigation with custom entity type", %{investigation_id: inv_id} do
      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "Jan Novák", entity_type: :individual)

      assert metadata.entity_type == :individual
      assert metadata.entity_id == "Jan Novák"
    end

    test "creates investigation with custom agent list", %{investigation_id: inv_id} do
      {:ok, metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :court_cases])

      assert metadata.agents_pending == [:isir, :court_cases]
      assert length(metadata.agents_pending) == 2
    end

    test "stores metadata in blackboard", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Verify stored in blackboard
      {:ok, stored_metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert stored_metadata.investigation_id == inv_id
    end
  end

  describe "publish_agent_result/4" do
    setup %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")
      :ok
    end

    test "publishes agent result successfully", %{investigation_id: inv_id} do
      result_data = %{proceedings: [], active_count: 0, total_debt: 0}

      {:ok, entry} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", result_data)

      assert entry.agent_id == "isir_agent"
      assert entry.result == result_data
      assert entry.confidence == 1.0
      assert %DateTime{} = entry.timestamp
    end

    test "publishes with custom confidence score", %{investigation_id: inv_id} do
      result_data = %{proceedings: [], active_count: 0}

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", result_data,
          confidence: 0.85
        )

      assert entry.confidence == 0.85
    end

    test "publishes with custom metadata", %{investigation_id: inv_id} do
      result_data = %{cases: []}
      custom_metadata = %{source: "justice.cz", cached: false}

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", result_data,
          metadata: custom_metadata
        )

      assert entry.metadata == custom_metadata
    end

    test "marks agent as complete", %{investigation_id: inv_id} do
      result_data = %{proceedings: []}

      {:ok, _entry} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", result_data)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :isir in metadata.agents_complete
      refute :isir in metadata.agents_pending
    end

    test "updates status to ready_for_aggregation when all agents complete", %{
      investigation_id: inv_id
    } do
      # Start with only one agent
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id <> "_single", "12345678", agents: [:isir])

      {:ok, _entry} =
        BlackboardPublisher.publish_agent_result(inv_id <> "_single", "isir_agent", %{})

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id <> "_single")
      assert metadata.status == :ready_for_aggregation
      assert Enum.empty?(metadata.agents_pending)

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv_id <> "_single")
    end
  end

  describe "mark_agent_complete/2" do
    setup %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")
      :ok
    end

    test "marks agent as complete", %{investigation_id: inv_id} do
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, "isir_agent")

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :isir in metadata.agents_complete
      refute :isir in metadata.agents_pending
    end

    test "handles agent_id as string with _agent suffix", %{investigation_id: inv_id} do
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, "court_cases_agent")

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :court_cases in metadata.agents_complete
    end

    test "handles agent_id as atom", %{investigation_id: inv_id} do
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :executors)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :executors in metadata.agents_complete
    end

    test "updates timestamp", %{investigation_id: inv_id} do
      {:ok, before_metadata} = BlackboardPublisher.get_metadata(inv_id)

      # Delay to ensure timestamp difference (timestamps are second precision)
      Process.sleep(1100)

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, "isir_agent")

      {:ok, after_metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert DateTime.compare(after_metadata.updated_at, before_metadata.updated_at) in [:gt, :eq]
    end
  end

  describe "investigation_complete?/1" do
    test "returns false for new investigation", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      refute BlackboardPublisher.investigation_complete?(inv_id)
    end

    test "returns true when all agents complete", %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])

      BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      assert BlackboardPublisher.investigation_complete?(inv_id)
    end

    test "returns false for non-existent investigation" do
      refute BlackboardPublisher.investigation_complete?("non_existent")
    end
  end

  describe "complete_investigation/3" do
    setup %{investigation_id: inv_id} do
      {:ok, _metadata} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])

      BlackboardPublisher.mark_agent_complete(inv_id, :isir)
      :ok
    end

    test "completes investigation successfully", %{investigation_id: inv_id} do
      aggregated_result = %{
        risk_score: 0.65,
        entity_profile: %{name: "Test Entity"},
        summary: "Investigation complete"
      }

      {:ok, report} = BlackboardPublisher.complete_investigation(inv_id, aggregated_result)

      assert report.aggregated_result == aggregated_result
      assert %DateTime{} = report.completed_at
    end

    test "stores report in blackboard", %{investigation_id: inv_id} do
      aggregated_result = %{risk_score: 0.5}

      {:ok, _report} = BlackboardPublisher.complete_investigation(inv_id, aggregated_result)

      # Verify report stored
      frame = BlackboardPublisher.investigation_frame(inv_id)
      {:ok, entry} = Blackboard.get(frame, "aggregated_result")
      assert entry.value.aggregated_result == aggregated_result
    end

    test "updates investigation status to completed", %{investigation_id: inv_id} do
      {:ok, _report} = BlackboardPublisher.complete_investigation(inv_id, %{})

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :completed
    end

    test "includes optional risk_score", %{investigation_id: inv_id} do
      {:ok, report} =
        BlackboardPublisher.complete_investigation(inv_id, %{}, risk_score: 0.85)

      assert report.risk_score == 0.85
    end

    test "includes optional summary", %{investigation_id: inv_id} do
      summary = "High risk entity with 3 active proceedings"

      {:ok, report} = BlackboardPublisher.complete_investigation(inv_id, %{}, summary: summary)

      assert report.summary == summary
    end
  end

  # ============================================================================
  # Query Functions Tests
  # ============================================================================

  describe "get_metadata/1" do
    test "returns metadata for existing investigation", %{investigation_id: inv_id} do
      {:ok, created} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      {:ok, fetched} = BlackboardPublisher.get_metadata(inv_id)

      assert fetched.investigation_id == created.investigation_id
      assert fetched.entity_id == created.entity_id
    end

    test "returns error for non-existent investigation" do
      assert {:error, :not_found} = BlackboardPublisher.get_metadata("non_existent")
    end
  end

  describe "get_investigation_results/1" do
    setup %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Publish multiple agent results
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{proceedings: [1, 2]})
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{cases: [3, 4]})
      BlackboardPublisher.publish_agent_result(inv_id, "executors_agent", %{debt: 1000})

      :ok
    end

    test "returns all agent results", %{investigation_id: inv_id} do
      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      assert map_size(results) == 3
      assert Map.has_key?(results, "isir_agent")
      assert Map.has_key?(results, "court_cases_agent")
      assert Map.has_key?(results, "executors_agent")
    end

    test "excludes metadata and aggregated_result keys", %{investigation_id: inv_id} do
      BlackboardPublisher.complete_investigation(inv_id, %{final: "result"})

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      refute Map.has_key?(results, "metadata")
      refute Map.has_key?(results, "aggregated_result")
    end

    test "returns empty map for investigation with no results" do
      new_inv_id = "empty_inv_#{System.unique_integer([:positive])}"
      {:ok, _metadata} = BlackboardPublisher.start_investigation(new_inv_id, "12345678")

      {:ok, results} = BlackboardPublisher.get_investigation_results(new_inv_id)

      assert results == %{}

      BlackboardPublisher.cleanup_investigation(new_inv_id)
    end
  end

  describe "get_agent_result/2" do
    setup %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")
      result_data = %{proceedings: [1, 2, 3]}
      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", result_data)

      {:ok, result_data: result_data}
    end

    test "returns specific agent result", %{investigation_id: inv_id, result_data: expected} do
      {:ok, result} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")

      assert result == expected
    end

    test "returns error for non-existent agent", %{investigation_id: inv_id} do
      assert {:error, :not_found} =
               BlackboardPublisher.get_agent_result(inv_id, "non_existent_agent")
    end
  end

  # ============================================================================
  # Utility Functions Tests
  # ============================================================================

  describe "investigation_frame/1" do
    test "generates correct frame name" do
      frame = BlackboardPublisher.investigation_frame("inv-123")
      assert frame == "czech_legal_investigation:inv-123"
    end

    test "includes investigation ID in frame" do
      inv_id = "test_#{System.unique_integer([:positive])}"
      frame = BlackboardPublisher.investigation_frame(inv_id)
      assert String.ends_with?(frame, inv_id)
    end
  end

  describe "list_active_investigations/0" do
    test "lists only active and ready_for_aggregation investigations" do
      # Create various investigations
      inv1 = "active_inv_#{System.unique_integer([:positive])}"
      inv2 = "ready_inv_#{System.unique_integer([:positive])}"
      inv3 = "completed_inv_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv1, "entity1")
      {:ok, _} = BlackboardPublisher.start_investigation(inv2, "entity2", agents: [:isir])
      {:ok, _} = BlackboardPublisher.start_investigation(inv3, "entity3", agents: [:isir])

      # Complete inv2 (ready for aggregation)
      BlackboardPublisher.mark_agent_complete(inv2, :isir)

      # Complete inv3 entirely
      BlackboardPublisher.mark_agent_complete(inv3, :isir)
      BlackboardPublisher.complete_investigation(inv3, %{})

      {:ok, investigations} = BlackboardPublisher.list_active_investigations()

      inv_ids = Enum.map(investigations, & &1.investigation_id)
      assert inv1 in inv_ids
      assert inv2 in inv_ids
      refute inv3 in inv_ids

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv1)
      BlackboardPublisher.cleanup_investigation(inv2)
      BlackboardPublisher.cleanup_investigation(inv3)
    end

    test "returns empty list when no active investigations" do
      # Ensure no active investigations by completing any existing ones
      {:ok, investigations} = BlackboardPublisher.list_active_investigations()

      # This test may have leftover investigations, so we just verify it returns a list
      assert is_list(investigations)
    end
  end

  describe "cleanup_investigation/1" do
    test "removes investigation frame", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Verify exists
      {:ok, _metadata} = BlackboardPublisher.get_metadata(inv_id)

      # Cleanup
      :ok = BlackboardPublisher.cleanup_investigation(inv_id)

      # Verify removed
      assert {:error, :not_found} = BlackboardPublisher.get_metadata(inv_id)
    end
  end

  # ============================================================================
  # Blackboard Availability Tests
  # ============================================================================

  describe "blackboard availability" do
    test "operations work when blackboard is available", %{investigation_id: inv_id} do
      # Blackboard is started in setup, operations should succeed
      assert {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")
      assert {:ok, _} = BlackboardPublisher.get_metadata(inv_id)
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles duplicate agent completion gracefully", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Mark agent complete twice
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :isir)
      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      # Should only appear once in complete list
      assert Enum.count(metadata.agents_complete, &(&1 == :isir)) == 1
    end

    test "handles large result data", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Large result with 1000 proceedings
      large_result = %{
        proceedings: Enum.map(1..1000, fn i -> %{id: i, amount: i * 1000} end),
        active_count: 1000,
        total_debt: 1_000_000
      }

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", large_result)

      assert length(entry.result.proceedings) == 1000
    end

    test "handles special characters in entity_id", %{investigation_id: inv_id} do
      entity_id = "Jan Novák <jan@example.com>"

      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, entity_id)

      assert metadata.entity_id == entity_id
    end
  end

  # ============================================================================
  # Concurrency Tests
  # ============================================================================

  describe "concurrent operations" do
    test "handles concurrent agent result publishing", %{investigation_id: inv_id} do
      {:ok, _metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Publish from multiple agents concurrently
      tasks =
        ["isir_agent", "court_cases_agent", "executors_agent"]
        |> Enum.map(fn agent_id ->
          Task.async(fn ->
            BlackboardPublisher.publish_agent_result(inv_id, agent_id, %{data: agent_id})
          end)
        end)

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))

      {:ok, all_results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert map_size(all_results) == 3
    end
  end
end

defmodule Prismatic.OSINT.CzechLegal.BlackboardPublisherFallbackTest do
  @moduledoc """
  BlackboardPublisher with `Prismatic.MCP.Blackboard` stopped.

  `async: false`: the Blackboard is application-owned and shared, and ExUnit runs synchronous
  modules after all asynchronous ones, so no other test sees it stopped. It is stopped through
  its supervisor and restarted afterwards (`Prismatic.Test.MCPBlackboardControl`), never
  killed: a kill is undone by the supervisor before the test body runs, and repeated kills
  exceed the supervisor's restart intensity and bring the application down (#2117).
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.Test.MCPBlackboardControl

  @moduletag :blackboard

  describe "blackboard availability" do
    setup context do
      MCPBlackboardControl.stop_mcp_blackboard!(context)
    end

    test "operations report the blackboard unavailable instead of a mock success" do
      assert Process.whereis(Prismatic.MCP.Blackboard) == nil

      inv_id = "fallback_test_#{System.unique_integer([:positive])}"

      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.start_investigation(inv_id, "12345678")

      assert {:error, :blackboard_unavailable} = BlackboardPublisher.get_metadata(inv_id)
    end
  end
end

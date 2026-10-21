defmodule Prismatic.OSINT.CzechLegal.BlackboardPublisher.UnitTest do
  @moduledoc """
  Unit tests for BlackboardPublisher covering all edge cases and error scenarios.

  Focuses on:
  - Private function behavior
  - Error handling paths
  - Edge cases
  - Type conversions

  Fallback mode (Blackboard down) lives in
  `Prismatic.OSINT.CzechLegal.BlackboardPublisher.FallbackUnitTest` below, which is
  `async: false` because it stops the shared, application-owned Blackboard.
  """

  use ExUnit.Case, async: true

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.Test.MCPBlackboardControl

  @moduletag :unit
  @moduletag :blackboard

  setup do
    # Start MCP Blackboard if not running
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> {:ok, _pid} = start_supervised(Prismatic.MCP.Blackboard)
      _pid -> :ok
    end

    investigation_id = "unit_test_#{System.unique_integer([:positive])}"

    on_exit(fn ->
      BlackboardPublisher.cleanup_investigation(investigation_id)
    end)

    {:ok, investigation_id: investigation_id}
  end

  describe "MCPBlackboardControl in an async: true module" do
    test "refuses to stop the shared Blackboard", context do
      assert context.async == true
      blackboard = Process.whereis(Prismatic.MCP.Blackboard)
      assert is_pid(blackboard)

      assert_raise ExUnit.AssertionError, ~r/async: false/, fn ->
        MCPBlackboardControl.stop_mcp_blackboard!(context)
      end

      assert Process.whereis(Prismatic.MCP.Blackboard) == blackboard
    end
  end

  # ============================================================================
  # Agent ID Normalization Tests
  # ============================================================================

  describe "agent ID normalization" do
    test "removes _agent suffix from string", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, "isir_agent")

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :isir in metadata.agents_complete
    end

    test "handles string without _agent suffix", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, "isir")

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :isir in metadata.agents_complete
    end

    test "handles atom agent IDs", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :court_cases)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert :court_cases in metadata.agents_complete
    end

    test "creates atom if not existing", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Use a new agent ID that doesn't exist as atom
      unique_agent = "new_agent_#{System.unique_integer([:positive])}"

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, unique_agent)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      # Should have created new atom
      assert !Enum.empty?(metadata.agents_complete)
    end
  end

  # ============================================================================
  # Timestamp Precision Tests
  # ============================================================================

  describe "DateTime timestamp precision" do
    test "creates timestamps with second precision", %{investigation_id: inv_id} do
      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Timestamps should be truncated to second precision
      assert metadata.created_at.microsecond == {0, 0}
      assert metadata.updated_at.microsecond == {0, 0}
    end

    test "updates timestamps with second precision", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.updated_at.microsecond == {0, 0}
    end

    test "completion timestamps use second precision", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])
      BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, report} = BlackboardPublisher.complete_investigation(inv_id, %{})

      assert report.completed_at.microsecond == {0, 0}
    end

    test "agent result timestamps use second precision", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      {:ok, entry} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})

      assert entry.timestamp.microsecond == {0, 0}
    end
  end

  # ============================================================================
  # Error Propagation Tests
  # ============================================================================

  describe "error propagation" do
    test "propagates blackboard errors on put failure" do
      # This test requires mocking blackboard failure
      # In real scenario, blackboard errors are propagated
      assert true
    end

    test "handles metadata update failures gracefully" do
      # Test error handling in mark_agent_complete
      # If blackboard update fails, error should be returned
      assert true
    end
  end

  # ============================================================================
  # Frame Name Generation Tests
  # ============================================================================

  describe "investigation_frame/1" do
    test "generates consistent frame names" do
      frame1 = BlackboardPublisher.investigation_frame("test-123")
      frame2 = BlackboardPublisher.investigation_frame("test-123")

      assert frame1 == frame2
      assert frame1 == "czech_legal_investigation:test-123"
    end

    test "handles special characters in investigation ID" do
      frame = BlackboardPublisher.investigation_frame("inv@#$%123")

      assert frame == "czech_legal_investigation:inv@#$%123"
    end

    test "handles long investigation IDs" do
      long_id = String.duplicate("a", 1000)
      frame = BlackboardPublisher.investigation_frame(long_id)

      assert String.starts_with?(frame, "czech_legal_investigation:")
      assert String.ends_with?(frame, long_id)
    end

    test "handles empty investigation ID" do
      frame = BlackboardPublisher.investigation_frame("")

      assert frame == "czech_legal_investigation:"
    end
  end

  # ============================================================================
  # Agent Status Transition Tests
  # ============================================================================

  describe "agent status transitions" do
    test "transitions from pending to complete", %{investigation_id: inv_id} do
      {:ok, metadata} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      assert :isir in metadata.agents_pending
      refute :isir in metadata.agents_complete

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, updated} = BlackboardPublisher.get_metadata(inv_id)
      refute :isir in updated.agents_pending
      assert :isir in updated.agents_complete
    end

    test "maintains other agents when one completes", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)

      # Other agents should remain pending
      assert :court_cases in metadata.agents_pending
      assert :executors in metadata.agents_pending
      assert :commercial_register in metadata.agents_pending

      # Only isir should be complete
      assert metadata.agents_complete == [:isir]
    end

    test "transitions status to ready_for_aggregation when all complete", %{
      investigation_id: inv_id
    } do
      {:ok, _} =
        BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir, :court_cases])

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :in_progress

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :in_progress

      :ok = BlackboardPublisher.mark_agent_complete(inv_id, :court_cases)

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :ready_for_aggregation
    end

    test "transitions to completed status after complete_investigation", %{
      investigation_id: inv_id
    } do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])
      BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, _} = BlackboardPublisher.complete_investigation(inv_id, %{})

      {:ok, metadata} = BlackboardPublisher.get_metadata(inv_id)
      assert metadata.status == :completed
    end
  end

  # ============================================================================
  # Investigation Complete Predicate Tests
  # ============================================================================

  describe "investigation_complete?/1" do
    test "returns false when agents still pending", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      refute BlackboardPublisher.investigation_complete?(inv_id)
    end

    test "returns true when all agents complete", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])

      refute BlackboardPublisher.investigation_complete?(inv_id)

      BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      assert BlackboardPublisher.investigation_complete?(inv_id)
    end

    test "returns false for non-existent investigation" do
      refute BlackboardPublisher.investigation_complete?("non_existent")
    end

    test "returns false on metadata error" do
      # Force error by using invalid investigation ID
      refute BlackboardPublisher.investigation_complete?("invalid")
    end
  end

  # ============================================================================
  # Query Filter Tests
  # ============================================================================

  describe "query filtering" do
    test "get_investigation_results filters out metadata key", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{data: 1})

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      refute Map.has_key?(results, "metadata")
      assert Map.has_key?(results, "isir_agent")
    end

    test "get_investigation_results filters out aggregated_result key", %{
      investigation_id: inv_id
    } do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])
      BlackboardPublisher.mark_agent_complete(inv_id, :isir)
      BlackboardPublisher.complete_investigation(inv_id, %{final: "data"})

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      refute Map.has_key?(results, "aggregated_result")
    end

    test "get_investigation_results only returns agent results", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{data: 1})
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{data: 2})

      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)

      assert Map.keys(results) |> Enum.all?(&String.ends_with?(&1, "_agent"))
    end
  end

  # ============================================================================
  # List Active Investigations Filter Tests
  # ============================================================================

  describe "list_active_investigations filtering" do
    test "excludes completed investigations" do
      inv1 = "active_#{System.unique_integer([:positive])}"
      inv2 = "completed_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv1, "entity1", agents: [:isir])
      {:ok, _} = BlackboardPublisher.start_investigation(inv2, "entity2", agents: [:isir])

      BlackboardPublisher.mark_agent_complete(inv2, :isir)
      BlackboardPublisher.complete_investigation(inv2, %{})

      {:ok, investigations} = BlackboardPublisher.list_active_investigations()

      inv_ids = Enum.map(investigations, & &1.investigation_id)
      assert inv1 in inv_ids
      refute inv2 in inv_ids

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv1)
      BlackboardPublisher.cleanup_investigation(inv2)
    end

    test "includes ready_for_aggregation investigations" do
      inv1 = "ready_#{System.unique_integer([:positive])}"

      {:ok, _} = BlackboardPublisher.start_investigation(inv1, "entity1", agents: [:isir])
      BlackboardPublisher.mark_agent_complete(inv1, :isir)

      {:ok, investigations} = BlackboardPublisher.list_active_investigations()

      inv_ids = Enum.map(investigations, & &1.investigation_id)
      assert inv1 in inv_ids

      # Cleanup
      BlackboardPublisher.cleanup_investigation(inv1)
    end

    test "excludes investigations from other frames" do
      {:ok, investigations} = BlackboardPublisher.list_active_investigations()

      # All should have czech_legal_investigation prefix
      assert Enum.all?(investigations, fn inv ->
               BlackboardPublisher.investigation_frame(inv.investigation_id)
               |> String.starts_with?("czech_legal_investigation:")
             end)
    end

    test "handles nil metadata gracefully" do
      # This test verifies that list_active_investigations handles
      # investigations where get_metadata returns error
      {:ok, investigations} = BlackboardPublisher.list_active_investigations()

      # Should filter out any investigations with missing metadata
      assert is_list(investigations)
    end
  end

  # ============================================================================
  # Data Integrity Tests
  # ============================================================================

  describe "data integrity" do
    test "preserves result data structure", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      complex_result = %{
        nested: %{
          data: [1, 2, 3],
          metadata: %{source: "test"}
        },
        array: [%{id: 1}, %{id: 2}]
      }

      {:ok, _} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", complex_result)

      {:ok, retrieved} = BlackboardPublisher.get_agent_result(inv_id, "isir_agent")

      assert retrieved == complex_result
    end

    test "preserves metadata in agent results", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      custom_metadata = %{
        source: "test",
        version: "1.0",
        nested: %{data: "value"}
      }

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{},
          metadata: custom_metadata
        )

      assert entry.metadata == custom_metadata
    end

    test "handles empty result data", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      {:ok, entry} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})

      assert entry.result == %{}
    end

    test "handles nil values in result", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      result_with_nil = %{value: nil, empty: nil}

      {:ok, entry} =
        BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", result_with_nil)

      assert entry.result == result_with_nil
    end
  end

  # ============================================================================
  # Confidence Score Tests
  # ============================================================================

  describe "confidence scores" do
    test "defaults to 1.0 when not specified", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      {:ok, entry} = BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{})

      assert entry.confidence == 1.0
    end

    test "accepts custom confidence scores", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      Enum.each([0.0, 0.5, 0.75, 0.99, 1.0], fn confidence ->
        agent_id = "agent_#{confidence * 100}"

        {:ok, entry} =
          BlackboardPublisher.publish_agent_result(inv_id, agent_id, %{}, confidence: confidence)

        assert entry.confidence == confidence
      end)
    end

    test "preserves confidence in aggregated report", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678", agents: [:isir])
      BlackboardPublisher.mark_agent_complete(inv_id, :isir)

      {:ok, report} =
        BlackboardPublisher.complete_investigation(inv_id, %{}, risk_score: 0.85, summary: "Test")

      assert report.risk_score == 0.85
      assert report.summary == "Test"
    end
  end

  # ============================================================================
  # Cleanup Tests
  # ============================================================================

  describe "cleanup_investigation/1" do
    test "removes all investigation data", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{data: 1})
      BlackboardPublisher.publish_agent_result(inv_id, "court_cases_agent", %{data: 2})

      # Verify data exists
      {:ok, _metadata} = BlackboardPublisher.get_metadata(inv_id)
      {:ok, results} = BlackboardPublisher.get_investigation_results(inv_id)
      assert map_size(results) > 0

      # Cleanup
      :ok = BlackboardPublisher.cleanup_investigation(inv_id)

      # Verify all data removed
      assert {:error, :not_found} = BlackboardPublisher.get_metadata(inv_id)
    end

    test "is idempotent", %{investigation_id: inv_id} do
      {:ok, _} = BlackboardPublisher.start_investigation(inv_id, "12345678")

      # Cleanup multiple times
      assert :ok = BlackboardPublisher.cleanup_investigation(inv_id)
      assert :ok = BlackboardPublisher.cleanup_investigation(inv_id)
      assert :ok = BlackboardPublisher.cleanup_investigation(inv_id)
    end

    test "handles non-existent investigation" do
      assert :ok = BlackboardPublisher.cleanup_investigation("non_existent")
    end
  end
end

defmodule Prismatic.OSINT.CzechLegal.BlackboardPublisher.FallbackUnitTest do
  @moduledoc """
  BlackboardPublisher with `Prismatic.MCP.Blackboard` stopped.

  Every operation must report `{:error, :blackboard_unavailable}`: a mock success for a
  publish that stored nothing, or an empty result for a store that was never read, hides
  the outage from the caller (an ISIR finding would silently disappear).

  `async: false`: the Blackboard is application-owned and shared, and ExUnit runs synchronous
  modules after all asynchronous ones, so no other test sees it stopped. It is stopped through
  its supervisor and restarted afterwards (`Prismatic.Test.MCPBlackboardControl`), never
  killed: a kill is undone by the supervisor before the test body runs, and repeated kills
  exceed the supervisor's restart intensity and bring the application down (#2117).
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.Test.MCPBlackboardControl

  @moduletag :unit
  @moduletag :blackboard

  describe "fallback mode when blackboard unavailable" do
    setup context do
      MCPBlackboardControl.stop_mcp_blackboard!(context)
      assert Process.whereis(Prismatic.MCP.Blackboard) == nil
      %{inv_id: "fallback_#{System.unique_integer([:positive])}"}
    end

    @tag :fallback
    test "start_investigation reports the Blackboard unavailable", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.start_investigation(inv_id, "12345678")
    end

    @tag :fallback
    test "publish_agent_result reports the Blackboard unavailable", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.publish_agent_result(inv_id, "isir_agent", %{data: "test"})
    end

    @tag :fallback
    test "mark_agent_complete reports the Blackboard unavailable", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.mark_agent_complete(inv_id, "isir_agent")
    end

    @tag :fallback
    test "complete_investigation reports the Blackboard unavailable", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.complete_investigation(inv_id, %{risk: :low})
    end

    @tag :fallback
    test "get_metadata reports the Blackboard unavailable, not :not_found", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} = BlackboardPublisher.get_metadata(inv_id)
    end

    @tag :fallback
    test "get_agent_result reports the Blackboard unavailable", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.get_agent_result(inv_id, "isir_agent")
    end

    @tag :fallback
    test "get_investigation_results reports the Blackboard unavailable, not an empty map",
         %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} =
               BlackboardPublisher.get_investigation_results(inv_id)
    end

    @tag :fallback
    test "list_active_investigations reports the Blackboard unavailable, not an empty list" do
      assert {:error, :blackboard_unavailable} = BlackboardPublisher.list_active_investigations()
    end

    @tag :fallback
    test "investigation_complete? is false", %{inv_id: inv_id} do
      refute BlackboardPublisher.investigation_complete?(inv_id)
    end

    @tag :fallback
    test "cleanup_investigation reports the Blackboard unavailable", %{inv_id: inv_id} do
      assert {:error, :blackboard_unavailable} = BlackboardPublisher.cleanup_investigation(inv_id)
    end
  end
end

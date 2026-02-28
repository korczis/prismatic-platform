defmodule PrismaticWeb.Contexts.AgentExecutionHistoryTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.AgentExecutionHistory

  @investigation_id "test-inv-#{:erlang.unique_integer([:positive])}"

  setup do
    # Clear any previous test data
    AgentExecutionHistory.clear(@investigation_id)
    :ok
  end

  defp make_execution_result(overrides \\ %{}) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    Map.merge(
      %{
        execution_id: "exec_#{:erlang.unique_integer([:positive])}",
        agent_id: "test-agent-001",
        agent_category: :financial,
        investigation_id: @investigation_id,
        status: :completed,
        started_at: DateTime.add(now, -5, :second),
        completed_at: now,
        duration_ms: 5000,
        findings: [],
        findings_count: 3,
        error: nil,
        metadata: %{target_name: "Test Corp"}
      },
      overrides
    )
  end

  describe "record/2 and list/2" do
    test "records and retrieves execution results" do
      result = make_execution_result()
      :ok = AgentExecutionHistory.record(@investigation_id, result)

      {:ok, history} = AgentExecutionHistory.list(@investigation_id)
      assert length(history) == 1
      assert hd(history).execution_id == result.execution_id
      assert hd(history).agent_id == "test-agent-001"
    end

    test "records multiple executions" do
      r1 = make_execution_result(%{agent_id: "agent-a"})
      r2 = make_execution_result(%{agent_id: "agent-b"})
      r3 = make_execution_result(%{agent_id: "agent-c"})

      :ok = AgentExecutionHistory.record(@investigation_id, r1)
      :ok = AgentExecutionHistory.record(@investigation_id, r2)
      :ok = AgentExecutionHistory.record(@investigation_id, r3)

      {:ok, history} = AgentExecutionHistory.list(@investigation_id)
      assert length(history) == 3
    end

    test "returns empty list for unknown investigation" do
      {:ok, history} = AgentExecutionHistory.list("nonexistent-inv-id")
      assert history == []
    end

    test "adds recorded_at timestamp to entries" do
      result = make_execution_result()
      :ok = AgentExecutionHistory.record(@investigation_id, result)

      {:ok, [entry]} = AgentExecutionHistory.list(@investigation_id)
      assert %DateTime{} = entry.recorded_at
    end
  end

  describe "list/2 filtering" do
    setup do
      r1 =
        make_execution_result(%{agent_id: "fin-001", agent_category: :financial, status: :completed, findings_count: 5})

      r2 =
        make_execution_result(%{agent_id: "osint-001", agent_category: :osint, status: :completed, findings_count: 3})

      r3 =
        make_execution_result(%{
          agent_id: "fin-002",
          agent_category: :financial,
          status: :failed,
          findings_count: 0,
          error: "timeout"
        })

      :ok = AgentExecutionHistory.record(@investigation_id, r1)
      :ok = AgentExecutionHistory.record(@investigation_id, r2)
      :ok = AgentExecutionHistory.record(@investigation_id, r3)

      %{r1: r1, r2: r2, r3: r3}
    end

    test "filters by status" do
      {:ok, completed} = AgentExecutionHistory.list(@investigation_id, status: :completed)
      assert length(completed) == 2

      {:ok, failed} = AgentExecutionHistory.list(@investigation_id, status: :failed)
      assert length(failed) == 1
      assert hd(failed).status == :failed
    end

    test "filters by agent_id" do
      {:ok, results} = AgentExecutionHistory.list(@investigation_id, agent_id: "fin-001")
      assert length(results) == 1
      assert hd(results).agent_id == "fin-001"
    end

    test "filters by category" do
      {:ok, financial} = AgentExecutionHistory.list(@investigation_id, category: :financial)
      assert length(financial) == 2

      {:ok, osint} = AgentExecutionHistory.list(@investigation_id, category: :osint)
      assert length(osint) == 1
    end

    test "combines multiple filters" do
      {:ok, results} = AgentExecutionHistory.list(@investigation_id, status: :completed, category: :financial)
      assert length(results) == 1
      assert hd(results).agent_id == "fin-001"
    end

    test "respects limit option" do
      {:ok, results} = AgentExecutionHistory.list(@investigation_id, limit: 2)
      assert length(results) == 2
    end
  end

  describe "get/2" do
    test "retrieves a specific execution result" do
      result = make_execution_result()
      :ok = AgentExecutionHistory.record(@investigation_id, result)

      {:ok, entry} = AgentExecutionHistory.get(@investigation_id, result.execution_id)
      assert entry.execution_id == result.execution_id
      assert entry.agent_id == result.agent_id
    end

    test "returns error for non-existent execution" do
      assert {:error, :not_found} = AgentExecutionHistory.get(@investigation_id, "nonexistent")
    end
  end

  describe "stats/1" do
    test "returns aggregate statistics" do
      r1 = make_execution_result(%{status: :completed, findings_count: 5, duration_ms: 3000})
      r2 = make_execution_result(%{agent_id: "agent-b", status: :completed, findings_count: 3, duration_ms: 5000})

      r3 =
        make_execution_result(%{
          agent_id: "agent-c",
          agent_category: :osint,
          status: :failed,
          findings_count: 0,
          duration_ms: 1000,
          error: "err"
        })

      :ok = AgentExecutionHistory.record(@investigation_id, r1)
      :ok = AgentExecutionHistory.record(@investigation_id, r2)
      :ok = AgentExecutionHistory.record(@investigation_id, r3)

      {:ok, stats} = AgentExecutionHistory.stats(@investigation_id)

      assert stats.total_executions == 3
      assert stats.completed == 2
      assert stats.failed == 1
      assert stats.total_findings == 8
      assert stats.avg_duration_ms == 3000
      assert stats.agents_used == 3
      assert :financial in stats.categories_covered
      assert :osint in stats.categories_covered
    end

    test "returns zero stats for empty history" do
      {:ok, stats} = AgentExecutionHistory.stats("empty-inv")

      assert stats.total_executions == 0
      assert stats.completed == 0
      assert stats.failed == 0
      assert stats.total_findings == 0
      assert stats.avg_duration_ms == 0
    end
  end

  describe "clear/1" do
    test "removes all entries for an investigation" do
      r1 = make_execution_result()
      r2 = make_execution_result(%{agent_id: "agent-b"})

      :ok = AgentExecutionHistory.record(@investigation_id, r1)
      :ok = AgentExecutionHistory.record(@investigation_id, r2)

      {:ok, before_clear} = AgentExecutionHistory.list(@investigation_id)
      assert length(before_clear) == 2

      AgentExecutionHistory.clear(@investigation_id)

      {:ok, after_clear} = AgentExecutionHistory.list(@investigation_id)
      assert after_clear == []
    end

    test "does not affect other investigations" do
      other_inv = "other-inv-#{:erlang.unique_integer([:positive])}"

      :ok = AgentExecutionHistory.record(@investigation_id, make_execution_result())
      :ok = AgentExecutionHistory.record(other_inv, make_execution_result(%{agent_id: "other"}))

      AgentExecutionHistory.clear(@investigation_id)

      {:ok, cleared} = AgentExecutionHistory.list(@investigation_id)
      {:ok, untouched} = AgentExecutionHistory.list(other_inv)

      assert cleared == []
      assert length(untouched) == 1

      # Cleanup
      AgentExecutionHistory.clear(other_inv)
    end
  end

  describe "sorting" do
    test "sorts by findings_count" do
      r1 = make_execution_result(%{findings_count: 1})
      r2 = make_execution_result(%{agent_id: "b", findings_count: 10})
      r3 = make_execution_result(%{agent_id: "c", findings_count: 5})

      :ok = AgentExecutionHistory.record(@investigation_id, r1)
      :ok = AgentExecutionHistory.record(@investigation_id, r2)
      :ok = AgentExecutionHistory.record(@investigation_id, r3)

      {:ok, desc} = AgentExecutionHistory.list(@investigation_id, sort: :findings_count, sort_dir: :desc)
      counts = Enum.map(desc, & &1.findings_count)
      assert counts == [10, 5, 1]

      {:ok, asc} = AgentExecutionHistory.list(@investigation_id, sort: :findings_count, sort_dir: :asc)
      counts_asc = Enum.map(asc, & &1.findings_count)
      assert counts_asc == [1, 5, 10]
    end

    test "sorts by duration_ms" do
      r1 = make_execution_result(%{duration_ms: 3000})
      r2 = make_execution_result(%{agent_id: "b", duration_ms: 1000})
      r3 = make_execution_result(%{agent_id: "c", duration_ms: 8000})

      :ok = AgentExecutionHistory.record(@investigation_id, r1)
      :ok = AgentExecutionHistory.record(@investigation_id, r2)
      :ok = AgentExecutionHistory.record(@investigation_id, r3)

      {:ok, desc} = AgentExecutionHistory.list(@investigation_id, sort: :duration_ms, sort_dir: :desc)
      durations = Enum.map(desc, & &1.duration_ms)
      assert durations == [8000, 3000, 1000]
    end
  end
end

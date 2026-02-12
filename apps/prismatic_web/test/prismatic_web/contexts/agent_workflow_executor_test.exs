defmodule PrismaticWeb.Contexts.AgentWorkflowExecutorTest do
  use ExUnit.Case, async: false

  alias PrismaticWeb.Contexts.AgentWorkflowExecutor
  alias PrismaticWeb.Contexts.AgentExecutionHistory

  @investigation_id "test-wf-inv-#{:erlang.unique_integer([:positive])}"

  setup do
    AgentExecutionHistory.clear(@investigation_id)
    :ok
  end

  # ============================================================================
  # compute_execution_plan/1
  # ============================================================================

  describe "compute_execution_plan/1" do
    test "builds correct waves for comprehensive_dd workflow" do
      workflow = %{
        agent_sequence: [
          "osint-engines-specialist",
          "business-financial-intelligence-commander",
          "risk-intelligence-commander",
          "ma-risk-assessor",
          "unified-orchestrator"
        ],
        parallel_groups: [
          ["osint-engines-specialist", "business-financial-intelligence-commander"],
          ["risk-intelligence-commander", "ma-risk-assessor"]
        ]
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)

      assert [
               {:parallel, ["osint-engines-specialist", "business-financial-intelligence-commander"]},
               {:parallel, ["risk-intelligence-commander", "ma-risk-assessor"]},
               {:sequential, ["unified-orchestrator"]}
             ] = plan
    end

    test "builds correct waves for financial_focus workflow (no parallel groups)" do
      workflow = %{
        agent_sequence: [
          "business-financial-intelligence-commander",
          "ma-financial-analyst",
          "supplier-risk-specialist"
        ],
        parallel_groups: []
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)

      assert [
               {:sequential,
                [
                  "business-financial-intelligence-commander",
                  "ma-financial-analyst",
                  "supplier-risk-specialist"
                ]}
             ] = plan
    end

    test "builds correct waves for risk_assessment workflow" do
      workflow = %{
        agent_sequence: [
          "risk-intelligence-commander",
          "ma-risk-assessor",
          "geopolitical-risk-analyst",
          "supplier-risk-specialist"
        ],
        parallel_groups: [
          ["ma-risk-assessor", "geopolitical-risk-analyst", "supplier-risk-specialist"]
        ]
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)

      assert [
               {:sequential, ["risk-intelligence-commander"]},
               {:parallel, ["ma-risk-assessor", "geopolitical-risk-analyst", "supplier-risk-specialist"]}
             ] = plan
    end

    test "builds correct waves for osint_investigation workflow" do
      workflow = %{
        agent_sequence: [
          "osint-engines-specialist",
          "osint-intelligence-operative",
          "email-intelligence-specialist",
          "social-media-network-analyst",
          "osint-digital-profile-specialist"
        ],
        parallel_groups: [
          ["email-intelligence-specialist", "social-media-network-analyst", "osint-digital-profile-specialist"]
        ]
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)

      # Consecutive sequential agents are grouped into a single sequential wave
      assert [
               {:sequential, ["osint-engines-specialist", "osint-intelligence-operative"]},
               {:parallel,
                [
                  "email-intelligence-specialist",
                  "social-media-network-analyst",
                  "osint-digital-profile-specialist"
                ]}
             ] = plan
    end

    test "handles empty parallel_groups by making everything sequential" do
      workflow = %{
        agent_sequence: ["a", "b", "c"],
        parallel_groups: []
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)
      assert [{:sequential, ["a", "b", "c"]}] = plan
    end

    test "handles single agent workflow" do
      workflow = %{
        agent_sequence: ["single-agent"],
        parallel_groups: []
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)
      assert [{:sequential, ["single-agent"]}] = plan
    end

    test "handles all agents in one parallel group" do
      workflow = %{
        agent_sequence: ["a", "b", "c"],
        parallel_groups: [["a", "b", "c"]]
      }

      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)
      assert [{:parallel, ["a", "b", "c"]}] = plan
    end

    test "handles workflow without parallel_groups key" do
      workflow = %{agent_sequence: ["a", "b"]}
      plan = AgentWorkflowExecutor.compute_execution_plan(workflow)
      assert [{:sequential, ["a", "b"]}] = plan
    end
  end

  # ============================================================================
  # execute_workflow/3
  # ============================================================================

  describe "execute_workflow/3" do
    test "returns {:ok, exec_id} for valid inputs" do
      case_data = %{
        investigation_type: "due_diligence",
        subject_type: :organization,
        subject: "Test Corp s.r.o.",
        keywords: ["test"],
        findings: [],
        priority: :normal
      }

      assert {:ok, exec_id} =
               AgentWorkflowExecutor.execute_workflow(@investigation_id, "comprehensive_dd", case_data)

      assert String.starts_with?(exec_id, "wf_exec_")
    end

    test "returns error for invalid workflow_id" do
      case_data = %{subject: "Test Corp", subject_type: :organization}

      assert {:error, msg} =
               AgentWorkflowExecutor.execute_workflow(@investigation_id, "nonexistent_workflow", case_data)

      assert msg =~ "not found"
    end

    test "returns error for empty investigation_id" do
      case_data = %{subject: "Test Corp", subject_type: :organization}

      assert {:error, "Missing investigation ID"} =
               AgentWorkflowExecutor.execute_workflow("", "comprehensive_dd", case_data)
    end

    test "returns error for nil investigation_id" do
      case_data = %{subject: "Test Corp", subject_type: :organization}

      assert {:error, "Missing investigation ID"} =
               AgentWorkflowExecutor.execute_workflow(nil, "comprehensive_dd", case_data)
    end

    test "returns error for empty workflow_id" do
      case_data = %{subject: "Test Corp", subject_type: :organization}

      assert {:error, "Missing workflow ID"} =
               AgentWorkflowExecutor.execute_workflow(@investigation_id, "", case_data)
    end
  end

  # ============================================================================
  # get_workflow_status/1
  # ============================================================================

  describe "get_workflow_status/1" do
    test "returns current state after execution" do
      case_data = %{
        investigation_type: "due_diligence",
        subject_type: :organization,
        subject: "Test Corp",
        keywords: [],
        findings: [],
        priority: :normal
      }

      {:ok, exec_id} =
        AgentWorkflowExecutor.execute_workflow(@investigation_id, "financial_focus", case_data)

      assert {:ok, status} = AgentWorkflowExecutor.get_workflow_status(exec_id)
      assert status.execution_id == exec_id
      assert status.workflow_id == "financial_focus"
      assert status.investigation_id == @investigation_id
      assert status.status == :running
      assert status.total_agents > 0
      assert is_map(status.agent_statuses)
      assert is_list(status.execution_plan)
    end

    test "returns {:error, :not_found} for unknown execution_id" do
      assert {:error, :not_found} = AgentWorkflowExecutor.get_workflow_status("nonexistent")
    end
  end

  # ============================================================================
  # cancel_workflow/1
  # ============================================================================

  describe "cancel_workflow/1" do
    test "sets status to cancelled" do
      case_data = %{
        investigation_type: "due_diligence",
        subject_type: :organization,
        subject: "Test Corp",
        keywords: [],
        findings: [],
        priority: :normal
      }

      {:ok, exec_id} =
        AgentWorkflowExecutor.execute_workflow(@investigation_id, "comprehensive_dd", case_data)

      assert :ok = AgentWorkflowExecutor.cancel_workflow(exec_id)

      # Give a moment for the cancellation to propagate
      Process.sleep(50)

      {:ok, status} = AgentWorkflowExecutor.get_workflow_status(exec_id)
      assert status.status == :cancelled
      assert status.completed_at != nil
      assert status.duration_ms != nil
    end

    test "returns {:error, :not_found} for unknown execution_id" do
      assert {:error, :not_found} = AgentWorkflowExecutor.cancel_workflow("nonexistent")
    end
  end

  # ============================================================================
  # PubSub Broadcasting
  # ============================================================================

  describe "PubSub broadcasts" do
    test "broadcasts workflow_started event" do
      topic = "investigation:#{@investigation_id}:workflows"
      Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

      case_data = %{
        investigation_type: "due_diligence",
        subject_type: :organization,
        subject: "Test Corp",
        keywords: [],
        findings: [],
        priority: :normal
      }

      {:ok, exec_id} =
        AgentWorkflowExecutor.execute_workflow(@investigation_id, "financial_focus", case_data)

      assert_receive {:workflow_started, "financial_focus", ^exec_id, meta}, 2_000
      assert meta.total_agents > 0
      assert is_list(meta.execution_plan)

      Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
    end
  end

  # ============================================================================
  # Execution Plan Wave Computation (Pure Function Tests)
  # ============================================================================

  describe "compute_waves/2" do
    test "sequential then parallel" do
      sequence = ["a", "b", "c", "d"]
      parallel_groups = [["c", "d"]]

      waves = AgentWorkflowExecutor.compute_waves(sequence, parallel_groups)

      assert [
               {:sequential, ["a", "b"]},
               {:parallel, ["c", "d"]}
             ] = waves
    end

    test "parallel then sequential" do
      sequence = ["a", "b", "c", "d"]
      parallel_groups = [["a", "b"]]

      waves = AgentWorkflowExecutor.compute_waves(sequence, parallel_groups)

      assert [
               {:parallel, ["a", "b"]},
               {:sequential, ["c", "d"]}
             ] = waves
    end

    test "interleaved parallel and sequential" do
      sequence = ["a", "b", "c", "d", "e"]
      parallel_groups = [["a", "b"], ["d", "e"]]

      waves = AgentWorkflowExecutor.compute_waves(sequence, parallel_groups)

      assert [
               {:parallel, ["a", "b"]},
               {:sequential, ["c"]},
               {:parallel, ["d", "e"]}
             ] = waves
    end

    test "empty sequence returns empty plan" do
      assert [] = AgentWorkflowExecutor.compute_waves([], [])
    end

    test "empty parallel_groups makes everything sequential" do
      assert [{:sequential, ["x", "y", "z"]}] =
               AgentWorkflowExecutor.compute_waves(["x", "y", "z"], [])
    end
  end

  # ============================================================================
  # Integration with AgentExecutionHistory
  # ============================================================================

  describe "workflow history integration" do
    test "record_workflow/2 stores and list_workflows/2 retrieves" do
      workflow_result = %{
        execution_id: "wf_exec_test_123",
        workflow_id: "comprehensive_dd",
        workflow_name: "Comprehensive Due Diligence",
        investigation_id: @investigation_id,
        status: :completed,
        started_at: DateTime.utc_now() |> DateTime.add(-60, :second) |> DateTime.truncate(:second),
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        duration_ms: 60_000,
        total_agents: 5,
        completed_agents: 5,
        failed_agents: 0,
        agent_statuses: %{},
        findings_count: 15,
        error: nil,
        execution_plan: []
      }

      :ok = AgentExecutionHistory.record_workflow(@investigation_id, workflow_result)

      # Give ETS time to persist
      Process.sleep(50)

      {:ok, workflows} = AgentExecutionHistory.list_workflows(@investigation_id)
      assert length(workflows) == 1
      assert hd(workflows).execution_id == "wf_exec_test_123"
      assert hd(workflows).entry_type == :workflow
      assert hd(workflows).status == :completed
      assert hd(workflows).findings_count == 15
    end

    test "list_workflows/2 filters by status" do
      completed = %{
        execution_id: "wf_exec_c1",
        status: :completed,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        findings_count: 10
      }

      failed = %{
        execution_id: "wf_exec_f1",
        status: :failed,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        findings_count: 0
      }

      :ok = AgentExecutionHistory.record_workflow(@investigation_id, completed)
      :ok = AgentExecutionHistory.record_workflow(@investigation_id, failed)

      Process.sleep(50)

      {:ok, all} = AgentExecutionHistory.list_workflows(@investigation_id)
      assert length(all) == 2

      {:ok, completed_only} = AgentExecutionHistory.list_workflows(@investigation_id, status: :completed)
      assert length(completed_only) == 1
      assert hd(completed_only).status == :completed

      {:ok, failed_only} = AgentExecutionHistory.list_workflows(@investigation_id, status: :failed)
      assert length(failed_only) == 1
      assert hd(failed_only).status == :failed
    end

    test "list_workflows/2 returns empty for investigation with no workflows" do
      {:ok, workflows} = AgentExecutionHistory.list_workflows("no-workflows-inv")
      assert workflows == []
    end
  end
end

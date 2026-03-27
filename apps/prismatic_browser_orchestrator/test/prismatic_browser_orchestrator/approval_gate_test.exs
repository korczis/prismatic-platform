defmodule PrismaticBrowserOrchestrator.ApprovalGateTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowserOrchestrator.ApprovalGate
  alias PrismaticBrowserOrchestrator.Types.PolicyDecision
  alias PrismaticBrowser.Types.Action

  setup do
    case GenServer.whereis(ApprovalGate) do
      nil -> {:ok, _} = ApprovalGate.start_link([])
      _pid -> :ok
    end

    :ok
  end

  test "request_approval creates pending request" do
    {:ok, action} = Action.new(%{type: :click, reason: "submit form"})
    decision = PolicyDecision.new(action, :require_approval, "sensitive action")

    assert {:ok, approval_id} = ApprovalGate.request_approval("task_1", action, decision)
    assert approval_id =~ ~r/^apr_/

    pending = ApprovalGate.list_pending()
    assert length(pending) >= 1
    assert Enum.any?(pending, &(&1.id == approval_id))
  end

  test "approve resolves pending request" do
    {:ok, action} = Action.new(%{type: :click, reason: "test"})
    decision = PolicyDecision.new(action, :require_approval, "test")
    {:ok, approval_id} = ApprovalGate.request_approval("task_2", action, decision)

    assert :ok = ApprovalGate.approve(approval_id, "operator@test.com")
  end

  test "deny resolves pending request" do
    {:ok, action} = Action.new(%{type: :click, reason: "test"})
    decision = PolicyDecision.new(action, :require_approval, "test")
    {:ok, approval_id} = ApprovalGate.request_approval("task_3", action, decision)

    assert :ok = ApprovalGate.deny(approval_id, "admin@test.com", "too risky")
  end

  test "approve unknown ID returns error" do
    assert {:error, :not_found} = ApprovalGate.approve("apr_nonexistent", "operator")
  end

  test "await returns approved after approval" do
    {:ok, action} = Action.new(%{type: :click, reason: "test"})
    decision = PolicyDecision.new(action, :require_approval, "test")
    {:ok, approval_id} = ApprovalGate.request_approval("task_4", action, decision)

    # Approve in a separate process
    spawn(fn ->
      Process.sleep(50)
      ApprovalGate.approve(approval_id, "operator")
    end)

    assert {:ok, :approved} = ApprovalGate.await(approval_id, 5_000)
  end

  test "await returns denied after denial" do
    {:ok, action} = Action.new(%{type: :click, reason: "test"})
    decision = PolicyDecision.new(action, :require_approval, "test")
    {:ok, approval_id} = ApprovalGate.request_approval("task_5", action, decision)

    spawn(fn ->
      Process.sleep(50)
      ApprovalGate.deny(approval_id, "admin", "rejected")
    end)

    assert {:ok, :denied, "rejected"} = ApprovalGate.await(approval_id, 5_000)
  end
end

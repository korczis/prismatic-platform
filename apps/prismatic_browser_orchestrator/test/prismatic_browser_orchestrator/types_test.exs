defmodule PrismaticBrowserOrchestrator.TypesTest do
  use ExUnit.Case, async: true

  alias PrismaticBrowserOrchestrator.Types.{ApprovalRequest, PolicyDecision, TaskState}
  alias PrismaticBrowser.Types.Action

  describe "TaskState.new/1" do
    test "creates valid task state" do
      assert {:ok, state} =
               TaskState.new(goal: "extract data", start_url: "https://example.com")

      assert state.goal == "extract data"
      assert state.start_url == "https://example.com"
      assert state.status == :initializing
      assert state.step_index == 0
      assert state.steps == []
      assert "example.com" in state.allowed_domains
      assert state.id =~ ~r/^bt_/
    end

    test "rejects missing goal" do
      assert {:error, "task requires a non-empty :goal"} =
               TaskState.new(start_url: "https://example.com")
    end

    test "rejects missing start_url" do
      assert {:error, "task requires a non-empty :start_url"} =
               TaskState.new(goal: "test")
    end

    test "allows custom allowed_domains" do
      assert {:ok, state} =
               TaskState.new(
                 goal: "test",
                 start_url: "https://example.com",
                 allowed_domains: ["example.com", "api.example.com"]
               )

      assert state.allowed_domains == ["example.com", "api.example.com"]
    end
  end

  describe "TaskState state transitions" do
    setup do
      {:ok, state} = TaskState.new(goal: "test", start_url: "https://example.com")
      {:ok, action} = Action.new(%{type: :click, reason: "test click"})
      step = PrismaticBrowser.Types.Step.new(0, action)
      {:ok, state: state, step: step}
    end

    test "add_step increments step_index", %{state: state, step: step} do
      state = TaskState.add_step(state, step)
      assert state.step_index == 1
      assert length(state.steps) == 1
    end

    test "add_error appends error", %{state: state} do
      state = TaskState.add_error(state, "something failed")
      assert ["something failed"] = state.errors
    end

    test "complete sets final status", %{state: state} do
      state = TaskState.complete(state, :completed)
      assert state.status == :completed
      assert state.completed_at != nil
    end

    test "timed_out? detects expired tasks" do
      {:ok, state} =
        TaskState.new(goal: "test", start_url: "https://example.com", timeout_ms: 0)

      # Force started_at to be in the past
      state = %{state | started_at: DateTime.add(DateTime.utc_now(), -1, :second)}
      assert TaskState.timed_out?(state)
    end

    test "max_steps_reached? detects step limit" do
      {:ok, state} =
        TaskState.new(goal: "test", start_url: "https://example.com", max_steps: 2)

      state = %{state | step_index: 2}
      assert TaskState.max_steps_reached?(state)
    end

    test "add_artifact appends artifact ref" do
      {:ok, state} = TaskState.new(goal: "test", start_url: "https://example.com")
      state = TaskState.add_artifact(state, "/path/to/screenshot.png")
      assert ["/path/to/screenshot.png"] = state.artifact_refs

      state = TaskState.add_artifact(state, "/path/to/data.json")
      assert length(state.artifact_refs) == 2
    end

    test "update_snapshot updates URL, title, and snapshot" do
      {:ok, state} = TaskState.new(goal: "test", start_url: "https://example.com")
      {:ok, snapshot} = PrismaticBrowser.Types.Snapshot.new(%{url: "https://new.com", title: "New Page"})

      state = TaskState.update_snapshot(state, snapshot)
      assert state.current_url == "https://new.com"
      assert state.current_title == "New Page"
      assert state.current_snapshot == snapshot
    end

    test "timed_out? returns false when not started" do
      {:ok, state} = TaskState.new(goal: "test", start_url: "https://example.com")
      state = %{state | started_at: nil}
      refute TaskState.timed_out?(state)
    end
  end

  describe "PolicyDecision" do
    test "creates decision with risk factors" do
      {:ok, action} = Action.new(%{type: :goto, reason: "navigate", value: "https://evil.com"})

      decision =
        PolicyDecision.new(action, :deny, "domain not allowed",
          risk_factors: [:cross_domain],
          risk_score: 0.7
        )

      assert decision.verdict == :deny
      assert decision.reason == "domain not allowed"
      assert :cross_domain in decision.risk_factors
      assert decision.risk_score == 0.7
    end
  end

  describe "ApprovalRequest" do
    test "creates and resolves approval request" do
      {:ok, action} = Action.new(%{type: :click, reason: "submit form"})
      decision = PolicyDecision.new(action, :require_approval, "sensitive action")

      request = ApprovalRequest.new("task_1", action, decision)
      assert request.status == :pending
      assert request.id =~ ~r/^apr_/

      approved = ApprovalRequest.approve(request, "operator@test.com")
      assert approved.status == :approved
      assert approved.resolved_by == "operator@test.com"

      denied = ApprovalRequest.deny(request, "admin@test.com", "too risky")
      assert denied.status == :denied
      assert denied.resolution_reason == "too risky"
    end
  end
end

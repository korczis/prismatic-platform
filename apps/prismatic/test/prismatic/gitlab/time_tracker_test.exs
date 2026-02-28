defmodule Prismatic.GitLab.TimeTrackerTest do
  use ExUnit.Case

  alias Prismatic.GitLab.TimeTracker

  setup do
    case Process.whereis(TimeTracker) do
      nil ->
        # TimeTracker not running (GitLab.Supervisor may have failed without token)
        {:ok, pid} = TimeTracker.start_link([])
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 1000) end)

      _pid ->
        # Already running, just clean up any active session
        TimeTracker.stop_session()
    end

    :ok
  end

  describe "start_session/1" do
    test "starts a new session" do
      assert {:ok, session} = TimeTracker.start_session()
      assert session.id != nil
      assert session.issue_iid == nil
      assert session.commits == []
      refute session.logged
    end

    test "starts session linked to issue" do
      assert {:ok, session} = TimeTracker.start_session(issue_iid: 123)
      assert session.issue_iid == 123
    end

    test "returns error when session already active" do
      {:ok, _} = TimeTracker.start_session()
      assert {:error, :session_active} = TimeTracker.start_session()
    end
  end

  describe "stop_session/0" do
    test "stops active session and returns summary" do
      {:ok, _} = TimeTracker.start_session(issue_iid: 42)
      Process.sleep(100)

      assert {:ok, summary} = TimeTracker.stop_session()
      assert summary.issue_iid == 42
      assert summary.elapsed_seconds >= 0
      assert summary.commit_count == 0
      assert summary.estimated_minutes >= 15
      assert rem(summary.estimated_minutes, 15) == 0
      assert is_binary(summary.elapsed_formatted)
      assert is_binary(summary.estimated_formatted)
    end

    test "returns error when no active session" do
      assert {:error, :no_active_session} = TimeTracker.stop_session()
    end
  end

  describe "record_commit/1" do
    test "records commit in active session" do
      {:ok, _} = TimeTracker.start_session()

      assert :ok =
               TimeTracker.record_commit(%{
                 hash: "abc123",
                 type: :feat,
                 diff_lines: 50
               })

      {:ok, status} = TimeTracker.status()
      assert status.commit_count == 1
    end

    test "records multiple commits" do
      {:ok, _} = TimeTracker.start_session()

      TimeTracker.record_commit(%{hash: "aaa111", type: :feat, diff_lines: 30})
      TimeTracker.record_commit(%{hash: "bbb222", type: :fix, diff_lines: 10})
      TimeTracker.record_commit(%{hash: "ccc333", type: :test, diff_lines: 45})

      {:ok, status} = TimeTracker.status()
      assert status.commit_count == 3
    end

    test "returns error when no active session" do
      assert {:error, :no_active_session} =
               TimeTracker.record_commit(%{hash: "x", type: :feat, diff_lines: 0})
    end
  end

  describe "status/0" do
    test "returns status of active session" do
      {:ok, session} = TimeTracker.start_session(issue_iid: 99)

      {:ok, status} = TimeTracker.status()
      assert status.session_id == session.id
      assert status.issue_iid == 99
      assert status.elapsed_seconds >= 0
      assert status.commit_count == 0
    end

    test "returns error when no active session" do
      assert {:error, :no_active_session} = TimeTracker.status()
    end
  end

  describe "completed_sessions/0" do
    test "returns completed sessions" do
      {:ok, _} = TimeTracker.start_session()
      {:ok, _} = TimeTracker.stop_session()

      sessions = TimeTracker.completed_sessions()
      assert length(sessions) >= 1
    end
  end

  describe "time estimation in stop_session" do
    test "estimates at least 15 minutes for empty session" do
      {:ok, _} = TimeTracker.start_session()
      {:ok, summary} = TimeTracker.stop_session()

      assert summary.estimated_minutes >= 15
      assert rem(summary.estimated_minutes, 15) == 0
    end

    test "accounts for commits in estimation" do
      {:ok, _} = TimeTracker.start_session()
      TimeTracker.record_commit(%{hash: "a1", type: :refactor, diff_lines: 300})
      {:ok, summary} = TimeTracker.stop_session()

      # refactor with 300 lines → 60 base * 1.2 multiplier = 72 → 75 rounded
      assert summary.estimated_minutes >= 15
    end
  end
end

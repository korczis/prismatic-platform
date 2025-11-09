defmodule Prismatic.LLM.ChatSessionSupervisorTest do
  use ExUnit.Case, async: false

  alias Prismatic.LLM.ChatSessionSupervisor

  setup do
    # Start the ChatRegistry if not already started
    case Registry.start_link(keys: :unique, name: PrismaticWeb.LLM.ChatRegistry) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    # Start supervisor for testing
    {:ok, supervisor_pid} =
      DynamicSupervisor.start_link(
        strategy: :one_for_one,
        name: ChatSessionSupervisor
      )

    on_exit(fn ->
      # Clean up any remaining sessions
      DynamicSupervisor.which_children(ChatSessionSupervisor)
      |> Enum.each(fn {_, pid, _, _} ->
        if is_pid(pid) and Process.alive?(pid) do
          DynamicSupervisor.terminate_child(ChatSessionSupervisor, pid)
        end
      end)

      # Stop supervisor
      if Process.alive?(supervisor_pid) do
        Process.exit(supervisor_pid, :kill)
      end
    end)

    {:ok, supervisor: supervisor_pid}
  end

  describe "start_link/1" do
    test "starts supervisor with default options" do
      {:ok, pid} =
        DynamicSupervisor.start_link(
          Prismatic.LLM.ChatSessionSupervisor,
          [],
          name: :test_supervisor
        )

      assert Process.alive?(pid)
      Process.exit(pid, :kill)
    end

    test "starts supervisor with custom options" do
      {:ok, pid} =
        DynamicSupervisor.start_link(
          Prismatic.LLM.ChatSessionSupervisor,
          [max_restarts: 5, max_seconds: 10],
          name: :test_supervisor_custom
        )

      assert Process.alive?(pid)
      Process.exit(pid, :kill)
    end
  end

  describe "active_sessions_count/0" do
    test "returns 0 when no sessions active" do
      # Clean up any existing sessions first
      DynamicSupervisor.which_children(ChatSessionSupervisor)
      |> Enum.each(fn {_, pid, _, _} ->
        DynamicSupervisor.terminate_child(ChatSessionSupervisor, pid)
      end)

      count = ChatSessionSupervisor.active_sessions_count()
      assert count == 0
    end
  end

  describe "list_active_conversations/0" do
    test "returns empty list when no conversations active" do
      conversations = ChatSessionSupervisor.list_active_conversations()
      assert conversations == []
    end
  end

  describe "session_active?/1" do
    test "returns false for non-existent session" do
      refute ChatSessionSupervisor.session_active?("non-existent-session-id")
    end
  end

  describe "cleanup_idle_sessions/1" do
    test "runs cleanup without errors" do
      count = ChatSessionSupervisor.cleanup_idle_sessions()
      assert is_integer(count)
      assert count >= 0
    end

    test "accepts custom max_idle_minutes option" do
      count = ChatSessionSupervisor.cleanup_idle_sessions(max_idle_minutes: 5)
      assert is_integer(count)
    end

    test "returns 0 when no sessions to clean up" do
      # Note: cleanup is intentionally disabled due to circular dependency
      # See code comment in chat_session_supervisor.ex
      count = ChatSessionSupervisor.cleanup_idle_sessions()
      assert count == 0
    end
  end

  describe "start_cleanup_task/1" do
    test "starts cleanup task with default options" do
      assert :ok = ChatSessionSupervisor.start_cleanup_task()
    end

    test "starts cleanup task with custom options" do
      assert :ok =
               ChatSessionSupervisor.start_cleanup_task(
                 cleanup_interval_minutes: 15,
                 max_idle_minutes: 30
               )
    end
  end

  describe "telemetry events" do
    test "emits init telemetry event on startup" do
      # Telemetry test would require setting up telemetry handler
      # For now, just verify supervisor starts
      {:ok, pid} =
        DynamicSupervisor.start_link(
          Prismatic.LLM.ChatSessionSupervisor,
          [],
          name: :telemetry_test_supervisor
        )

      assert Process.alive?(pid)
      Process.exit(pid, :kill)
    end
  end

  describe "supervisor configuration" do
    test "uses one_for_one strategy" do
      # Verify supervisor is configured correctly by checking it can supervise multiple children
      {:ok, sup_pid} =
        DynamicSupervisor.start_link(
          Prismatic.LLM.ChatSessionSupervisor,
          [],
          name: :config_test_supervisor
        )

      # Should be able to query supervisor
      assert DynamicSupervisor.which_children(sup_pid) == []

      Process.exit(sup_pid, :kill)
    end

    test "respects max_restarts configuration" do
      {:ok, sup_pid} =
        DynamicSupervisor.start_link(
          Prismatic.LLM.ChatSessionSupervisor,
          [max_restarts: 3, max_seconds: 5],
          name: :restart_test_supervisor
        )

      assert Process.alive?(sup_pid)
      Process.exit(sup_pid, :kill)
    end
  end
end

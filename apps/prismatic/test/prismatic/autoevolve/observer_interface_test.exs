defmodule Prismatic.Autoevolve.ObserverInterfaceTest do
  use ExUnit.Case, async: true

  alias Prismatic.Autoevolve.ObserverInterface

  describe "start_link/1" do
    test "starts observer interface successfully" do
      {:ok, pid} = ObserverInterface.start_link(name: :"observer_#{:erlang.unique_integer()}")

      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_dashboard_view/1" do
    setup do
      {:ok, pid} =
        ObserverInterface.start_link(name: :"observer_dash_#{:erlang.unique_integer()}")

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, pid: pid}
    end

    test "returns dashboard data structure", %{pid: pid} do
      dashboard = ObserverInterface.get_dashboard_view(pid)

      assert is_map(dashboard)
      assert Map.has_key?(dashboard, :status)
      assert Map.has_key?(dashboard, :current_cycle)
      assert Map.has_key?(dashboard, :statistics)
    end
  end

  describe "activate_kill_switch/2" do
    setup do
      {:ok, pid} =
        ObserverInterface.start_link(name: :"observer_kill_#{:erlang.unique_integer()}")

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, pid: pid}
    end

    test "activates kill switch with reason", %{pid: pid} do
      assert :ok = ObserverInterface.activate_kill_switch(pid, "Test emergency")

      dashboard = ObserverInterface.get_dashboard_view(pid)
      assert dashboard.kill_switch_active == true
    end

    test "uses default reason if not provided", %{pid: pid} do
      assert :ok = ObserverInterface.activate_kill_switch(pid)

      dashboard = ObserverInterface.get_dashboard_view(pid)
      assert dashboard.kill_switch_active == true
    end
  end

  describe "get_audit_log/1" do
    setup do
      {:ok, pid} =
        ObserverInterface.start_link(name: :"observer_audit_#{:erlang.unique_integer()}")

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, pid: pid}
    end

    test "returns audit log entries", %{pid: pid} do
      log = ObserverInterface.get_audit_log(pid)

      assert is_list(log)
    end

    test "includes kill switch activation in audit log", %{pid: pid} do
      ObserverInterface.activate_kill_switch(pid, "Audit test")

      log = ObserverInterface.get_audit_log(pid)

      assert length(log) > 0
    end
  end

  describe "get_current_issue/1" do
    setup do
      {:ok, pid} =
        ObserverInterface.start_link(name: :"observer_issue_#{:erlang.unique_integer()}")

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, pid: pid}
    end

    test "returns current issue being processed", %{pid: pid} do
      result = ObserverInterface.get_current_issue(pid)

      assert result == nil or is_map(result)
    end
  end

  describe "subscribe_to_events/1" do
    setup do
      {:ok, pid} = ObserverInterface.start_link(name: :"observer_sub_#{:erlang.unique_integer()}")

      on_exit(fn ->
        if Process.alive?(pid), do: GenServer.stop(pid)
      end)

      {:ok, pid: pid}
    end

    test "subscribes to observer events", %{pid: pid} do
      observer_pid = self()

      assert :ok = ObserverInterface.subscribe_to_events(pid, observer_pid)
    end
  end
end

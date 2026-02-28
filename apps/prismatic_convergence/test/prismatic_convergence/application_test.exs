defmodule PrismaticConvergence.ApplicationTest do
  use ExUnit.Case, async: true

  describe "supervision tree" do
    test "application is started" do
      assert {:ok, _pid} = Application.ensure_all_started(:prismatic_convergence)
    end

    test "supervisor is running" do
      pid = Process.whereis(PrismaticConvergence.Supervisor)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "pipeline supervisor is running" do
      pid = Process.whereis(PrismaticConvergence.PipelineSupervisor)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "telemetry handler is running" do
      pid = Process.whereis(PrismaticConvergence.Telemetry)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "pipeline supervisor has no children initially" do
      counts = DynamicSupervisor.count_children(PrismaticConvergence.PipelineSupervisor)
      assert counts.active == 0
      assert counts.workers == 0
    end
  end
end

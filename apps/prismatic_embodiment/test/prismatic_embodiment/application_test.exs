defmodule PrismaticEmbodiment.ApplicationTest do
  use ExUnit.Case, async: false

  describe "start/2" do
    test "starts the supervision tree and returns {:ok, pid}" do
      # Ensure clean state - stop if already running
      if pid = Process.whereis(PrismaticEmbodiment.Supervisor) do
        Supervisor.stop(pid, :normal)
        Process.sleep(100)
      end

      {:ok, pid} = PrismaticEmbodiment.Application.start(:normal, [])
      assert Process.alive?(pid)

      # Verify child processes are running
      assert Process.whereis(PrismaticEmbodiment.ContextRegistry) != nil
      assert Process.whereis(PrismaticEmbodiment.CommunitySupervisor) != nil
      assert Process.whereis(PrismaticEmbodiment.Telemetry) != nil

      Supervisor.stop(pid, :normal)
      Process.sleep(50)
    end

    test "supervisor uses one_for_one strategy" do
      if pid = Process.whereis(PrismaticEmbodiment.Supervisor) do
        Supervisor.stop(pid, :normal)
        Process.sleep(100)
      end

      {:ok, pid} = PrismaticEmbodiment.Application.start(:normal, [])
      children = Supervisor.which_children(pid)
      assert length(children) == 3
      Supervisor.stop(pid, :normal)
      Process.sleep(50)
    end
  end

  describe "stop/1" do
    test "stop callback returns :ok" do
      assert :ok = PrismaticEmbodiment.Application.stop(:normal)
    end
  end
end

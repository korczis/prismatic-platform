defmodule PrismaticLabs.ApplicationTest do
  use ExUnit.Case, async: false

  describe "child_spec/1" do
    test "returns valid child spec" do
      spec = PrismaticLabs.Application.child_spec([])

      assert spec.id == PrismaticLabs.Application
      assert spec.type == :supervisor
      assert spec.restart == :permanent
      assert spec.shutdown == :infinity
      assert {PrismaticLabs.Application, :start, [:normal, []]} = spec.start
    end
  end

  describe "application supervision tree" do
    test "application supervisor is running" do
      assert Process.whereis(PrismaticLabs.Supervisor) != nil
    end

    test "SandboxManager is running" do
      assert Process.whereis(PrismaticLabs.SandboxManager) != nil
    end

    test "ResourceMonitor is running" do
      assert Process.whereis(PrismaticLabs.ResourceMonitor) != nil
    end

    test "SessionManager is running" do
      assert Process.whereis(PrismaticLabs.SessionManager) != nil
    end

    test "Telemetry is running" do
      assert Process.whereis(PrismaticLabs.Telemetry) != nil
    end

    test "SandboxRegistry is running" do
      assert Process.whereis(PrismaticLabs.SandboxRegistry) != nil
    end

    test "ProcessPool DynamicSupervisor is running" do
      assert Process.whereis(PrismaticLabs.ProcessPool) != nil
    end
  end
end

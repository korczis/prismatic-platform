defmodule PrismaticPerimeterWeb.SupervisorTest do
  @moduledoc """
  Tests for the hierarchical supervision tree of Prismatic Perimeter.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.Supervisor, as: MainSupervisor
  alias PrismaticPerimeterWeb.Core
  alias PrismaticPerimeterWeb.Intelligence
  alias PrismaticPerimeterWeb.Risk
  alias PrismaticPerimeterWeb.Operations

  describe "PrismaticPerimeterWeb.Supervisor" do
    test "health/0 returns comprehensive health status" do
      {:ok, health} = MainSupervisor.health()

      assert is_map(health)
      assert health.status in [:healthy, :degraded, :unhealthy]
      assert is_map(health.supervisors)
      assert Map.has_key?(health.supervisors, :core)
      assert Map.has_key?(health.supervisors, :intelligence)
      assert Map.has_key?(health.supervisors, :risk)
      assert Map.has_key?(health.supervisors, :operations)
      assert is_map(health.metrics)
      assert %DateTime{} = health.timestamp
    end

    test "domain_status/1 returns status for valid domains" do
      for domain <- [:core, :intelligence, :risk, :operations] do
        {:ok, status} = MainSupervisor.domain_status(domain)
        assert is_map(status)
        assert status.status in [:healthy, :degraded, :down]
      end
    end

    test "domain_status/1 returns error for invalid domain" do
      assert {:error, {:invalid_domain, :invalid}} = MainSupervisor.domain_status(:invalid)
    end

    test "process_counts/0 returns process statistics" do
      counts = MainSupervisor.process_counts()

      assert is_map(counts)
      assert Map.has_key?(counts, :monitors)
      assert Map.has_key?(counts, :total_registry)
      assert is_integer(counts.monitors)
      assert is_integer(counts.total_registry)
    end

    test "list_monitors/0 returns list of active monitors" do
      monitors = MainSupervisor.list_monitors()

      assert is_list(monitors)
    end
  end

  describe "PrismaticPerimeterWeb.Core.Supervisor" do
    test "status/0 returns core services status" do
      {:ok, status} = Core.Supervisor.status()

      assert is_map(status)
      assert status.supervisor == PrismaticPerimeterWeb.Core.Supervisor
      assert status.strategy == :rest_for_one
      assert is_map(status.services)
      assert is_integer(status.monitor_count)
    end

    test "health_check/0 returns health status" do
      result = Core.Supervisor.health_check()

      assert result == :ok or match?({:error, _}, result)
    end

    test "list_monitors/0 returns list of monitors" do
      monitors = Core.Supervisor.list_monitors()

      assert is_list(monitors)
    end
  end

  describe "PrismaticPerimeterWeb.Intelligence.Supervisor" do
    test "status/0 returns intelligence services status" do
      {:ok, status} = Intelligence.Supervisor.status()

      assert is_map(status)
      assert status.supervisor == PrismaticPerimeterWeb.Intelligence.Supervisor
      assert status.strategy == :one_for_one
      assert is_map(status.services)
    end

    test "health_check/0 returns health status" do
      result = Intelligence.Supervisor.health_check()

      assert result == :ok or match?({:error, _}, result)
    end

    test "feed_status/0 returns threat intelligence feed status" do
      {:ok, feed_status} = Intelligence.Supervisor.feed_status()

      assert is_map(feed_status)
    end
  end

  describe "PrismaticPerimeterWeb.Risk.Supervisor" do
    test "status/0 returns risk services status" do
      {:ok, status} = Risk.Supervisor.status()

      assert is_map(status)
      assert status.supervisor == PrismaticPerimeterWeb.Risk.Supervisor
      assert status.strategy == :one_for_one
      assert is_map(status.services)
    end

    test "health_check/0 returns health status" do
      result = Risk.Supervisor.health_check()

      assert result == :ok or match?({:error, _}, result)
    end

    test "supported_frameworks/0 returns list of compliance frameworks" do
      {:ok, frameworks} = Risk.Supervisor.supported_frameworks()

      assert is_list(frameworks)
      assert :nis2 in frameworks
      assert :zkb_264_2025 in frameworks
    end
  end

  describe "PrismaticPerimeterWeb.Operations.Supervisor" do
    test "status/0 returns operations services status" do
      {:ok, status} = Operations.Supervisor.status()

      assert is_map(status)
      assert status.supervisor == PrismaticPerimeterWeb.Operations.Supervisor
      assert status.strategy == :one_for_one
      assert is_map(status.services)
    end

    test "health_check/0 returns health status" do
      result = Operations.Supervisor.health_check()

      assert result == :ok or match?({:error, _}, result)
    end

    test "list_remediation_rules/0 returns list of remediation rules" do
      rules = Operations.Supervisor.list_remediation_rules()

      assert is_list(rules)
      assert Enum.all?(rules, &is_map/1)
    end

    test "exporter_status/0 returns audit exporter status" do
      status = Operations.Supervisor.exporter_status()

      assert is_map(status)
    end
  end

  describe "PrismaticPerimeterWeb.Application" do
    test "health_check/0 returns comprehensive health status" do
      {:ok, health} = PrismaticPerimeterWeb.Application.health_check()

      assert is_map(health)
    end

    test "quick_health_check/0 returns legacy format health status" do
      {:ok, health} = PrismaticPerimeterWeb.Application.quick_health_check()

      assert is_map(health)
      assert is_boolean(health.healthy)
      assert is_map(health.services)
      assert %DateTime{} = health.timestamp
    end

    test "domain_status/1 delegates to supervisor" do
      {:ok, status} = PrismaticPerimeterWeb.Application.domain_status(:core)

      assert is_map(status)
    end

    test "process_counts/0 returns counts" do
      counts = PrismaticPerimeterWeb.Application.process_counts()

      assert is_map(counts)
    end

    test "list_monitors/0 returns monitors" do
      monitors = PrismaticPerimeterWeb.Application.list_monitors()

      assert is_list(monitors)
    end
  end

  describe "Fault Tolerance" do
    @tag :integration
    test "supervision tree survives individual service restart" do
      # Get initial health
      {:ok, initial_health} = MainSupervisor.health()
      assert initial_health.status in [:healthy, :degraded]

      # Restart operations domain (safest to test)
      result = MainSupervisor.restart_domain(:operations)
      assert result == :ok or match?({:error, _}, result)

      # Allow supervisor to stabilize
      Process.sleep(100)

      # Verify tree is still operational
      {:ok, post_restart_health} = MainSupervisor.health()
      assert post_restart_health.status in [:healthy, :degraded]
    end
  end
end

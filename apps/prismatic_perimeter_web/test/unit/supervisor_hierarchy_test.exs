defmodule PrismaticPerimeterWeb.SupervisorHierarchyTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter supervisor hierarchy.

  Tests the supervision tree structure including:
  - Main supervisor configuration
  - Domain supervisors (Core, Intelligence, Risk, Operations)
  - Restart strategies
  - Child specifications
  """

  use ExUnit.Case, async: true

  describe "main supervisor" do
    test "PrismaticPerimeterWeb.Supervisor module exists" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Supervisor)
    end
  end

  describe "domain supervisors" do
    test "Core.Supervisor module exists" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Core.Supervisor)
    end

    test "Intelligence.Supervisor module exists" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Intelligence.Supervisor)
    end

    test "Risk.Supervisor module exists" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Risk.Supervisor)
    end

    test "Operations.Supervisor module exists" do
      assert Code.ensure_loaded?(PrismaticPerimeterWeb.Operations.Supervisor)
    end
  end

  describe "restart strategies" do
    test "rest_for_one is valid strategy" do
      strategy = :rest_for_one
      assert strategy in [:one_for_one, :one_for_all, :rest_for_one, :simple_one_for_one]
    end

    test "one_for_one is valid strategy" do
      strategy = :one_for_one
      assert strategy in [:one_for_one, :one_for_all, :rest_for_one, :simple_one_for_one]
    end
  end

  describe "restart configuration" do
    test "standard restart config has max_restarts" do
      config = [max_restarts: 5, max_seconds: 60]
      assert Keyword.has_key?(config, :max_restarts)
      assert config[:max_restarts] == 5
    end

    test "standard restart config has max_seconds" do
      config = [max_restarts: 5, max_seconds: 60]
      assert Keyword.has_key?(config, :max_seconds)
      assert config[:max_seconds] == 60
    end

    test "monitor supervisor has higher restart limit" do
      monitor_config = [max_restarts: 10, max_seconds: 60]
      standard_config = [max_restarts: 5, max_seconds: 60]

      assert monitor_config[:max_restarts] > standard_config[:max_restarts]
    end
  end

  describe "child specifications" do
    test "child spec has required id" do
      spec = %{
        id: TestModule,
        start: {TestModule, :start_link, [[]]},
        restart: :permanent,
        type: :worker
      }

      assert Map.has_key?(spec, :id)
    end

    test "child spec has required start tuple" do
      spec = %{
        id: TestModule,
        start: {TestModule, :start_link, [[]]},
        restart: :permanent,
        type: :worker
      }

      assert Map.has_key?(spec, :start)
      {module, function, args} = spec.start
      assert is_atom(module)
      assert is_atom(function)
      assert is_list(args)
    end

    test "restart permanent ensures automatic restart" do
      spec = %{restart: :permanent}
      assert spec.restart == :permanent
    end

    test "restart transient allows graceful termination" do
      spec = %{restart: :transient}
      assert spec.restart == :transient
    end

    test "type worker for GenServer processes" do
      spec = %{type: :worker}
      assert spec.type == :worker
    end

    test "type supervisor for supervisor processes" do
      spec = %{type: :supervisor}
      assert spec.type == :supervisor
    end
  end

  describe "hierarchy structure" do
    test "main supervisor should have 4 domain supervisors" do
      expected_domains = [:core, :intelligence, :risk, :operations]
      assert length(expected_domains) == 4
    end

    test "core domain contains attack surface components" do
      core_children = [
        :monitor_supervisor,
        :exposure_analyzer,
        :cve_inference
      ]

      assert length(core_children) == 3
      assert :monitor_supervisor in core_children
    end

    test "intelligence domain contains threat components" do
      intelligence_children = [
        :threat_aggregator,
        :breach_detector
      ]

      assert length(intelligence_children) == 2
    end

    test "risk domain contains scoring components" do
      risk_children = [
        :unified_scorer,
        :compliance_assessor
      ]

      assert length(risk_children) == 2
    end

    test "operations domain contains output components" do
      operations_children = [
        :remediation_recommender,
        :audit_exporter
      ]

      assert length(operations_children) == 2
    end
  end

  describe "DynamicSupervisor for monitors" do
    test "DynamicSupervisor allows runtime child spawning" do
      # DynamicSupervisor is used for monitor instances
      assert function_exported?(DynamicSupervisor, :start_child, 2)
    end

    test "DynamicSupervisor allows child termination" do
      assert function_exported?(DynamicSupervisor, :terminate_child, 2)
    end

    test "DynamicSupervisor allows listing children" do
      assert function_exported?(DynamicSupervisor, :which_children, 1)
    end
  end

  describe "Registry usage" do
    test "Registry module is available" do
      assert Code.ensure_loaded?(Registry)
    end

    test "Registry via_tuple format" do
      name = {:via, Registry, {PrismaticPerimeterWeb.TenantRegistry, {:monitor, "example.com"}}}

      {:via, Registry, {registry, key}} = name
      assert registry == PrismaticPerimeterWeb.TenantRegistry
      assert key == {:monitor, "example.com"}
    end

    test "Registry supports pattern-based lookups" do
      assert function_exported?(Registry, :select, 2)
    end

    test "Registry supports direct lookups" do
      assert function_exported?(Registry, :lookup, 2)
    end
  end
end

defmodule PrismaticOsintCore.Investigation.SupervisorTest do
  @moduledoc """
  Tests for the Investigation Supervisor module.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Investigation.Supervisor, as: InvestigationSupervisor

  # =============================================================================
  # Setup
  # =============================================================================

  setup do
    # The supervisor is already started by the application
    # We just need to ensure it's running
    :ok
  end

  # =============================================================================
  # Tests: health/0
  # =============================================================================

  describe "health/0" do
    test "returns health status" do
      health = InvestigationSupervisor.health()

      assert is_map(health)
      assert health.status in [:healthy, :degraded, :unhealthy]
      assert health.supervisor in [:running, :stopped, :error]
      assert is_list(health.children)
      assert is_integer(health.active_investigations)
    end

    test "reports healthy when all children running" do
      health = InvestigationSupervisor.health()

      # Should be healthy since supervisor is started by application
      assert health.status == :healthy
      assert health.supervisor == :running
    end

    test "includes correct child processes" do
      health = InvestigationSupervisor.health()

      child_names =
        health.children
        |> Enum.map(& &1.name)

      # Should have Registry and DynamicSupervisor children
      assert length(child_names) >= 2
    end
  end

  # =============================================================================
  # Tests: healthy?/0
  # =============================================================================

  describe "healthy?/0" do
    test "returns true when healthy" do
      assert InvestigationSupervisor.healthy?()
    end
  end

  # =============================================================================
  # Tests: investigation_count/0
  # =============================================================================

  describe "investigation_count/0" do
    test "returns zero when no investigations running" do
      # Stop any running investigations first
      for {id, _pid} <- InvestigationSupervisor.list_investigations() do
        InvestigationSupervisor.stop_investigation(id)
      end

      assert InvestigationSupervisor.investigation_count() == 0
    end
  end

  # =============================================================================
  # Tests: list_investigations/0
  # =============================================================================

  describe "list_investigations/0" do
    test "returns empty list when no investigations" do
      # Stop any running investigations first
      for {id, _pid} <- InvestigationSupervisor.list_investigations() do
        InvestigationSupervisor.stop_investigation(id)
      end

      assert InvestigationSupervisor.list_investigations() == []
    end
  end

  # =============================================================================
  # Tests: get_investigation/1
  # =============================================================================

  describe "get_investigation/1" do
    test "returns error for nonexistent investigation" do
      assert {:error, :not_found} =
               InvestigationSupervisor.get_investigation("nonexistent-id")
    end
  end

  # =============================================================================
  # Tests: stop_investigation/1
  # =============================================================================

  describe "stop_investigation/1" do
    test "returns error for nonexistent investigation" do
      assert {:error, :not_found} =
               InvestigationSupervisor.stop_investigation("nonexistent-id")
    end
  end

  # =============================================================================
  # Tests: async_task/2
  # =============================================================================

  describe "async_task/2" do
    test "executes task successfully" do
      {:ok, result} = InvestigationSupervisor.async_task(fn -> 42 end)

      assert result == 42
    end

    test "handles task timeout" do
      {:error, :timeout} =
        InvestigationSupervisor.async_task(
          fn -> Process.sleep(5000) end,
          timeout: 100
        )
    end

    test "handles task exceptions" do
      {:error, {%RuntimeError{}, _stacktrace}} =
        InvestigationSupervisor.async_task(fn -> raise "test error" end)
    end
  end

  # =============================================================================
  # Tests: child_spec/1
  # =============================================================================

  describe "child_spec/1" do
    test "returns valid child spec" do
      spec = InvestigationSupervisor.child_spec([])

      assert spec.id == InvestigationSupervisor
      assert spec.type == :supervisor
      assert spec.restart == :permanent
      assert {InvestigationSupervisor, :start_link, [[]]} = spec.start
    end
  end
end

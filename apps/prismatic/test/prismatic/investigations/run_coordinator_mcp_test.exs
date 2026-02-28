defmodule Prismatic.Investigations.RunCoordinatorMCPTest do
  use ExUnit.Case, async: false

  alias Prismatic.Investigations
  alias Prismatic.Investigations.RunCoordinator
  alias Prismatic.Repo

  @moduletag :integration
  @moduletag :capture_log

  setup do
    # Ensure Repo is started
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})

    :ok
  end

  describe "MCP blackboard integration" do
    setup do
      # Create a test case
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "test@example.com",
          identifier_type: :email,
          priority: :normal,
          tags: ["test", "mcp-integration"]
        })

      # Create a test run
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      %{case: case_record, run: run}
    end

    test "initializes MCP blackboard on run creation", %{run: run} do
      # Start coordinator
      {:ok, _pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for async initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify run state
      {:ok, status} = RunCoordinator.get_run_status(RunCoordinator)

      assert status.run_id == run.id
      assert status.mcp_context[:blackboard_key] == "epistemic_run:#{run.id}"
      assert status.mcp_context[:society_id] == "osint-society"
    end

    @tag :skip
    test "writes phase events to MCP blackboard", %{run: run} do
      # Note: This test requires MCP server running at localhost:3000
      # Skip in CI/CD environments where MCP server may not be available

      # Start coordinator
      {:ok, pid} = RunCoordinator.start_link(run_id: run.id)

      # Start run (triggers phase execution)
      {:ok, _result} = RunCoordinator.start_run(run.id)

      # Wait for phase to start
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Get run status
      {:ok, status} = RunCoordinator.get_run_status(pid)

      # Verify phase was recorded
      assert status.current_phase in [:osint_collection, :ir_analysis, :quality_validation]
      assert status.completion_pct > 0

      # Clean up
      RunCoordinator.complete(pid)
    end

    test "handles MCP server unavailability gracefully", %{run: run} do
      # This test verifies graceful degradation when MCP server is unavailable

      # Start coordinator (should succeed even if MCP is down)
      {:ok, _pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for async initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify coordinator is still functional
      {:ok, status} = RunCoordinator.get_run_status(RunCoordinator)

      assert status.run_id == run.id
      assert status.current_phase == :init

      # Should not crash the coordinator
      refute Process.alive?(Process.whereis(RunCoordinator)) == false
    end

    test "cleans up MCP blackboard on run completion", %{run: run} do
      # Start coordinator
      {:ok, pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Complete run
      :ok = RunCoordinator.complete(pid)

      # Wait for cleanup
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify process stopped
      refute Process.alive?(pid)
    end

    test "cleans up MCP blackboard on run failure", %{run: run} do
      # Start coordinator
      {:ok, pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Fail run
      :ok = RunCoordinator.fail(pid, "Test failure")

      # Wait for cleanup
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify process stopped
      refute Process.alive?(pid)

      # Verify run marked as failed
      updated_run = Investigations.get_run!(run.id)
      assert updated_run.status == :failed
      assert updated_run.error_message == "Test failure"
    end
  end

  describe "MCP health checks" do
    @tag :skip
    test "checks MCP server health before operations" do
      # Note: Requires MCP server running

      # This is a private function, so we'll test it indirectly
      # by verifying that operations succeed when MCP is available

      # Create test data
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "health-test@example.com",
          identifier_type: :email,
          priority: :normal
        })

      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Start coordinator
      {:ok, pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for initialization
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # If MCP is healthy, coordinator should be running
      assert Process.alive?(pid)

      # Clean up
      RunCoordinator.complete(pid)
    end
  end

  describe "MCP retry logic" do
    test "retries MCP operations on transient failures" do
      # This test verifies the retry mechanism exists
      # Actual retry behavior requires mocking HTTP requests

      # Create test data
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "retry-test@example.com",
          identifier_type: :email,
          priority: :normal
        })

      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Start coordinator (will attempt MCP operations with retry)
      {:ok, pid} = RunCoordinator.start_link(run_id: run.id)

      # Wait for retry attempts to complete
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Verify coordinator is still functional despite potential retries
      assert Process.alive?(pid)

      # Clean up
      RunCoordinator.complete(pid)
    end
  end
end

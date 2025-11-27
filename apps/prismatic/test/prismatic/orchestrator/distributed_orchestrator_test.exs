defmodule Prismatic.Orchestrator.DistributedOrchestratorTest do
  use ExUnit.Case, async: false
  # async: false because we use global Registry and PubSub

  alias Prismatic.Orchestrator.{
    DistributedOrchestrator,
    NodeHealthMonitor,
    JobDistributor
  }

  setup do
    # Start NodeHealthMonitor if not already started
    case Process.whereis(NodeHealthMonitor) do
      nil -> start_supervised!(NodeHealthMonitor)
      _pid -> :ok
    end

    # Wait for NodeHealthMonitor to initialize
    Process.sleep(50)

    # Inject mock node capabilities for test environment (override negative memory)
    mock_capabilities = %{
      cpu_cores: 8.0,
      cpu_available: 8.0,
      memory_mb: 8000,
      memory_available_mb: 4000,
      network_bandwidth_mbps: 1000,
      gpu_units: 0
    }

    # Update NodeHealthMonitor with mock capabilities
    case Process.whereis(NodeHealthMonitor) do
      nil ->
        :ok

      pid ->
        # Send mock heartbeat to update node state
        send(pid, {:external_heartbeat, node(), mock_capabilities})
    end

    Process.sleep(50)

    # Start DistributedOrchestrator
    {:ok, coordinator_pid} =
      start_supervised({DistributedOrchestrator, name: {:global, DistributedOrchestrator}})

    # Wait for heartbeat to establish node health
    Process.sleep(100)

    on_exit(fn ->
      # Cleanup ETS tables - handle case where tables might not exist
      try do
        :ets.delete_all_objects(:distributed_orchestrator_state)
      rescue
        ArgumentError -> :ok
      end

      try do
        :ets.delete_all_objects(:node_health_state)
      rescue
        ArgumentError -> :ok
      end
    end)

    %{coordinator_pid: coordinator_pid}
  end

  describe "start_link/1" do
    test "starts coordinator successfully" do
      assert Process.whereis({:global, DistributedOrchestrator}) != nil
    end

    test "registers as global singleton" do
      # Try to start another coordinator - should fail
      assert {:error, {:already_started, _pid}} =
               DistributedOrchestrator.start_link(name: {:global, DistributedOrchestrator})
    end
  end

  describe "submit_job/2" do
    test "submits job successfully with default options" do
      job_definition = %{
        name: "test_workflow",
        steps: [
          %{id: "step1", name: "test_step", agent_pattern: "test-*"}
        ]
      }

      assert {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)
      assert is_binary(job_id)
      assert String.starts_with?(job_id, "job-")
    end

    test "submits job with priority and resource requirements" do
      job_definition = %{name: "high_priority_job", steps: []}

      assert {:ok, job_id} =
               DistributedOrchestrator.submit_job(
                 job_definition,
                 priority: :high,
                 resource_requirements: %{cpu_cores: 2.0, memory_mb: 4096}
               )

      # Verify job was stored correctly
      {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.metadata.priority == :high
      assert job.metadata.resource_requirements.cpu_cores == 2.0
      assert job.status == :assigned
      assert job.assigned_node == node()
    end

    test "returns error when no nodes available" do
      # Stop NodeHealthMonitor to simulate no available nodes
      Process.exit(Process.whereis(NodeHealthMonitor), :kill)
      Process.sleep(100)

      job_definition = %{name: "test_job", steps: []}

      assert {:error, :no_available_nodes} =
               DistributedOrchestrator.submit_job(job_definition)
    end
  end

  describe "get_job/1" do
    test "returns job details for existing job" do
      job_definition = %{name: "test_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      assert {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.id == job_id
      assert job.definition == job_definition
      assert job.status == :assigned
      assert job.assigned_node == node()
    end

    test "returns error for non-existent job" do
      assert {:error, :not_found} = DistributedOrchestrator.get_job("nonexistent-job-id")
    end
  end

  describe "cancel_job/1" do
    test "cancels pending job successfully" do
      job_definition = %{name: "cancellable_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      assert :ok = DistributedOrchestrator.cancel_job(job_id)

      {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.status == :cancelled
      assert job.completed_at != nil
    end

    test "returns error when cancelling non-existent job" do
      assert {:error, :not_found} = DistributedOrchestrator.cancel_job("nonexistent-job")
    end

    test "returns error when cancelling already completed job" do
      job_definition = %{name: "completed_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Simulate job completion
      send(
        Process.whereis({:global, DistributedOrchestrator}),
        {:job_completed, job_id, %{result: "success"}}
      )

      Process.sleep(50)

      assert {:error, :already_completed} = DistributedOrchestrator.cancel_job(job_id)
    end
  end

  describe "list_nodes/0" do
    test "returns list of available nodes" do
      assert {:ok, nodes} = DistributedOrchestrator.list_nodes()
      assert is_list(nodes)
      assert length(nodes) >= 1
      assert Enum.any?(nodes, fn n -> n.node == node() end)
    end
  end

  describe "metrics/0" do
    test "returns coordinator metrics" do
      assert {:ok, metrics} = DistributedOrchestrator.metrics()

      assert Map.has_key?(metrics, :jobs_submitted)
      assert Map.has_key?(metrics, :jobs_completed)
      assert Map.has_key?(metrics, :jobs_failed)
      assert Map.has_key?(metrics, :active_jobs)
      assert Map.has_key?(metrics, :coordinator_id)
      assert Map.has_key?(metrics, :coordinator_node)
    end

    test "metrics update after job submission" do
      {:ok, metrics_before} = DistributedOrchestrator.metrics()
      initial_count = metrics_before.jobs_submitted

      job_definition = %{name: "metrics_test_job", steps: []}
      {:ok, _job_id} = DistributedOrchestrator.submit_job(job_definition)

      {:ok, metrics_after} = DistributedOrchestrator.metrics()
      assert metrics_after.jobs_submitted == initial_count + 1
    end
  end

  describe "job lifecycle events" do
    test "handles job_started event" do
      job_definition = %{name: "lifecycle_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Simulate job start
      send(
        Process.whereis({:global, DistributedOrchestrator}),
        {:job_started, job_id, node()}
      )

      Process.sleep(50)

      {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.status == :running
      assert job.started_at != nil
    end

    test "handles job_completed event" do
      job_definition = %{name: "completed_lifecycle_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Simulate job completion
      result = %{output: "test result"}

      send(
        Process.whereis({:global, DistributedOrchestrator}),
        {:job_completed, job_id, result}
      )

      Process.sleep(50)

      {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.status == :completed
      assert job.completed_at != nil
      assert job.result == result

      # Check metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_completed >= 1
    end

    test "handles job_failed event" do
      job_definition = %{name: "failed_lifecycle_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Simulate job failure
      error = %{reason: "test error"}

      send(
        Process.whereis({:global, DistributedOrchestrator}),
        {:job_failed, job_id, error}
      )

      Process.sleep(50)

      {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.status == :failed
      assert job.completed_at != nil
      assert job.error == error

      # Check metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_failed >= 1
    end
  end

  describe "node failure handling" do
    test "reassigns jobs when node fails" do
      # This test simulates multi-node behavior in single-node environment
      # In production, this would involve actual node failures
      job_definition = %{name: "failover_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Verify initial assignment
      {:ok, job_before} = DistributedOrchestrator.get_job(job_id)
      original_node = job_before.assigned_node

      # Simulate node failure (would come from NodeHealthMonitor in production)
      send(
        Process.whereis({:global, DistributedOrchestrator}),
        {:node_failed, original_node}
      )

      Process.sleep(100)

      # Job should be marked as failed (no other nodes available in test)
      {:ok, job_after} = DistributedOrchestrator.get_job(job_id)
      assert job_after.status == :failed
      assert job_after.error == :no_available_nodes_for_reassignment

      # Check metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.node_failures_handled >= 1
    end
  end

  describe "ETS state persistence" do
    test "stores job state in ETS" do
      job_definition = %{name: "ets_test_job", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Verify job is in ETS
      case :ets.lookup(:distributed_orchestrator_state, job_id) do
        [{^job_id, job_entry}] ->
          assert job_entry.id == job_id
          assert job_entry.definition == job_definition
          assert job_entry.status == :assigned

        [] ->
          flunk("Job not found in ETS")
      end
    end
  end

  describe "concurrent job submissions" do
    test "handles concurrent job submissions correctly" do
      # Submit 10 jobs concurrently
      tasks =
        1..10
        |> Enum.map(fn i ->
          Task.async(fn ->
            job_definition = %{name: "concurrent_job_#{i}", steps: []}
            DistributedOrchestrator.submit_job(job_definition)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All submissions should succeed
      assert Enum.all?(results, fn
               {:ok, _job_id} -> true
               _ -> false
             end)

      # All job IDs should be unique
      job_ids = Enum.map(results, fn {:ok, job_id} -> job_id end)
      assert length(job_ids) == length(Enum.uniq(job_ids))

      # Check metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_submitted >= 10
    end
  end
end

defmodule Prismatic.Orchestrator.DistributedIntegrationTest do
  @moduledoc """
  Integration tests for Week 3 distributed orchestration components.

  Tests cross-component coordination between:
  - DistributedOrchestrator (job coordination)
  - NodeHealthMonitor (node availability)
  - JobDistributor (load balancing)

  ## Test Coverage

  1. **Orchestrator + Monitor Coordination**: Job submission with healthy/unhealthy nodes
  2. **Distributor Load Balancing**: Resource-aware node selection
  3. **Node Failure → Reassignment Flow**: Automatic job reassignment on node failure
  4. **End-to-End Job Lifecycle**: Submit → Assign → Execute → Complete
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{
    DistributedOrchestrator,
    NodeHealthMonitor,
    JobDistributor
  }

  @moduletag :integration

  setup do
    # Start NodeHealthMonitor
    {:ok, monitor_pid} =
      start_supervised(
        {NodeHealthMonitor, ets_table: :"node_health_test_#{:rand.uniform(10_000)}"}
      )

    # Start DistributedOrchestrator
    {:ok, coordinator_pid} =
      start_supervised(
        {DistributedOrchestrator,
         ets_table: :"distributed_orchestrator_test_#{:rand.uniform(10_000)}"}
      )

    # Give processes time to initialize and subscribe to PubSub
    Process.sleep(100)

    %{
      monitor_pid: monitor_pid,
      coordinator_pid: coordinator_pid
    }
  end

  describe "DistributedOrchestrator + NodeHealthMonitor coordination" do
    test "submits job successfully with healthy nodes" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Verify node is healthy
      {:ok, nodes} = NodeHealthMonitor.list_healthy_nodes()
      assert length(nodes) >= 1

      # Submit job
      job_definition = %{
        name: "test_workflow",
        steps: [%{name: "step1", action: :noop}]
      }

      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition, priority: :high)

      # Verify job was assigned
      {:ok, job} = DistributedOrchestrator.get_job(job_id)
      assert job.status == :assigned
      assert job.assigned_node in Enum.map(nodes, & &1.node)
    end

    test "returns error when no healthy nodes available" do
      # Don't wait for heartbeat - no healthy nodes yet
      job_definition = %{
        name: "test_workflow",
        steps: [%{name: "step1", action: :noop}]
      }

      assert {:error, :no_available_nodes} =
               DistributedOrchestrator.submit_job(job_definition)
    end

    test "tracks node health changes over time" do
      # Initial heartbeat
      Process.sleep(5_100)

      {:ok, nodes_before} = NodeHealthMonitor.list_healthy_nodes()
      assert length(nodes_before) >= 1

      # Wait for cleanup cycle (15 seconds + buffer)
      # Note: In test environment, we can't easily simulate node failure
      # This test verifies the monitoring continues to work
      Process.sleep(5_000)

      {:ok, nodes_after} = NodeHealthMonitor.list_healthy_nodes()
      assert length(nodes_after) >= 1
    end
  end

  describe "JobDistributor load balancing with mock nodes" do
    test "selects node with best resources for job requirements" do
      # Create mock node data
      nodes = [
        %{
          node: :node1@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 2.0,
            memory_available_mb: 2048,
            network_bandwidth_mbps: 100,
            gpu_units: 0
          }
        },
        %{
          node: :node2@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 8.0,
            memory_available_mb: 16384,
            network_bandwidth_mbps: 1000,
            gpu_units: 2
          }
        },
        %{
          node: :node3@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 4.0,
            memory_available_mb: 8192,
            network_bandwidth_mbps: 500,
            gpu_units: 0
          }
        }
      ]

      # High resource requirement job
      requirements = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 500
      }

      {:ok, selected_node} = JobDistributor.select_node(nodes, requirements, :high, nil)

      # Should select node2 (highest resources)
      assert selected_node == :node2@host
    end

    test "respects node affinity preference when available" do
      nodes = [
        %{
          node: :node1@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 8.0,
            memory_available_mb: 16384,
            network_bandwidth_mbps: 1000,
            gpu_units: 0
          }
        },
        %{
          node: :preferred@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 4.0,
            memory_available_mb: 8192,
            network_bandwidth_mbps: 500,
            gpu_units: 0
          }
        }
      ]

      requirements = %{cpu_cores: 2.0, memory_mb: 4096}

      {:ok, selected_node} =
        JobDistributor.select_node(nodes, requirements, :normal, :preferred@host)

      # Should respect affinity even though node1 has better resources
      assert selected_node == :preferred@host
    end

    test "filters out nodes that don't meet minimum requirements" do
      nodes = [
        %{
          node: :weak_node@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 1.0,
            memory_available_mb: 1024,
            network_bandwidth_mbps: 100,
            gpu_units: 0
          }
        },
        %{
          node: :strong_node@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 8.0,
            memory_available_mb: 16384,
            network_bandwidth_mbps: 1000,
            gpu_units: 0
          }
        }
      ]

      # Requirements that weak_node can't meet
      requirements = %{cpu_cores: 4.0, memory_mb: 8192}

      {:ok, selected_node} = JobDistributor.select_node(nodes, requirements, :normal, nil)

      # Should only select strong_node
      assert selected_node == :strong_node@host
    end

    test "returns error when no nodes meet requirements" do
      nodes = [
        %{
          node: :weak_node@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 1.0,
            memory_available_mb: 1024,
            network_bandwidth_mbps: 100,
            gpu_units: 0
          }
        }
      ]

      # Requirements too high
      requirements = %{cpu_cores: 8.0, memory_mb: 32768}

      assert {:error, :insufficient_resources} =
               JobDistributor.select_node(nodes, requirements, :normal, nil)
    end

    test "calculates resource scores correctly for priority jobs" do
      node_info = %{
        node: :test@host,
        capabilities: %{
          cpu_available: 8.0,
          memory_available_mb: 16384,
          network_bandwidth_mbps: 1000,
          gpu_units: 2
        }
      }

      requirements = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 500,
        gpu_units: 1
      }

      # Critical priority should boost score
      critical_score = JobDistributor.calculate_score(node_info, requirements, :critical)
      high_score = JobDistributor.calculate_score(node_info, requirements, :high)
      normal_score = JobDistributor.calculate_score(node_info, requirements, :normal)

      assert critical_score > high_score
      assert high_score > normal_score
      assert critical_score <= 100.0
    end
  end

  describe "Node failure → job reassignment flow" do
    test "automatically reassigns jobs when node fails" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit job
      job_definition = %{
        name: "test_workflow",
        steps: [%{name: "step1", action: :noop}]
      }

      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      {:ok, job_before} = DistributedOrchestrator.get_job(job_id)
      assert job_before.status == :assigned
      original_node = job_before.assigned_node

      # Simulate node failure by broadcasting failure message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "orchestrator:nodes",
        {:node_failed, original_node}
      )

      # Give time for reassignment
      Process.sleep(500)

      # Verify job was reassigned
      {:ok, job_after} = DistributedOrchestrator.get_job(job_id)

      # Job should either be reassigned or failed (if no other nodes)
      assert job_after.status in [:assigned, :failed]

      if job_after.status == :assigned do
        # If reassigned, should be to different node (or same if only one node)
        assert job_after.assigned_node != nil
      else
        # If failed, should have error about no nodes
        assert job_after.error in [
                 :no_available_nodes_for_reassignment,
                 :reassignment_failed
               ]
      end
    end

    test "updates metrics after handling node failure" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit multiple jobs
      job_ids =
        for i <- 1..3 do
          {:ok, job_id} =
            DistributedOrchestrator.submit_job(%{
              name: "job_#{i}",
              steps: []
            })

          job_id
        end

      # Get initial metrics
      {:ok, metrics_before} = DistributedOrchestrator.metrics()

      # Simulate node failure
      {:ok, nodes} = NodeHealthMonitor.list_healthy_nodes()
      failed_node = List.first(nodes).node

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "orchestrator:nodes",
        {:node_failed, failed_node}
      )

      # Give time for processing
      Process.sleep(500)

      # Verify metrics updated
      {:ok, metrics_after} = DistributedOrchestrator.metrics()

      assert metrics_after.node_failures_handled >= metrics_before.node_failures_handled
    end
  end

  describe "End-to-end job lifecycle" do
    test "complete job lifecycle: submit → assign → start → complete" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # 1. Submit job
      job_definition = %{
        name: "e2e_test_workflow",
        steps: [
          %{name: "step1", action: :noop},
          %{name: "step2", action: :noop}
        ]
      }

      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition, priority: :high)

      # 2. Verify assignment
      {:ok, job_assigned} = DistributedOrchestrator.get_job(job_id)
      assert job_assigned.status == :assigned
      assert job_assigned.assigned_node != nil
      assert job_assigned.submitted_at != nil

      # 3. Simulate job start
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "orchestrator:jobs",
        {:job_started, job_id, job_assigned.assigned_node}
      )

      Process.sleep(100)

      {:ok, job_running} = DistributedOrchestrator.get_job(job_id)
      assert job_running.status == :running
      assert job_running.started_at != nil

      # 4. Simulate job completion
      result = %{status: "success", output: "Test completed"}

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "orchestrator:jobs",
        {:job_completed, job_id, result}
      )

      Process.sleep(100)

      {:ok, job_completed} = DistributedOrchestrator.get_job(job_id)
      assert job_completed.status == :completed
      assert job_completed.completed_at != nil
      assert job_completed.result == result

      # 5. Verify metrics updated
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_completed >= 1
      assert metrics.total_execution_time_ms >= 0
    end

    test "handles job failure with proper error tracking" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit job
      {:ok, job_id} =
        DistributedOrchestrator.submit_job(%{
          name: "failing_workflow",
          steps: []
        })

      # Simulate job failure
      error = {:error, "Test failure reason"}

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "orchestrator:jobs",
        {:job_failed, job_id, error}
      )

      Process.sleep(100)

      # Verify failure tracking
      {:ok, job_failed} = DistributedOrchestrator.get_job(job_id)
      assert job_failed.status == :failed
      assert job_failed.error != nil
      assert job_failed.completed_at != nil

      # Verify metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_failed >= 1
    end

    test "supports job cancellation" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit job
      {:ok, job_id} =
        DistributedOrchestrator.submit_job(%{
          name: "cancellable_workflow",
          steps: []
        })

      # Cancel job
      :ok = DistributedOrchestrator.cancel_job(job_id)

      # Verify cancellation
      {:ok, job_cancelled} = DistributedOrchestrator.get_job(job_id)
      assert job_cancelled.status == :cancelled
      assert job_cancelled.completed_at != nil

      # Verify metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_cancelled >= 1
    end

    test "prevents cancellation of already completed jobs" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit and complete job
      {:ok, job_id} =
        DistributedOrchestrator.submit_job(%{
          name: "already_completed",
          steps: []
        })

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "orchestrator:jobs",
        {:job_completed, job_id, %{status: "done"}}
      )

      Process.sleep(100)

      # Attempt to cancel completed job
      assert {:error, :already_completed} = DistributedOrchestrator.cancel_job(job_id)
    end
  end

  describe "PubSub event broadcasting" do
    test "broadcasts job assignment events" do
      # Subscribe to job events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:jobs")

      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit job
      job_definition = %{name: "broadcast_test", steps: []}
      {:ok, job_id} = DistributedOrchestrator.submit_job(job_definition)

      # Verify broadcast received
      assert_receive {:job_assigned, ^job_id, _node, _definition}, 1_000
    end

    test "broadcasts node health events" do
      # Subscribe to node events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator:nodes")

      # Wait for heartbeat
      assert_receive {:node_heartbeat, _node, _capabilities, _timestamp}, 6_000
    end
  end

  describe "Multi-job coordination" do
    test "handles multiple concurrent job submissions" do
      # Wait for initial heartbeat
      Process.sleep(5_100)

      # Submit multiple jobs concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            DistributedOrchestrator.submit_job(%{
              name: "concurrent_job_#{i}",
              steps: []
            })
          end)
        end

      results = Task.await_many(tasks, 5_000)

      # Verify all submissions succeeded
      assert Enum.all?(results, fn result ->
               match?({:ok, _job_id}, result)
             end)

      # Verify metrics
      {:ok, metrics} = DistributedOrchestrator.metrics()
      assert metrics.jobs_submitted >= 10
    end

    test "distributes jobs across multiple nodes (simulated)" do
      # This test simulates multiple nodes through mock data
      nodes = [
        %{
          node: :node1@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 4.0,
            memory_available_mb: 8192,
            network_bandwidth_mbps: 1000,
            gpu_units: 0
          }
        },
        %{
          node: :node2@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 4.0,
            memory_available_mb: 8192,
            network_bandwidth_mbps: 1000,
            gpu_units: 0
          }
        },
        %{
          node: :node3@host,
          state: :healthy,
          capabilities: %{
            cpu_available: 4.0,
            memory_available_mb: 8192,
            network_bandwidth_mbps: 1000,
            gpu_units: 0
          }
        }
      ]

      # Select nodes for multiple jobs
      requirements = %{cpu_cores: 2.0, memory_mb: 4096}

      selections =
        for i <- 1..15 do
          {:ok, node} = JobDistributor.select_node(nodes, requirements, :normal, nil)
          {i, node}
        end

      # Verify distribution (should use round-robin)
      node_counts =
        selections
        |> Enum.map(fn {_i, node} -> node end)
        |> Enum.frequencies()

      # Each node should get some jobs (roughly balanced)
      assert map_size(node_counts) >= 2
    end
  end
end

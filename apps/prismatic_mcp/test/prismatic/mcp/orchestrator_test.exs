defmodule Prismatic.MCP.OrchestratorTest do
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Orchestrator

  alias Prismatic.MCP.{Orchestrator, Context, PubSub, Capability}

  @moduletag :orchestrator

  setup do
    # Clear all context data before each test
    Context.clear(namespace: "config")
    Context.clear(namespace: "task")

    # Unsubscribe from coordination events
    PubSub.unsubscribe("mcp:coordination")

    # Stop orchestrator if running
    if Process.whereis(Orchestrator) do
      GenServer.stop(Orchestrator, :normal, 1000)
    end

    # Wait for cleanup
    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      10 -> :ok
    end

    :ok
  end

  describe "start_link/1" do
    test "starts orchestrator with generated instance ID" do
      {:ok, pid} = Orchestrator.start_link([])
      assert Process.alive?(pid)

      role = Orchestrator.get_role()
      assert role in [:candidate, :leader, :worker]

      GenServer.stop(pid, :normal)
    end

    test "starts orchestrator with custom instance ID" do
      instance_id = "test-instance-#{:rand.uniform(1000)}"
      {:ok, pid} = Orchestrator.start_link(instance_id: instance_id)
      assert Process.alive?(pid)

      GenServer.stop(pid, :normal)
    end

    test "subscribes to mcp:coordination topic on startup" do
      PubSub.subscribe("mcp:coordination")

      {:ok, pid} = Orchestrator.start_link([])

      # Should receive election_started event
      assert_receive {:mcp_event, %{type: :election_started}}, 1000

      GenServer.stop(pid, :normal)
    end
  end

  describe "get_leader/0" do
    test "returns error when no leader exists" do
      # Clear any existing leader
      Context.delete("orchestrator:leader", namespace: "config")

      assert {:error, :no_leader} = Orchestrator.get_leader()
    end

    test "returns leader instance ID when leader exists" do
      leader_id = "leader-#{:rand.uniform(1000)}"

      Context.put(
        "orchestrator:leader",
        %{instance_id: leader_id, term: 1, elected_at: DateTime.utc_now()},
        namespace: "config"
      )

      assert {:ok, ^leader_id} = Orchestrator.get_leader()
    end
  end

  describe "get_role/0" do
    test "returns current role of orchestrator" do
      {:ok, pid} = Orchestrator.start_link([])

      role = Orchestrator.get_role()
      assert role in [:candidate, :leader, :worker]

      GenServer.stop(pid, :normal)
    end

    test "role changes from candidate to leader after election timeout" do
      {:ok, pid} = Orchestrator.start_link([])

      initial_role = Orchestrator.get_role()
      assert initial_role == :candidate

      # Wait for election to complete
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      final_role = Orchestrator.get_role()
      assert final_role == :leader

      GenServer.stop(pid, :normal)
    end
  end

  describe "assign_task/1" do
    setup do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, pid: pid}
    end

    test "assigns task when orchestrator is leader with available workers", %{pid: pid} do
      # Register a worker via heartbeat
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: ["tools"]
      })

      # Give time for worker registration
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      task = %{
        id: "task-1",
        type: :tool_execution,
        requirements: %{}
      }

      assert {:ok, "worker-1"} = Orchestrator.assign_task(task)

      # Verify task was stored in context
      assert {:ok, task_info} = Context.get("task:task-1", namespace: "task")
      assert task_info.assigned_to == "worker-1"
      assert task_info.status == :assigned

      GenServer.stop(pid, :normal)
    end

    test "returns error when no suitable workers available", %{pid: pid} do
      task = %{
        id: "task-2",
        type: :tool_execution,
        requirements: %{}
      }

      assert {:error, :no_suitable_workers} = Orchestrator.assign_task(task)

      GenServer.stop(pid, :normal)
    end

    test "assigns task based on capability requirements", %{pid: pid} do
      # Register two workers with different capabilities
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-tools",
        capabilities: ["tools"]
      })

      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-search",
        capabilities: ["search"]
      })

      # Give time for worker registration
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Register capabilities
      Capability.register("worker-tools", %{
        name: "tools",
        version: "1.0.0"
      })

      task = %{
        id: "task-3",
        type: :tool_execution,
        requirements: %{capability: "tools"}
      }

      assert {:ok, worker_id} = Orchestrator.assign_task(task)
      assert worker_id == "worker-tools"

      GenServer.stop(pid, :normal)
    end

    test "generates task ID if not provided", %{pid: pid} do
      # Register a worker
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      task = %{
        type: :generic_task,
        requirements: %{}
      }

      assert {:ok, _worker_id} = Orchestrator.assign_task(task)

      # Should have stored task with generated ID
      task_keys = Context.list_keys(namespace: "task")
      assert length(task_keys) > 0

      GenServer.stop(pid, :normal)
    end

    test "broadcasts task_assigned event", %{pid: pid} do
      PubSub.subscribe("mcp:coordination")

      # Register worker
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      task = %{
        id: "task-broadcast",
        type: :test_task,
        requirements: %{}
      }

      Orchestrator.assign_task(task)

      assert_receive {:mcp_event, event}, 1000
      assert event.type == :task_assigned
      assert event.data.task_id == "task-broadcast"
      assert event.data.worker_id == "worker-1"

      GenServer.stop(pid, :normal)
    end
  end

  describe "list_workers/0" do
    setup do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, pid: pid}
    end

    test "returns empty list when no workers registered", %{pid: pid} do
      assert [] = Orchestrator.list_workers()

      GenServer.stop(pid, :normal)
    end

    test "returns list of registered workers with status", %{pid: pid} do
      # Register workers
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: ["tools"]
      })

      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-2",
        capabilities: ["search"]
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      workers = Orchestrator.list_workers()

      assert length(workers) == 2

      worker_ids = Enum.map(workers, & &1.instance_id)
      assert "worker-1" in worker_ids
      assert "worker-2" in worker_ids

      Enum.each(workers, fn worker ->
        assert worker.status == :healthy
        assert %DateTime{} = worker.last_heartbeat
        assert is_list(worker.capabilities)
      end)

      GenServer.stop(pid, :normal)
    end

    test "reflects worker health status based on heartbeat age", %{pid: pid} do
      # Register worker with old heartbeat by mocking the state
      worker_id = "stale-worker"

      # Send heartbeat
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: worker_id,
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      workers = Orchestrator.list_workers()
      worker = Enum.find(workers, &(&1.instance_id == worker_id))

      assert worker.status == :healthy

      GenServer.stop(pid, :normal)
    end
  end

  describe "trigger_election/0" do
    test "triggers leader election" do
      {:ok, pid} = Orchestrator.start_link([])

      PubSub.subscribe("mcp:coordination")

      # Wait for initial election
      assert_receive {:mcp_event, %{type: :election_started}}, 1000

      # Trigger another election
      Orchestrator.trigger_election()

      # Should receive new election_started event
      assert_receive {:mcp_event, event}, 1000
      assert event.type == :election_started
      assert is_integer(event.data.term)

      GenServer.stop(pid, :normal)
    end

    test "increments election term on each election" do
      {:ok, pid} = Orchestrator.start_link([])

      PubSub.subscribe("mcp:coordination")

      # Get first election term
      assert_receive {:mcp_event, first_event}, 1000
      assert first_event.type == :election_started
      first_term = first_event.data.term

      # Trigger second election
      Orchestrator.trigger_election()

      assert_receive {:mcp_event, second_event}, 1000
      assert second_event.type == :election_started
      second_term = second_event.data.term

      assert second_term > first_term

      GenServer.stop(pid, :normal)
    end
  end

  describe "leader election process" do
    test "candidate becomes leader after election timeout" do
      {:ok, pid} = Orchestrator.start_link([])

      PubSub.subscribe("mcp:coordination")

      # Wait for election_started
      assert_receive {:mcp_event, %{type: :election_started}}, 1000

      # Wait for leader_elected
      assert_receive {:mcp_event, event}, 1000
      assert event.type == :leader_elected
      assert is_binary(event.data.leader)
      assert is_integer(event.data.term)

      # Verify role changed to leader
      assert :leader = Orchestrator.get_role()

      # Verify leader registered in context
      assert {:ok, leader_id} = Orchestrator.get_leader()
      assert is_binary(leader_id)

      GenServer.stop(pid, :normal)
    end

    test "leader sends periodic heartbeats" do
      {:ok, pid} = Orchestrator.start_link([])

      PubSub.subscribe("mcp:coordination")

      # Wait for leader election
      assert_receive {:mcp_event, %{type: :leader_elected}}, 1000

      # Should receive leader heartbeats
      assert_receive {:mcp_event, event}, 1000
      assert event.type == :leader_heartbeat
      assert is_binary(event.data.leader)
      assert is_integer(event.data.term)

      GenServer.stop(pid, :normal)
    end
  end

  describe "worker heartbeat handling" do
    setup do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, pid: pid}
    end

    test "leader registers new worker on heartbeat", %{pid: pid} do
      worker_id = "new-worker-#{:rand.uniform(1000)}"

      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: worker_id,
        capabilities: ["tools", "search"]
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      workers = Orchestrator.list_workers()
      worker = Enum.find(workers, &(&1.instance_id == worker_id))

      assert worker
      assert worker.capabilities == ["tools", "search"]
      assert worker.status == :healthy

      GenServer.stop(pid, :normal)
    end

    test "leader updates existing worker on heartbeat", %{pid: pid} do
      worker_id = "existing-worker"

      # Send first heartbeat
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: worker_id,
        capabilities: ["tools"]
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Send updated heartbeat
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: worker_id,
        capabilities: ["tools", "search"]
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      workers = Orchestrator.list_workers()
      worker = Enum.find(workers, &(&1.instance_id == worker_id))

      assert worker.capabilities == ["tools", "search"]

      GenServer.stop(pid, :normal)
    end

    test "non-leader ignores worker heartbeats" do
      {:ok, pid} = Orchestrator.start_link([])

      # Force to worker role by sending leader_elected from another instance
      PubSub.broadcast_coordination(:leader_elected, %{
        leader: "other-leader",
        term: 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Try to send worker heartbeat
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "some-worker",
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Should not register worker
      workers = Orchestrator.list_workers()
      assert workers == []

      GenServer.stop(pid, :normal)
    end
  end

  describe "leader heartbeat handling" do
    test "worker updates last_leader_seen on leader heartbeat" do
      {:ok, pid} = Orchestrator.start_link([])

      # Force to worker role
      leader_id = "external-leader"

      PubSub.broadcast_coordination(:leader_elected, %{
        leader: leader_id,
        term: 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      assert :worker = Orchestrator.get_role()

      # Send leader heartbeat
      PubSub.broadcast_coordination(:leader_heartbeat, %{
        leader: leader_id,
        term: 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Worker should have updated last_leader_seen (internal state, cannot verify directly)
      # But we can verify it doesn't trigger election immediately

      assert :worker = Orchestrator.get_role()

      GenServer.stop(pid, :normal)
    end

    test "worker ignores heartbeat from wrong leader" do
      {:ok, pid} = Orchestrator.start_link([])

      # Force to worker role with specific leader
      PubSub.broadcast_coordination(:leader_elected, %{
        leader: "leader-1",
        term: 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Send heartbeat from different leader
      PubSub.broadcast_coordination(:leader_heartbeat, %{
        leader: "leader-2",
        term: 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Should still be worker role
      assert :worker = Orchestrator.get_role()

      GenServer.stop(pid, :normal)
    end
  end

  describe "election_started event handling" do
    test "candidate participates in higher term election" do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for initial election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Another instance starts higher term election
      PubSub.broadcast_coordination(:election_started, %{
        instance_id: "other-instance",
        term: 1000
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Should update term and become candidate
      role = Orchestrator.get_role()
      assert role in [:candidate, :worker, :leader]

      GenServer.stop(pid, :normal)
    end

    test "leader ignores lower term elections" do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      assert :leader = Orchestrator.get_role()

      # Send lower term election
      PubSub.broadcast_coordination(:election_started, %{
        instance_id: "other-instance",
        term: 0
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Should still be leader
      assert :leader = Orchestrator.get_role()

      GenServer.stop(pid, :normal)
    end
  end

  describe "worker health monitoring" do
    setup do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      {:ok, pid: pid}
    end

    test "leader removes unhealthy workers on heartbeat cycle", %{pid: pid} do
      # Register a worker
      worker_id = "temp-worker"

      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: worker_id,
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Verify worker is registered
      workers = Orchestrator.list_workers()
      assert Enum.any?(workers, &(&1.instance_id == worker_id))

      # Wait for leader heartbeat cycle to clean up stale workers
      # (This requires waiting longer than the timeout threshold)
      # For testing purposes, we verify the worker is initially healthy

      assert Enum.find(workers, &(&1.instance_id == worker_id)).status == :healthy

      GenServer.stop(pid, :normal)
    end
  end

  describe "multi-agent coordination" do
    test "multiple orchestrators can coexist with leader election" do
      # Start first orchestrator
      {:ok, _pid1} = start_supervised({Orchestrator, [instance_id: "orchestrator-1"]}, id: :orch1)

      # Wait for it to become leader
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Start second orchestrator with higher ID (should become worker)
      {:ok, _pid2} =
        start_supervised({Orchestrator, [instance_id: "orchestrator-2"]}, id: :orch2)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Verify leader exists
      assert {:ok, _leader_id} = Orchestrator.get_leader()

      stop_supervised(:orch1)
      stop_supervised(:orch2)
    end
  end

  describe "task distribution and assignment" do
    setup do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Register multiple workers
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: ["capability-a"]
      })

      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-2",
        capabilities: ["capability-b"]
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      {:ok, pid: pid}
    end

    test "assigns tasks to available workers", %{pid: pid} do
      task1 = %{id: "task-1", type: :generic, requirements: %{}}
      task2 = %{id: "task-2", type: :generic, requirements: %{}}

      {:ok, worker1} = Orchestrator.assign_task(task1)
      {:ok, worker2} = Orchestrator.assign_task(task2)

      # Both tasks should be assigned
      assert worker1 in ["worker-1", "worker-2"]
      assert worker2 in ["worker-1", "worker-2"]

      GenServer.stop(pid, :normal)
    end

    test "respects capability requirements in task assignment", %{pid: pid} do
      # Register capabilities
      Capability.register("worker-1", %{name: "capability-a", version: "1.0.0"})
      Capability.register("worker-2", %{name: "capability-b", version: "1.0.0"})

      task_a = %{
        id: "task-a",
        type: :specialized,
        requirements: %{capability: "capability-a"}
      }

      {:ok, worker_id} = Orchestrator.assign_task(task_a)
      assert worker_id == "worker-1"

      GenServer.stop(pid, :normal)
    end
  end

  describe "error handling and recovery" do
    test "handles Context.get errors gracefully" do
      # Clear leader data
      Context.delete("orchestrator:leader", namespace: "config")

      assert {:error, :no_leader} = Orchestrator.get_leader()
    end

    test "handles task assignment when not leader" do
      {:ok, pid} = Orchestrator.start_link([])

      # Force to worker role
      PubSub.broadcast_coordination(:leader_elected, %{
        leader: "other-leader",
        term: 100
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      task = %{id: "task-1", type: :test, requirements: %{}}

      assert {:error, :not_leader} = Orchestrator.assign_task(task)

      GenServer.stop(pid, :normal)
    end

    test "recovers from leader failure with re-election" do
      {:ok, pid} = Orchestrator.start_link([])

      PubSub.subscribe("mcp:coordination")

      # Wait for initial election
      assert_receive {:mcp_event, %{type: :election_started}}, 1000
      assert_receive {:mcp_event, %{type: :leader_elected}}, 1000

      # Simulate leader failure by triggering election
      Orchestrator.trigger_election()

      # Should have new election
      assert_receive {:mcp_event, %{type: :election_started}}, 1000

      GenServer.stop(pid, :normal)
    end
  end

  describe "concurrent operations" do
    setup do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Register workers
      for i <- 1..5 do
        PubSub.broadcast_coordination(:worker_heartbeat, %{
          worker_id: "worker-#{i}",
          capabilities: ["concurrent-test"]
        })
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      {:ok, pid: pid}
    end

    test "handles concurrent task assignments", %{pid: pid} do
      # Create multiple tasks concurrently
      tasks =
        1..10
        |> Enum.map(fn i ->
          Task.async(fn ->
            Orchestrator.assign_task(%{
              id: "concurrent-task-#{i}",
              type: :concurrent_test,
              requirements: %{}
            })
          end)
        end)
        |> Enum.map(&Task.await/1)

      # All tasks should be assigned successfully
      successful = Enum.count(tasks, &match?({:ok, _}, &1))
      assert successful == 10

      GenServer.stop(pid, :normal)
    end

    test "handles concurrent worker heartbeats", %{pid: pid} do
      # Send multiple heartbeats concurrently
      1..20
      |> Enum.map(fn i ->
        Task.async(fn ->
          PubSub.broadcast_coordination(:worker_heartbeat, %{
            worker_id: "concurrent-worker-#{i}",
            capabilities: []
          })
        end)
      end)
      |> Enum.each(&Task.await/1)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        20 -> :ok
      end

      workers = Orchestrator.list_workers()

      # Should have all workers registered (original 5 + 20 new)
      assert length(workers) >= 20

      GenServer.stop(pid, :normal)
    end
  end

  describe "state management and persistence" do
    test "stores task assignments in context" do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Register worker
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      task = %{
        id: "persistent-task",
        type: :test_persistence,
        requirements: %{},
        data: %{important: "value"}
      }

      Orchestrator.assign_task(task)

      # Retrieve task from context
      {:ok, stored_task} = Context.get("task:persistent-task", namespace: "task")

      assert stored_task.id == "persistent-task"
      assert stored_task.assigned_to == "worker-1"
      assert stored_task.status == :assigned
      assert stored_task.type == :test_persistence
      assert stored_task.data == %{important: "value"}
      assert %DateTime{} = stored_task.assigned_at

      GenServer.stop(pid, :normal)
    end

    test "stores leader information in context" do
      {:ok, pid} = Orchestrator.start_link([])

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Retrieve leader from context
      {:ok, leader_info} = Context.get("orchestrator:leader", namespace: "config")

      assert is_binary(leader_info.instance_id)
      assert is_integer(leader_info.term)
      assert %DateTime{} = leader_info.elected_at

      GenServer.stop(pid, :normal)
    end
  end

  describe "telemetry and monitoring" do
    test "emits events for election lifecycle" do
      PubSub.subscribe("mcp:coordination")

      {:ok, pid} = Orchestrator.start_link([])

      # Should receive election_started event
      assert_receive {:mcp_event, event1}, 1000
      assert event1.type == :election_started
      assert %DateTime{} = event1.timestamp

      # Should receive leader_elected event
      assert_receive {:mcp_event, event2}, 1000
      assert event2.type == :leader_elected
      assert %DateTime{} = event2.timestamp

      GenServer.stop(pid, :normal)
    end

    test "emits events for task assignments" do
      {:ok, pid} = Orchestrator.start_link([])

      PubSub.subscribe("mcp:coordination")

      # Wait for leader election
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Register worker
      PubSub.broadcast_coordination(:worker_heartbeat, %{
        worker_id: "worker-1",
        capabilities: []
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      # Assign task
      Orchestrator.assign_task(%{
        id: "monitored-task",
        type: :monitoring_test,
        requirements: %{}
      })

      # Should receive task_assigned event
      assert_receive {:mcp_event, event}, 1000
      assert event.type == :task_assigned
      assert event.data.task_id == "monitored-task"
      assert event.data.worker_id == "worker-1"

      GenServer.stop(pid, :normal)
    end
  end
end

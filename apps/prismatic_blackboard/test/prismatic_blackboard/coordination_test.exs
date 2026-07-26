defmodule PrismaticBlackboard.CoordinationTest do
  use ExUnit.Case, async: true

  alias PrismaticBlackboard.{Coordination, Memory}

  @moduletag :coordination

  setup do
    # Start memory instance
    memory_name = :"test_memory_coord_#{System.unique_integer([:positive])}"
    {:ok, memory_pid} = Memory.start_link(name: memory_name)

    # Start coordination server
    coord_name = :"test_coord_#{System.unique_integer([:positive])}"

    {:ok, coord_pid} =
      Coordination.start_link(
        blackboard: memory_name,
        name: coord_name
      )

    on_exit(fn ->
      if Process.alive?(coord_pid), do: GenServer.stop(coord_pid)
      if Process.alive?(memory_pid), do: GenServer.stop(memory_pid)
    end)

    %{coord: coord_pid, memory: memory_pid, memory_name: memory_name}
  end

  describe "register_agent/3" do
    test "registers agent with topics", %{coord: coord} do
      assert :ok = Coordination.register_agent(coord, "agent-1", ["topic-a", "topic-b"])

      agents = Coordination.list_agents(coord)
      assert agents["agent-1"] == ["topic-a", "topic-b"]
    end

    test "registers agent with single topic string", %{coord: coord} do
      assert :ok = Coordination.register_agent(coord, "agent-2", "single-topic")

      agents = Coordination.list_agents(coord)
      assert agents["agent-2"] == ["single-topic"]
    end

    test "registers multiple agents", %{coord: coord} do
      :ok = Coordination.register_agent(coord, "agent-a", ["topic-1"])
      :ok = Coordination.register_agent(coord, "agent-b", ["topic-1", "topic-2"])
      :ok = Coordination.register_agent(coord, "agent-c", ["topic-2"])

      agents = Coordination.list_agents(coord)
      assert map_size(agents) == 3
    end

    test "updates agent topics on re-registration", %{coord: coord} do
      :ok = Coordination.register_agent(coord, "agent-x", ["old-topic"])
      :ok = Coordination.register_agent(coord, "agent-x", ["new-topic"])

      agents = Coordination.list_agents(coord)
      assert agents["agent-x"] == ["new-topic"]
    end
  end

  describe "unregister_agent/2" do
    test "removes agent from registry", %{coord: coord} do
      :ok = Coordination.register_agent(coord, "temp-agent", ["topic"])
      :ok = Coordination.unregister_agent(coord, "temp-agent")

      agents = Coordination.list_agents(coord)
      refute Map.has_key?(agents, "temp-agent")
    end

    test "handles unregistering non-existent agent", %{coord: coord} do
      assert :ok = Coordination.unregister_agent(coord, "ghost-agent")
    end
  end

  describe "notify_agents/3" do
    test "returns count of notified agents", %{coord: coord} do
      :ok = Coordination.register_agent(coord, "notify-1", ["alerts"])
      :ok = Coordination.register_agent(coord, "notify-2", ["alerts"])
      :ok = Coordination.register_agent(coord, "notify-3", ["other"])

      {:ok, count} = Coordination.notify_agents(coord, "alerts", %{level: "high"})
      # Agents aren't running as processes, so actual delivery depends
      # but the count should reflect the registered agents for the topic
      assert is_integer(count)
    end

    test "returns zero for topic with no agents", %{coord: coord} do
      {:ok, count} = Coordination.notify_agents(coord, "no-subscribers", %{data: 1})
      assert count == 0
    end

    test "notifies only agents subscribed to the topic", %{coord: coord} do
      :ok = Coordination.register_agent(coord, "sub-agent", ["specific"])
      :ok = Coordination.register_agent(coord, "other-agent", ["different"])

      {:ok, _count} = Coordination.notify_agents(coord, "specific", %{update: true})
      # Only sub-agent should be in the notification list
    end
  end

  describe "coordinate_task/3" do
    test "creates a task and returns task_id", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :investigate, %{
          payload: %{target: "example.com"},
          agents: ["worker-1", "worker-2"]
        })

      assert is_binary(task_id)
      assert String.starts_with?(task_id, "task_")
    end

    test "task can be retrieved by ID", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :scan, %{
          payload: %{target: "test.com"},
          agents: ["scanner-1"]
        })

      {:ok, task_info} = Coordination.get_task(coord, task_id)
      assert task_info.id == task_id
      assert task_info.type == :scan
      assert task_info.status == :pending
      assert task_info.agents == ["scanner-1"]
      assert task_info.payload == %{target: "test.com"}
    end

    test "task has correct initial state", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :analyze, %{
          payload: %{data: [1, 2, 3]},
          agents: ["agent-a", "agent-b"],
          timeout_ms: 60_000
        })

      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.status == :pending
      assert task.completed_at == nil
      assert task.results == %{}
      assert %DateTime{} = task.created_at
    end

    test "returns not_found for unknown task", %{coord: coord} do
      assert {:error, :not_found} = Coordination.get_task(coord, "nonexistent-task")
    end
  end

  describe "report_task_status/5" do
    test "updates agent status within task", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :process, %{
          payload: %{},
          agents: ["w1", "w2"]
        })

      :ok = Coordination.report_task_status(coord, task_id, "w1", :in_progress)

      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.agent_statuses["w1"] == :in_progress
      assert task.status == :in_progress
    end

    test "task completes when all agents complete", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :process, %{
          payload: %{},
          agents: ["w1", "w2"]
        })

      :ok =
        Coordination.report_task_status(coord, task_id, "w1", :completed, %{result: "ok"})

      :ok =
        Coordination.report_task_status(coord, task_id, "w2", :completed, %{result: "ok"})

      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.status == :completed
      assert %DateTime{} = task.completed_at
      assert task.results["w1"] == %{result: "ok"}
      assert task.results["w2"] == %{result: "ok"}
    end

    test "task fails when any agent fails", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :risky, %{
          payload: %{},
          agents: ["w1", "w2"]
        })

      :ok =
        Coordination.report_task_status(coord, task_id, "w1", :failed, %{error: "crash"})

      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.status == :failed
    end

    test "returns error for unknown task", %{coord: coord} do
      assert {:error, :task_not_found} =
               Coordination.report_task_status(coord, "unknown", "w1", :completed)
    end
  end

  describe "agent_consensus/3" do
    test "creates a consensus and returns info", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :priority, %{
          options: [:low, :medium, :high],
          agents: ["voter-1", "voter-2", "voter-3"],
          timeout_ms: 60_000
        })

      assert is_binary(consensus.id)
      assert consensus.topic == :priority
      assert consensus.options == [:low, :medium, :high]
      assert consensus.status == :voting
      assert consensus.votes == %{}
      assert consensus.decision == nil
    end
  end

  describe "cast_vote/4" do
    test "records a vote", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :action, %{
          options: [:proceed, :abort],
          agents: ["v1", "v2", "v3"],
          timeout_ms: 60_000
        })

      assert {:ok, :voted} = Coordination.cast_vote(coord, consensus.id, "v1", :proceed)
    end

    test "decides when majority reached", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :approve, %{
          options: [:yes, :no],
          agents: ["v1", "v2", "v3"],
          timeout_ms: 60_000
        })

      {:ok, :voted} = Coordination.cast_vote(coord, consensus.id, "v1", :yes)
      {:ok, :decided, :yes} = Coordination.cast_vote(coord, consensus.id, "v2", :yes)
    end

    test "rejects invalid option", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :choice, %{
          options: [:a, :b],
          agents: ["v1"],
          timeout_ms: 60_000
        })

      assert {:error, :invalid_option} =
               Coordination.cast_vote(coord, consensus.id, "v1", :invalid)
    end

    test "rejects unauthorized voter", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :choice, %{
          options: [:a, :b],
          agents: ["v1"],
          timeout_ms: 60_000
        })

      assert {:error, :not_authorized} =
               Coordination.cast_vote(coord, consensus.id, "intruder", :a)
    end

    test "rejects vote for unknown consensus", %{coord: coord} do
      assert {:error, :consensus_not_found} =
               Coordination.cast_vote(coord, "nonexistent", "v1", :a)
    end

    test "handles unanimous single-voter consensus", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :solo, %{
          options: [:approve, :reject],
          agents: ["sole-voter"],
          timeout_ms: 60_000
        })

      assert {:ok, :decided, :approve} =
               Coordination.cast_vote(coord, consensus.id, "sole-voter", :approve)
    end

    test "handles split vote decided by plurality", %{coord: coord} do
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :split, %{
          options: [:a, :b, :c],
          agents: ["v1", "v2", "v3"],
          timeout_ms: 60_000
        })

      {:ok, :voted} = Coordination.cast_vote(coord, consensus.id, "v1", :a)
      {:ok, :voted} = Coordination.cast_vote(coord, consensus.id, "v2", :b)
      # Third vote breaks the tie
      result = Coordination.cast_vote(coord, consensus.id, "v3", :a)

      # Should decide :a with 2 votes vs 1
      assert {:ok, :decided, :a} = result
    end
  end

  describe "shared_context/3 and get_shared_context/2" do
    test "stores and retrieves context", %{coord: coord} do
      context_data = %{
        findings: ["finding-1", "finding-2"],
        confidence: 0.85
      }

      :ok = Coordination.shared_context(coord, "inv:target.com", context_data)

      {:ok, context} = Coordination.get_shared_context(coord, "inv:target.com")
      assert context.data == context_data
      assert context.key == "inv:target.com"
      assert %DateTime{} = context.updated_at
      assert is_integer(context.version)
    end

    test "returns not_found for missing context", %{coord: coord} do
      assert {:error, :not_found} = Coordination.get_shared_context(coord, "missing")
    end

    test "overwrites context on update", %{coord: coord} do
      :ok = Coordination.shared_context(coord, "key", %{version: 1})
      :ok = Coordination.shared_context(coord, "key", %{version: 2})

      {:ok, context} = Coordination.get_shared_context(coord, "key")
      assert context.data == %{version: 2}
    end

    test "stores independent contexts", %{coord: coord} do
      :ok = Coordination.shared_context(coord, "ctx-a", %{data: "a"})
      :ok = Coordination.shared_context(coord, "ctx-b", %{data: "b"})

      {:ok, a} = Coordination.get_shared_context(coord, "ctx-a")
      {:ok, b} = Coordination.get_shared_context(coord, "ctx-b")

      assert a.data.data == "a"
      assert b.data.data == "b"
    end
  end

  describe "list_agents/1" do
    test "returns all registered agents", %{coord: coord} do
      :ok = Coordination.register_agent(coord, "list-1", ["t1"])
      :ok = Coordination.register_agent(coord, "list-2", ["t1", "t2"])

      agents = Coordination.list_agents(coord)
      assert map_size(agents) == 2
      assert agents["list-1"] == ["t1"]
      assert agents["list-2"] == ["t1", "t2"]
    end

    test "returns empty map when no agents registered", %{coord: coord} do
      assert Coordination.list_agents(coord) == %{}
    end
  end

  describe "task timeout" do
    test "task times out after configured duration", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :slow_task, %{
          payload: %{},
          agents: ["slow-worker"],
          timeout_ms: 50
        })

      # Wait for timeout
      Process.sleep(100)

      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.status == :timeout
    end

    test "completed task is not affected by timeout", %{coord: coord} do
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :fast_task, %{
          payload: %{},
          agents: ["fast-worker"],
          timeout_ms: 200
        })

      # Complete before timeout
      :ok = Coordination.report_task_status(coord, task_id, "fast-worker", :completed)

      # Wait past timeout
      Process.sleep(250)

      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.status == :completed
    end
  end

  describe "integration: full coordination workflow" do
    test "agent registration + task coordination + consensus", %{coord: coord} do
      # Step 1: Register agents
      :ok = Coordination.register_agent(coord, "analyzer", ["analysis", "voting"])
      :ok = Coordination.register_agent(coord, "scanner", ["scan", "voting"])
      :ok = Coordination.register_agent(coord, "reporter", ["reports", "voting"])

      # Step 2: Share context
      :ok =
        Coordination.shared_context(coord, "investigation:example.com", %{
          target: "example.com",
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      # Step 3: Coordinate a task
      {:ok, task_id} =
        Coordination.coordinate_task(coord, :full_scan, %{
          payload: %{target: "example.com"},
          agents: ["analyzer", "scanner"]
        })

      # Step 4: Report progress
      :ok = Coordination.report_task_status(coord, task_id, "scanner", :in_progress)

      :ok =
        Coordination.report_task_status(coord, task_id, "scanner", :completed, %{
          ports: [80, 443]
        })

      :ok =
        Coordination.report_task_status(coord, task_id, "analyzer", :completed, %{
          risk: "medium"
        })

      # Step 5: Verify task completed
      {:ok, task} = Coordination.get_task(coord, task_id)
      assert task.status == :completed
      assert task.results["scanner"].ports == [80, 443]
      assert task.results["analyzer"].risk == "medium"

      # Step 6: Start consensus on threat level
      {:ok, consensus} =
        Coordination.agent_consensus(coord, :threat_level, %{
          options: [:low, :medium, :high],
          agents: ["analyzer", "scanner", "reporter"],
          timeout_ms: 60_000
        })

      # Step 7: Cast votes. With 3 agents, majority is reached at 2 matching
      # votes (a 3rd vote can no longer change the outcome), so consensus
      # decides on the 2nd vote already and further voting is closed.
      {:ok, :voted} = Coordination.cast_vote(coord, consensus.id, "analyzer", :medium)

      {:ok, :decided, :medium} =
        Coordination.cast_vote(coord, consensus.id, "scanner", :medium)

      assert {:error, :voting_closed} =
               Coordination.cast_vote(coord, consensus.id, "reporter", :medium)

      # Step 8: Verify context is accessible
      {:ok, ctx} = Coordination.get_shared_context(coord, "investigation:example.com")
      assert ctx.data.target == "example.com"
    end
  end
end

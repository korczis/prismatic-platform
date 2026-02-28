defmodule PrismaticAgents.Coordination.OrchestratorIntegrationTest do
  use ExUnit.Case, async: false
  alias PrismaticAgents.Coordination.Orchestrator
  alias PrismaticAgents.Registry
  alias PrismaticAgents.Runtime.Agent

  @moduletag :integration

  setup_all do
    # Start Orchestrator if not already running
    case GenServer.whereis(Orchestrator) do
      nil -> {:ok, _} = Orchestrator.start_link()
      _pid -> :ok
    end

    :ok
  end

  describe "Agent Discovery Integration (PLAT-2009)" do
    setup do
      # Start test agents with different capabilities
      test_agents = [
        %{
          id: "test_qa_specialist",
          type: "quality_assurance",
          capabilities: ["qa_review", "testing", "code_quality"]
        },
        %{
          id: "test_elixir_expert",
          type: "language_specialist",
          capabilities: ["elixir_core", "functional_programming"]
        },
        %{
          id: "test_security_analyst",
          type: "security",
          capabilities: ["security_audit", "vulnerability_analysis"]
        }
      ]

      started_agents =
        Enum.map(test_agents, fn spec ->
          {:ok, pid} = Agent.start_link(spec)
          {spec.id, pid}
        end)

      on_exit(fn ->
        Enum.each(started_agents, fn {agent_id, pid} ->
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end

          Registry.unregister_agent(agent_id)
        end)
      end)

      {:ok, agents: started_agents}
    end

    test "discovers agents by capability" do
      # Request agents with specific capabilities
      {:ok, results} =
        Orchestrator.coordinate([:qa_review, :elixir_core], %{
          task: :code_review,
          strategy: :parallel,
          timeout: :timer.seconds(10)
        })

      # Should discover 2 agents (qa_specialist and elixir_expert)
      assert length(results) == 2
    end

    test "discovers agents by partial capability match" do
      {:ok, results} =
        Orchestrator.coordinate([:security], %{
          task: :security_scan,
          strategy: :parallel,
          timeout: :timer.seconds(10)
        })

      # Should discover security_analyst
      assert length(results) == 1
    end

    test "returns empty results when no agents match" do
      {:ok, results} =
        Orchestrator.coordinate([:nonexistent_capability], %{
          task: :impossible_task,
          strategy: :parallel,
          timeout: :timer.seconds(10)
        })

      assert results == []
    end
  end

  describe "Agent Execution Integration (PLAT-2009)" do
    setup do
      # Create test agent with execute callback
      defmodule TestExecutableAgent do
        use GenServer
        @behaviour PrismaticAgents.Coordination.AgentBehaviour

        def start_link(spec) do
          GenServer.start_link(__MODULE__, spec, name: Registry.via_tuple(spec.id))
        end

        @impl true
        def init(spec) do
          Registry.register_agent(self(), spec)
          {:ok, spec}
        end

        @impl true
        def capabilities do
          ["test_execution"]
        end

        @impl true
        def execute(task, _context) do
          {:ok, %{task_type: task.type, executed: true}}
        end

        @impl true
        def handle_call({:execute_task, task}, _from, state) do
          result = execute(task, %{})
          {:reply, result, state}
        end
      end

      spec = %{
        id: "executable_test_agent",
        type: "test",
        capabilities: ["test_execution", "integration_testing"]
      }

      {:ok, pid} = TestExecutableAgent.start_link(spec)

      on_exit(fn ->
        if Process.alive?(pid) do
          GenServer.stop(pid)
        end

        Registry.unregister_agent(spec.id)
      end)

      {:ok, agent_pid: pid, spec: spec}
    end

    test "executes task on discovered agent", %{spec: spec} do
      {:ok, results} =
        Orchestrator.coordinate([:test_execution], %{
          task: :test_task,
          strategy: :parallel,
          timeout: :timer.seconds(10)
        })

      assert length(results) == 1

      # Results can be either {:ok, result} or result directly
      result =
        case List.first(results) do
          {:ok, r} -> r
          r -> r
        end

      assert result.agent_id == spec.id
      assert result.status == :success
      assert result.result.executed == true
    end

    test "handles agent execution errors gracefully" do
      # Create agent that throws errors
      defmodule FailingAgent do
        use GenServer
        @behaviour PrismaticAgents.Coordination.AgentBehaviour

        def start_link(spec) do
          GenServer.start_link(__MODULE__, spec, name: Registry.via_tuple(spec.id))
        end

        @impl true
        def init(spec) do
          Registry.register_agent(self(), spec)
          {:ok, spec}
        end

        @impl true
        def capabilities, do: ["failing"]

        @impl true
        def execute(_task, _context), do: {:error, :intentional_failure}

        @impl true
        def handle_call({:execute_task, _task}, _from, state) do
          {:reply, {:error, :intentional_failure}, state}
        end
      end

      spec = %{id: "failing_agent", type: "test", capabilities: ["failing"]}
      {:ok, pid} = FailingAgent.start_link(spec)

      {:ok, results} =
        Orchestrator.coordinate([:failing], %{
          task: :test,
          strategy: :parallel,
          timeout: :timer.seconds(10)
        })

      assert length(results) == 1

      # Result can be either {:error, result} or result directly
      result =
        case List.first(results) do
          {:error, r} -> r
          r -> r
        end

      assert result.status == :failed

      GenServer.stop(pid)
      Registry.unregister_agent(spec.id)
    end
  end

  describe "Coordination Strategies" do
    setup do
      # Create multiple test agents
      agents =
        for i <- 1..3 do
          spec = %{
            id: "strategy_agent_#{i}",
            type: "test",
            capabilities: ["strategy_test"]
          }

          {:ok, pid} =
            Agent.start_link(%{
              id: spec.id,
              type: spec.type,
              capabilities: spec.capabilities
            })

          {spec.id, pid}
        end

      on_exit(fn ->
        Enum.each(agents, fn {agent_id, pid} ->
          if Process.alive?(pid) do
            GenServer.stop(pid)
          end

          Registry.unregister_agent(agent_id)
        end)
      end)

      {:ok, agents: agents}
    end

    test "parallel strategy executes all agents concurrently" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, results} =
        Orchestrator.execute(%{
          agents: [:strategy_test],
          strategy: :parallel,
          task: :test,
          priority: :normal,
          timeout: :timer.seconds(10)
        })

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete quickly (not sequential)
      assert duration < 5000
      # Should return results from all discovered agents
      assert is_list(results)
    end
  end
end

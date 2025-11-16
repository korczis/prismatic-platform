# Agent Coordination & Orchestration Performance Benchmark
#
# Benchmarks the agent coordination infrastructure:
# - Agent registry operations
# - Workflow orchestration
# - Task distribution and execution
# - Agent-to-agent communication
# - Load balancing
#
# Run with: mix run benchmarks/agents/agent_coordination_benchmark.exs
#
# Performance Targets:
# - Agent registration: <1ms
# - Task enqueue: <2ms
# - Agent selection: <5ms
# - Workflow submission: <10ms
# - Task execution overhead: <20ms

Code.require_file("../helpers/data_generator.ex", __DIR__)

alias Benchmarks.Helpers.DataGenerator

# Benchmark configuration
config = %{
  time: 10,
  memory_time: 2,
  warmup: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: "benchmarks/results/agent_coordination.html"}
  ],
  print: %{
    benchmarking: true,
    configuration: true,
    fast_warning: false
  }
}

IO.puts("""
╔════════════════════════════════════════════════════════════════════════════╗
║                                                                            ║
║  AGENT COORDINATION & ORCHESTRATION BENCHMARK                              ║
║  Multi-Agent System Performance Testing                                    ║
║                                                                            ║
╚════════════════════════════════════════════════════════════════════════════╝
""")

# Generate test data
test_task = %{
  id: DataGenerator.generate_uuid(),
  action: :analyze,
  params: %{
    target: "benchmark_target",
    depth: :shallow
  },
  priority: :normal
}

test_workflow = %{
  id: DataGenerator.generate_uuid(),
  name: "benchmark_workflow",
  tasks: Enum.map(1..5, fn i ->
    %{
      id: "task_#{i}",
      action: :process,
      params: %{step: i}
    }
  end)
}

# Helper to safely run operations
safe_run = fn fun ->
  try do
    fun.()
  rescue
    error ->
      IO.puts("⚠️  Operation failed: #{inspect(error)}")
      {:error, error}
  end
end

# Ensure agents system is started
safe_run.(fn ->
  Application.ensure_all_started(:prismatic_agents)
end)

Benchee.run(
  %{
    # ===== AGENT REGISTRY OPERATIONS =====
    "[Registry] Register Agent - Standard" => fn ->
      safe_run.(fn ->
        agent_id = "bench_agent_#{:rand.uniform(10000)}"

        Prismatic.Agents.Registry.register_agent(%{
          id: agent_id,
          type: :osint,
          capabilities: [:search, :analyze],
          status: :ready
        })
      end)
    end,
    "[Registry] Register Agent - with Metadata" => fn ->
      safe_run.(fn ->
        agent_id = "bench_agent_#{:rand.uniform(10000)}"

        Prismatic.Agents.Registry.register_agent(%{
          id: agent_id,
          type: :osint,
          capabilities: [:search, :analyze, :correlate],
          status: :ready,
          metadata: %{
            version: "1.0.0",
            max_concurrent_tasks: 10,
            specialization: "linkedin"
          }
        })
      end)
    end,
    "[Registry] Lookup Agent by ID" => fn ->
      agent_id = "bench_lookup_agent"

      Prismatic.Agents.Registry.register_agent(%{
        id: agent_id,
        type: :osint,
        capabilities: [:search]
      })

      safe_run.(fn ->
        Prismatic.Agents.Registry.lookup(agent_id)
      end)
    end,
    "[Registry] List Agents - All" => fn ->
      # Pre-register 10 agents
      Enum.each(1..10, fn i ->
        Prismatic.Agents.Registry.register_agent(%{
          id: "list_agent_#{i}",
          type: :osint,
          capabilities: [:search]
        })
      end)

      safe_run.(fn ->
        Prismatic.Agents.Registry.list_agents()
      end)
    end,
    "[Registry] List Agents - Filtered by Capability" => fn ->
      safe_run.(fn ->
        Prismatic.Agents.Registry.list_agents(capability: :search)
      end)
    end,
    "[Registry] Deregister Agent" => fn ->
      agent_id = "bench_deregister_#{:rand.uniform(10000)}"

      Prismatic.Agents.Registry.register_agent(%{
        id: agent_id,
        type: :osint,
        capabilities: [:search]
      })

      safe_run.(fn ->
        Prismatic.Agents.Registry.deregister_agent(agent_id)
      end)
    end,

    # ===== TASK QUEUE OPERATIONS =====
    "[TaskQueue] Enqueue - Single Task" => fn ->
      safe_run.(fn ->
        Prismatic.AgentCoordination.TaskQueue.enqueue(test_task)
      end)
    end,
    "[TaskQueue] Enqueue - Priority Task" => fn ->
      safe_run.(fn ->
        task = Map.put(test_task, :priority, :high)
        Prismatic.AgentCoordination.TaskQueue.enqueue(task)
      end)
    end,
    "[TaskQueue] Dequeue - Next Task" => fn ->
      # Pre-enqueue a task
      Prismatic.AgentCoordination.TaskQueue.enqueue(test_task)

      safe_run.(fn ->
        Prismatic.AgentCoordination.TaskQueue.dequeue()
      end)
    end,
    "[TaskQueue] Batch Enqueue - 10 Tasks" => fn ->
      safe_run.(fn ->
        tasks = Enum.map(1..10, fn i ->
          Map.put(test_task, :id, "batch_task_#{i}")
        end)

        Prismatic.AgentCoordination.TaskQueue.batch_enqueue(tasks)
      end)
    end,

    # ===== LOAD BALANCER OPERATIONS =====
    "[LoadBalancer] Select Agent - for Task" => fn ->
      # Pre-register agents
      Enum.each(1..5, fn i ->
        Prismatic.Agents.Registry.register_agent(%{
          id: "lb_agent_#{i}",
          type: :osint,
          capabilities: [:search, :analyze],
          status: :ready
        })
      end)

      safe_run.(fn ->
        Prismatic.AgentCoordination.LoadBalancer.select_agent_for_task(test_task)
      end)
    end,
    "[LoadBalancer] Select Agent - Round Robin" => fn ->
      safe_run.(fn ->
        Prismatic.AgentCoordination.LoadBalancer.select_agent(
          strategy: :round_robin,
          capability: :search
        )
      end)
    end,
    "[LoadBalancer] Select Agent - Least Loaded" => fn ->
      safe_run.(fn ->
        Prismatic.AgentCoordination.LoadBalancer.select_agent(
          strategy: :least_loaded,
          capability: :analyze
        )
      end)
    end,

    # ===== WORKFLOW ORCHESTRATION =====
    "[Workflow] Submit - Simple Workflow (5 tasks)" => fn ->
      safe_run.(fn ->
        Prismatic.AgentCoordination.Orchestrator.submit_workflow(test_workflow)
      end)
    end,
    "[Workflow] Submit - Complex Workflow (20 tasks)" => fn ->
      safe_run.(fn ->
        complex_workflow =
          Map.put(
            test_workflow,
            :tasks,
            Enum.map(1..20, fn i ->
              %{id: "complex_task_#{i}", action: :process, params: %{step: i}}
            end)
          )

        Prismatic.AgentCoordination.Orchestrator.submit_workflow(complex_workflow)
      end)
    end,
    "[Workflow] Query Status - Workflow" => fn ->
      # Pre-submit workflow
      {:ok, workflow} = Prismatic.AgentCoordination.Orchestrator.submit_workflow(test_workflow)

      safe_run.(fn ->
        Prismatic.AgentCoordination.Orchestrator.get_workflow_status(workflow.id)
      end)
    end,
    "[Workflow] List Active Workflows" => fn ->
      # Pre-submit 5 workflows
      Enum.each(1..5, fn _ ->
        Prismatic.AgentCoordination.Orchestrator.submit_workflow(test_workflow)
      end)

      safe_run.(fn ->
        Prismatic.AgentCoordination.Orchestrator.list_active_workflows()
      end)
    end,

    # ===== AGENT COMMUNICATION =====
    "[Communication] Send Message - Agent to Agent" => fn ->
      safe_run.(fn ->
        Prismatic.Agents.Communication.send_message(
          from: "agent_a",
          to: "agent_b",
          type: :task_result,
          payload: %{result: "benchmark"}
        )
      end)
    end,
    "[Communication] Broadcast - to All Agents" => fn ->
      safe_run.(fn ->
        Prismatic.Agents.Communication.broadcast(
          type: :system_announcement,
          payload: %{message: "benchmark"}
        )
      end)
    end,

    # ===== CONCURRENT OPERATIONS =====
    "[Concurrent] 10 Parallel Agent Registrations" => fn ->
      safe_run.(fn ->
        1..10
        |> Task.async_stream(
          fn i ->
            Prismatic.Agents.Registry.register_agent(%{
              id: "concurrent_agent_#{i}_#{:rand.uniform(1000)}",
              type: :osint,
              capabilities: [:search]
            })
          end,
          max_concurrency: 10
        )
        |> Enum.to_list()
      end)
    end,
    "[Concurrent] 50 Parallel Task Enqueues" => fn ->
      safe_run.(fn ->
        1..50
        |> Task.async_stream(
          fn i ->
            task = Map.put(test_task, :id, "concurrent_task_#{i}")
            Prismatic.AgentCoordination.TaskQueue.enqueue(task)
          end,
          max_concurrency: 10
        )
        |> Enum.to_list()
      end)
    end
  },
  config
)

IO.puts("""

╔════════════════════════════════════════════════════════════════════════════╗
║  AGENT COORDINATION BENCHMARK COMPLETE                                     ║
╚════════════════════════════════════════════════════════════════════════════╝

Results saved to: benchmarks/results/agent_coordination.html

PERFORMANCE TARGETS:
- Agent Registration:    <1ms
- Task Enqueue:          <2ms
- Agent Selection:       <5ms
- Workflow Submission:   <10ms
- Task Execution:        <20ms overhead

KEY METRICS:
- Throughput: Tasks/workflows per second
- Latency: P50, P95, P99 for all operations
- Scalability: Performance under concurrent load
- Fairness: Load distribution across agents

OPTIMIZATION OPPORTUNITIES:
- Use ETS for agent registry (low latency lookups)
- Implement task prioritization queue
- Cache agent capability matching
- Batch workflow task submissions
- Monitor agent health and load metrics
═════════════════════════════════════════════════════════════════════════════
""")

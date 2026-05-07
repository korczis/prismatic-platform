# =============================================================================
# Prismatic Agents Benchmark Suite
# =============================================================================
#
# Comprehensive Benchee benchmark suite for prismatic_agents app.
#
# 3NL (Three-Layer Neural Learning) Approach:
#   - L1 (Logic): Systematic coverage of all agent operations
#   - L2 (Neural): Pattern recognition across agent lifecycle
#   - L3 (Linguistic): Human-readable performance narratives
#
# Run with:
#   mix run apps/prismatic_agents/bench/agents_bench.exs
#
# =============================================================================

# Ensure the application is started
Application.ensure_all_started(:prismatic_agents)

# Give the supervision tree time to initialize
Process.sleep(500)

defmodule PrismaticAgents.Benchmark do
  @moduledoc """
  Comprehensive benchmark suite for PrismaticAgents.

  Contains 10+ test suites with 7-9 benchmarks each (70+ total).
  Follows 3NL approach for systematic coverage and pattern recognition.
  """

  alias PrismaticAgents.Capability
  alias PrismaticAgents.Coordination.{LoadBalancer, TaskRouter}
  alias PrismaticAgents.Telemetry.MetricsCollector
  alias PrismaticAgents.{Coordination, Health, Registry, Runtime, Telemetry}

  # ==========================================================================
  # Test Data Generators
  # ==========================================================================

  @doc """
  Generates a unique agent specification for benchmarking.
  """
  def generate_agent_spec(prefix \\ "bench") do
    id = "#{prefix}_agent_#{:erlang.unique_integer([:positive])}"
    %{
      id: id,
      type: Enum.random(["intelligence", "analysis", "operations", "security", "development"]),
      capabilities: Enum.take_random(
        ["osint", "data_analysis", "web_scraping", "code_review", "testing", "monitoring", "deployment"],
        Enum.random(2..5)
      ),
      config: %{
        max_concurrent_tasks: Enum.random(3..10),
        timeout: Enum.random([30_000, 60_000, 120_000])
      },
      metadata: %{
        description: "Benchmark agent #{id}",
        version: "1.0.0"
      }
    }
  end

  @doc """
  Generates a task specification for benchmarking.
  """
  def generate_task(requirements \\ []) do
    %{
      type: Enum.random(["analyze", "process", "investigate", "transform", "validate"]),
      requirements: if(requirements == [], do: Enum.take_random(["osint", "data_analysis", "testing"], 1), else: requirements),
      priority: Enum.random([:low, :normal, :high, :critical]),
      data: %{
        target: "example_#{:erlang.unique_integer([:positive])}.com",
        depth: Enum.random(1..5),
        options: %{include_metadata: true}
      }
    }
  end

  @doc """
  Generates a capability for benchmarking.
  """
  def generate_capability do
    %{
      domain: Enum.random([:osint, :analysis, :security, :development, :operations]),
      action: Enum.random([:investigate, :transform, :validate, :deploy, :monitor]),
      input_types: Enum.take_random([:email, :domain, :ip, :file, :url], Enum.random(1..3)),
      output_types: Enum.take_random([:report, :findings, :metrics, :alert], Enum.random(1..2)),
      confidence: :rand.uniform() * 0.5 + 0.5,
      complexity: Enum.random([:low, :medium, :high])
    }
  end

  # ==========================================================================
  # Suite 1: Agent Registration Performance
  # ==========================================================================

  @doc """
  Suite 1: Agent Registration Performance Benchmarks
  L1 (Logic): Tests registration, lookup, and unregistration operations
  """
  def suite_registration do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 1: Agent Registration Performance")
    IO.puts("L1 (Logic): Systematic coverage of registration operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Pre-generate agent specs (for potential future use in batch operations)
    _specs = Enum.map(1..100, fn _ -> generate_agent_spec("reg") end)

    Benchee.run(
      %{
        "prismatic_agents/Registry.register_agent/single" => fn ->
          spec = generate_agent_spec("reg_single")
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Registry.register_agent/batch_10" => fn ->
          pids = Enum.map(1..10, fn _ ->
            spec = generate_agent_spec("reg_batch")
            pid = spawn(fn -> Process.sleep(60_000) end)
            Registry.register_agent(pid, spec)
            pid
          end)
          Enum.each(pids, &Process.exit(&1, :kill))
        end,

        "prismatic_agents/Registry.unregister_agent/single" => fn ->
          spec = generate_agent_spec("unreg")
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Registry.unregister_agent(spec.id)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Registry.via_tuple/generation" => fn ->
          Registry.via_tuple("benchmark_agent_#{:rand.uniform(10000)}")
        end,

        "prismatic_agents/Registry.register_agent/full_metadata" => fn ->
          spec = generate_agent_spec("full_meta")
          |> Map.put(:metadata, %{
            description: "Full metadata agent",
            version: "2.0.0",
            author: "benchmark",
            tags: ["perf", "test", "benchmark"],
            config_hash: :crypto.hash(:sha256, :erlang.term_to_binary(%{})) |> Base.encode16()
          })
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Registry.register_agent/minimal_spec" => fn ->
          spec = %{
            id: "minimal_#{:erlang.unique_integer([:positive])}",
            type: "test",
            capabilities: ["basic"]
          }
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Registry.count_agents/all" => fn ->
          Registry.count_agents()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 2: Agent Lookup and Discovery
  # ==========================================================================

  @doc """
  Suite 2: Agent Lookup and Discovery Benchmarks
  L1 (Logic): Tests lookup, discovery, and filtering operations
  """
  def suite_lookup_discovery do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 2: Agent Lookup and Discovery")
    IO.puts("L1 (Logic): Systematic coverage of lookup operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Pre-register some agents for lookup tests
    registered_agents = Enum.map(1..20, fn i ->
      spec = %{
        id: "lookup_agent_#{i}",
        type: Enum.at(["intelligence", "analysis", "operations", "security"], rem(i, 4)),
        capabilities: [Enum.at(["osint", "data_analysis", "testing", "monitoring"], rem(i, 4))]
      }
      pid = spawn(fn -> Process.sleep(120_000) end)
      Registry.register_agent(pid, spec)
      {spec.id, pid, spec}
    end)

    agent_ids = Enum.map(registered_agents, fn {id, _, _} -> id end)

    Benchee.run(
      %{
        "prismatic_agents/Registry.lookup_agent/existing" => fn ->
          id = Enum.random(agent_ids)
          Registry.lookup_agent(id)
        end,

        "prismatic_agents/Registry.lookup_agent/nonexistent" => fn ->
          Registry.lookup_agent("nonexistent_agent_#{:rand.uniform(10000)}")
        end,

        "prismatic_agents/Registry.get_agent_metadata/by_id" => fn ->
          id = Enum.random(agent_ids)
          Registry.get_agent_metadata(id)
        end,

        "prismatic_agents/Registry.find_by_capability/single" => fn ->
          Registry.find_by_capability("osint")
        end,

        "prismatic_agents/Registry.find_by_type/single" => fn ->
          Registry.find_by_type("intelligence")
        end,

        "prismatic_agents/Registry.find_by_status/idle" => fn ->
          Registry.find_by_status(:idle)
        end,

        "prismatic_agents/Registry.list_all_agents/all" => fn ->
          Registry.list_all_agents()
        end,

        "prismatic_agents/Registry.list_agents/filtered" => fn ->
          Registry.list_agents(status: :idle, limit: 10)
        end,

        "prismatic_agents/Registry.get_statistics/all" => fn ->
          Registry.get_statistics()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )

    # Cleanup
    Enum.each(registered_agents, fn {id, pid, _} ->
      Registry.unregister_agent(id)
      Process.exit(pid, :kill)
    end)
  end

  # ==========================================================================
  # Suite 3: Capability Matching
  # ==========================================================================

  @doc """
  Suite 3: Capability Matching Benchmarks
  L2 (Neural): Pattern recognition in capability matching
  """
  def suite_capability_matching do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 3: Capability Matching")
    IO.puts("L2 (Neural): Pattern recognition in capability matching")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Pre-generate capabilities
    capabilities = Enum.map(1..50, fn _ ->
      {:ok, cap} = Capability.new(generate_capability())
      cap
    end)

    # Generate test tasks
    tasks = Enum.map(1..10, fn _ ->
      %{
        domain: Enum.random([:osint, :analysis, :security]),
        action: Enum.random([:investigate, :transform]),
        input_types: [:email, :domain],
        output_types: [:report]
      }
    end)

    Benchee.run(
      %{
        "prismatic_agents/Capability.new/from_map" => fn ->
          Capability.new(generate_capability())
        end,

        "prismatic_agents/Capability.new!/from_map" => fn ->
          Capability.new!(generate_capability())
        end,

        "prismatic_agents/Capability.matches?/simple" => fn ->
          cap = Enum.random(capabilities)
          task = Enum.random(tasks)
          Capability.matches?(cap, task)
        end,

        "prismatic_agents/Capability.match_score/calculate" => fn ->
          cap = Enum.random(capabilities)
          task = Enum.random(tasks)
          Capability.match_score(cap, task)
        end,

        "prismatic_agents/Capability.capability_id/generate" => fn ->
          cap = Enum.random(capabilities)
          Capability.capability_id(cap)
        end,

        "prismatic_agents/Capability.complexity_weight/lookup" => fn ->
          cap = Enum.random(capabilities)
          Capability.complexity_weight(cap)
        end,

        "prismatic_agents/Capability.update_metrics/success" => fn ->
          cap = Enum.random(capabilities)
          Capability.update_metrics(cap, :success, :rand.uniform(1000))
        end,

        "prismatic_agents/Capability.update_metrics/failure" => fn ->
          cap = Enum.random(capabilities)
          Capability.update_metrics(cap, :failure, :rand.uniform(1000))
        end,

        "prismatic_agents/Capability.matches?/batch_50" => fn ->
          task = Enum.random(tasks)
          Enum.filter(capabilities, &Capability.matches?(&1, task))
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 4: Task Routing Strategies
  # ==========================================================================

  @doc """
  Suite 4: Task Routing Strategies Benchmarks
  L2 (Neural): Pattern recognition in routing decisions
  """
  def suite_task_routing do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 4: Task Routing Strategies")
    IO.puts("L2 (Neural): Pattern recognition in routing decisions")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Register agents for routing tests
    agents = Enum.map(1..15, fn i ->
      spec = %{
        id: "routing_agent_#{i}",
        type: "analysis",
        capabilities: ["osint", "data_analysis", "testing"]
      }
      pid = spawn(fn -> Process.sleep(120_000) end)
      Registry.register_agent(pid, spec)
      {spec.id, pid}
    end)

    # Give TaskRouter time to see agents
    Process.sleep(100)

    Benchee.run(
      %{
        "prismatic_agents/TaskRouter.find_best_agent/no_requirements" => fn ->
          TaskRouter.find_best_agent(%{type: "test"})
        end,

        "prismatic_agents/TaskRouter.find_best_agent/single_requirement" => fn ->
          TaskRouter.find_best_agent(%{requirements: ["osint"]})
        end,

        "prismatic_agents/TaskRouter.find_best_agent/multi_requirements" => fn ->
          TaskRouter.find_best_agent(%{requirements: ["osint", "data_analysis"]})
        end,

        "prismatic_agents/TaskRouter.get_statistics/all" => fn ->
          TaskRouter.get_statistics()
        end,

        "prismatic_agents/TaskRouter.find_best_agent/capability_match" => fn ->
          # Just find agent, don't execute (execution would timeout)
          TaskRouter.find_best_agent(%{requirements: ["osint"]})
        end,

        "prismatic_agents/TaskRouter.find_best_agent/least_loaded" => fn ->
          TaskRouter.find_best_agent(%{requirements: ["testing"]})
        end,

        "prismatic_agents/Benchmark.generate_task/for_routing" => fn ->
          generate_task(["osint", "data_analysis"])
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )

    # Cleanup
    Enum.each(agents, fn {id, pid} ->
      Registry.unregister_agent(id)
      Process.exit(pid, :kill)
    end)
  end

  # ==========================================================================
  # Suite 5: Load Balancing Algorithms
  # ==========================================================================

  @doc """
  Suite 5: Load Balancing Algorithms Benchmarks
  L2 (Neural): Pattern recognition in load distribution
  """
  def suite_load_balancing do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 5: Load Balancing Algorithms")
    IO.puts("L2 (Neural): Pattern recognition in load distribution")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Generate mock agent data for load balancer
    agents = Enum.map(1..20, fn i ->
      %{
        id: "lb_agent_#{i}",
        type: "worker",
        status: :active,
        task_count: :rand.uniform(100)
      }
    end)

    Benchee.run(
      %{
        "prismatic_agents/LoadBalancer.select_agent/round_robin" => fn ->
          LoadBalancer.select_agent(agents, strategy: :round_robin)
        end,

        "prismatic_agents/LoadBalancer.select_agent/least_loaded" => fn ->
          LoadBalancer.select_agent(agents, strategy: :least_loaded)
        end,

        "prismatic_agents/LoadBalancer.select_agent/performance_based" => fn ->
          LoadBalancer.select_agent(agents, strategy: :performance_based)
        end,

        "prismatic_agents/LoadBalancer.select_agent/random" => fn ->
          LoadBalancer.select_agent(agents, strategy: :random)
        end,

        "prismatic_agents/LoadBalancer.select_agent/single_pool" => fn ->
          LoadBalancer.select_agent([hd(agents)])
        end,

        "prismatic_agents/LoadBalancer.select_agent/empty_pool" => fn ->
          LoadBalancer.select_agent([])
        end,

        "prismatic_agents/LoadBalancer.get_load_stats/all" => fn ->
          LoadBalancer.get_load_stats()
        end,

        "prismatic_agents/LoadBalancer.record_completion/success" => fn ->
          LoadBalancer.record_completion("lb_agent_1", true, :rand.uniform(1000))
        end,

        "prismatic_agents/LoadBalancer.update_load/increment" => fn ->
          LoadBalancer.update_load("lb_agent_1", :increment)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 6: Health Check Operations
  # ==========================================================================

  @doc """
  Suite 6: Health Check Operations Benchmarks
  L1 (Logic): Systematic coverage of health monitoring
  """
  def suite_health_checks do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 6: Health Check Operations")
    IO.puts("L1 (Logic): Systematic coverage of health monitoring")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Register some agents for health checks
    agents = Enum.map(1..10, fn i ->
      spec = %{
        id: "health_agent_#{i}",
        type: "monitor",
        capabilities: ["monitoring"]
      }
      pid = spawn(fn -> Process.sleep(120_000) end)
      Registry.register_agent(pid, spec)
      {spec.id, pid}
    end)

    agent_ids = Enum.map(agents, fn {id, _} -> id end)

    Benchee.run(
      %{
        "prismatic_agents/Health.Monitor.system_health/check" => fn ->
          Health.Monitor.system_health()
        end,

        "prismatic_agents/Health.Monitor.system_performance/metrics" => fn ->
          Health.Monitor.system_performance()
        end,

        "prismatic_agents/Health.Monitor.check_agent/existing" => fn ->
          id = Enum.random(agent_ids)
          Health.Monitor.check_agent(id)
        end,

        "prismatic_agents/Health.Monitor.check_agent/nonexistent" => fn ->
          Health.Monitor.check_agent("nonexistent_agent")
        end,

        "prismatic_agents/Health.Monitor.healthz_summary/endpoint" => fn ->
          Health.Monitor.healthz_summary()
        end,

        "prismatic_agents/Registry.ping_agent/with_timeout" => fn ->
          id = Enum.random(agent_ids)
          Registry.ping_agent(id, 5000)
        end,

        "prismatic_agents/Registry.get_agent_status/with_metrics" => fn ->
          id = Enum.random(agent_ids)
          Registry.get_agent_status(id, true)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )

    # Cleanup
    Enum.each(agents, fn {id, pid} ->
      Registry.unregister_agent(id)
      Process.exit(pid, :kill)
    end)
  end

  # ==========================================================================
  # Suite 7: Metrics Collection
  # ==========================================================================

  @doc """
  Suite 7: Metrics Collection Benchmarks
  L1 (Logic): Systematic coverage of metrics operations
  """
  def suite_metrics_collection do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 7: Metrics Collection")
    IO.puts("L1 (Logic): Systematic coverage of metrics operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    Benchee.run(
      %{
        "prismatic_agents/MetricsCollector.get_system_metrics/all" => fn ->
          MetricsCollector.get_system_metrics()
        end,

        "prismatic_agents/MetricsCollector.get_resource_usage/all" => fn ->
          MetricsCollector.get_resource_usage()
        end,

        "prismatic_agents/MetricsCollector.get_global_percentiles/all" => fn ->
          MetricsCollector.get_global_percentiles()
        end,

        "prismatic_agents/MetricsCollector.dashboard_summary/all" => fn ->
          MetricsCollector.dashboard_summary()
        end,

        "prismatic_agents/MetricsCollector.list_agent_metrics/top_10" => fn ->
          MetricsCollector.list_agent_metrics(limit: 10)
        end,

        "prismatic_agents/MetricsCollector.list_agent_metrics/all" => fn ->
          MetricsCollector.list_agent_metrics()
        end,

        "prismatic_agents/Telemetry.get_system_metrics/all" => fn ->
          Telemetry.get_system_metrics()
        end,

        "prismatic_agents/Telemetry.get_resource_usage/all" => fn ->
          Telemetry.get_resource_usage()
        end,

        "prismatic_agents/Telemetry.dashboard_summary/all" => fn ->
          Telemetry.dashboard_summary()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 8: ETS Metadata Operations
  # ==========================================================================

  @doc """
  Suite 8: ETS Metadata Operations Benchmarks
  L1 (Logic): Systematic coverage of ETS operations
  """
  def suite_ets_operations do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 8: ETS Metadata Operations")
    IO.puts("L1 (Logic): Systematic coverage of ETS operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Register some agents for ETS tests
    agents = Enum.map(1..25, fn i ->
      spec = %{
        id: "ets_agent_#{i}",
        type: "storage",
        capabilities: ["caching"]
      }
      pid = spawn(fn -> Process.sleep(120_000) end)
      Registry.register_agent(pid, spec)
      {spec.id, pid}
    end)

    agent_ids = Enum.map(agents, fn {id, _} -> id end)

    Benchee.run(
      %{
        "prismatic_agents/Registry.get_agent_metadata/ets_lookup" => fn ->
          id = Enum.random(agent_ids)
          Registry.get_agent_metadata(id)
        end,

        "prismatic_agents/Registry.update_metadata/single_field" => fn ->
          id = Enum.random(agent_ids)
          Registry.update_metadata(id, %{status: :busy})
        end,

        "prismatic_agents/Registry.update_metadata/multi_fields" => fn ->
          id = Enum.random(agent_ids)
          Registry.update_metadata(id, %{
            status: :idle,
            task_count: :rand.uniform(100),
            last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)
          })
        end,

        "prismatic_agents/Registry.get_agent_metrics/from_metadata" => fn ->
          id = Enum.random(agent_ids)
          Registry.get_agent_metrics(id)
        end,

        "prismatic_agents/Registry.get_agent_capabilities/by_id" => fn ->
          id = Enum.random(agent_ids)
          Registry.get_agent_capabilities(id)
        end,

        "prismatic_agents/Registry.get_agent/wrapped" => fn ->
          id = Enum.random(agent_ids)
          Registry.get_agent(id)
        end,

        "prismatic_agents/Registry.list_all_agents/full_scan" => fn ->
          Registry.list_all_agents()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )

    # Cleanup
    Enum.each(agents, fn {id, pid} ->
      Registry.unregister_agent(id)
      Process.exit(pid, :kill)
    end)
  end

  # ==========================================================================
  # Suite 9: Telemetry Event Emission
  # ==========================================================================

  @doc """
  Suite 9: Telemetry Event Emission Benchmarks
  L1 (Logic): Systematic coverage of telemetry operations
  """
  def suite_telemetry_emission do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 9: Telemetry Event Emission")
    IO.puts("L1 (Logic): Systematic coverage of telemetry operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    Benchee.run(
      %{
        "prismatic_agents/Telemetry.emit/custom_event" => fn ->
          Telemetry.emit([:benchmark, :test], %{count: 1}, %{source: "benchmark"})
        end,

        "prismatic_agents/Telemetry.agent_started/event" => fn ->
          Telemetry.agent_started("bench_telemetry_#{:rand.uniform(1000)}")
        end,

        "prismatic_agents/Telemetry.agent_stopped/event" => fn ->
          Telemetry.agent_stopped("bench_telemetry_#{:rand.uniform(1000)}", :normal)
        end,

        "prismatic_agents/Telemetry.task_completed/event" => fn ->
          Telemetry.task_completed("bench_agent", :rand.uniform(1000), :success)
        end,

        "prismatic_agents/Telemetry.pool_checkout/event" => fn ->
          Telemetry.pool_checkout("worker_#{:rand.uniform(10)}", pool_size: 10, available: 5)
        end,

        "prismatic_agents/Telemetry.pool_checkin/event" => fn ->
          Telemetry.pool_checkin("worker_#{:rand.uniform(10)}", pool_size: 10, available: 6)
        end,

        "prismatic_agents/Telemetry.state_transition/event" => fn ->
          Telemetry.state_transition("worker_#{:rand.uniform(10)}", :idle, :busy)
        end,

        "prismatic_agents/Telemetry.span/noop" => fn ->
          Telemetry.span([:benchmark, :span], %{agent_id: "test"}, fn -> :ok end)
        end,

        "prismatic_agents/Telemetry.execute_span/with_metadata" => fn ->
          Telemetry.execute_span("bench_agent", :test_task, %{extra: "data"}, fn -> :ok end)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 10: Concurrent Agent Operations
  # ==========================================================================

  @doc """
  Suite 10: Concurrent Agent Operations Benchmarks
  L3 (Linguistic): Human-readable performance narratives for concurrent ops
  """
  def suite_concurrent_operations do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 10: Concurrent Agent Operations")
    IO.puts("L3 (Linguistic): Human-readable performance narratives")
    IO.puts(String.duplicate("=", 80) <> "\n")

    Benchee.run(
      %{
        "prismatic_agents/Registry.register_agent/parallel_5" => fn ->
          tasks = Enum.map(1..5, fn _ ->
            Task.async(fn ->
              spec = generate_agent_spec("conc_reg")
              pid = spawn(fn -> Process.sleep(60_000) end)
              Registry.register_agent(pid, spec)
              {spec.id, pid}
            end)
          end)

          results = Task.await_many(tasks, 5000)
          Enum.each(results, fn {id, pid} ->
            Registry.unregister_agent(id)
            Process.exit(pid, :kill)
          end)
        end,

        "prismatic_agents/Registry.lookup_agent/parallel_10" => fn ->
          # Pre-register agents
          agents = Enum.map(1..5, fn i ->
            spec = %{id: "parallel_lookup_#{i}", type: "test", capabilities: ["test"]}
            pid = spawn(fn -> Process.sleep(60_000) end)
            Registry.register_agent(pid, spec)
            {spec.id, pid}
          end)

          agent_ids = Enum.map(agents, fn {id, _} -> id end)

          tasks = Enum.map(1..10, fn _ ->
            Task.async(fn ->
              Registry.lookup_agent(Enum.random(agent_ids))
            end)
          end)
          Task.await_many(tasks, 5000)

          Enum.each(agents, fn {id, pid} ->
            Registry.unregister_agent(id)
            Process.exit(pid, :kill)
          end)
        end,

        "prismatic_agents/Health.Monitor.system_health/parallel_5" => fn ->
          tasks = Enum.map(1..5, fn _ ->
            Task.async(fn ->
              Health.Monitor.system_health()
            end)
          end)
          Task.await_many(tasks, 5000)
        end,

        "prismatic_agents/MetricsCollector/parallel_collection" => fn ->
          tasks = [
            Task.async(fn -> MetricsCollector.get_system_metrics() end),
            Task.async(fn -> MetricsCollector.get_resource_usage() end),
            Task.async(fn -> MetricsCollector.get_global_percentiles() end)
          ]
          Task.await_many(tasks, 5000)
        end,

        "prismatic_agents/Concurrent/mixed_operations" => fn ->
          tasks = [
            Task.async(fn -> Registry.count_agents() end),
            Task.async(fn -> Registry.get_statistics() end),
            Task.async(fn -> Health.Monitor.healthz_summary() end),
            Task.async(fn -> MetricsCollector.get_system_metrics() end)
          ]
          Task.await_many(tasks, 5000)
        end,

        "prismatic_agents/Registry.find/parallel_operations" => fn ->
          tasks = [
            Task.async(fn -> Registry.find_by_status(:idle) end),
            Task.async(fn -> Registry.find_by_type("test") end),
            Task.async(fn -> Registry.find_by_capability("testing") end)
          ]
          Task.await_many(tasks, 5000)
        end,

        "prismatic_agents/Registry.lookup_agent/parallel_50" => fn ->
          spec = %{id: "high_conc_agent", type: "test", capabilities: ["test"]}
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)

          tasks = Enum.map(1..50, fn _ ->
            Task.async(fn ->
              Registry.lookup_agent("high_conc_agent")
            end)
          end)
          Task.await_many(tasks, 10_000)

          Registry.unregister_agent("high_conc_agent")
          Process.exit(pid, :kill)
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 11: Agent Lifecycle Performance
  # ==========================================================================

  @doc """
  Suite 11: Agent Lifecycle Performance Benchmarks
  L2 (Neural): Pattern recognition across agent lifecycle
  """
  def suite_agent_lifecycle do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 11: Agent Lifecycle Performance")
    IO.puts("L2 (Neural): Pattern recognition across agent lifecycle")
    IO.puts(String.duplicate("=", 80) <> "\n")

    Benchee.run(
      %{
        "prismatic_agents/Lifecycle/full_cycle" => fn ->
          spec = generate_agent_spec("lifecycle")
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Registry.get_agent_metadata(spec.id)
          Registry.unregister_agent(spec.id)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Lifecycle/status_transitions" => fn ->
          spec = generate_agent_spec("status_cycle")
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Registry.update_metadata(spec.id, %{status: :busy})
          Registry.update_metadata(spec.id, %{status: :idle})
          Registry.update_metadata(spec.id, %{status: :error})
          Registry.update_metadata(spec.id, %{status: :idle})
          Registry.unregister_agent(spec.id)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Lifecycle/heartbeat_update" => fn ->
          spec = generate_agent_spec("heartbeat")
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Registry.update_metadata(spec.id, %{last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)})
          Registry.unregister_agent(spec.id)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Lifecycle/task_count_increment" => fn ->
          spec = generate_agent_spec("task_count")
          pid = spawn(fn -> Process.sleep(60_000) end)
          Registry.register_agent(pid, spec)
          Enum.each(1..10, fn i ->
            Registry.update_metadata(spec.id, %{task_count: i})
          end)
          Registry.unregister_agent(spec.id)
          Process.exit(pid, :kill)
        end,

        "prismatic_agents/Benchmark.generate_agent_spec/full" => fn ->
          generate_agent_spec("gen_test")
        end,

        "prismatic_agents/Benchmark.generate_task/full" => fn ->
          generate_task(["osint", "data_analysis"])
        end,

        "prismatic_agents/Capability/create_and_match" => fn ->
          {:ok, cap} = Capability.new(generate_capability())
          task = %{domain: cap.domain, action: cap.action}
          Capability.matches?(cap, task)
          Capability.match_score(cap, task)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 12: Performance Narrative Summary
  # ==========================================================================

  @doc """
  Suite 12: Performance Narrative Summary
  L3 (Linguistic): Human-readable performance narratives
  """
  def suite_performance_narrative do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 12: Performance Narrative Summary")
    IO.puts("L3 (Linguistic): Human-readable performance narratives")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Register test agents
    agents = Enum.map(1..10, fn i ->
      spec = %{
        id: "narrative_agent_#{i}",
        type: Enum.random(["intelligence", "analysis", "operations"]),
        capabilities: Enum.take_random(["osint", "data_analysis", "testing", "monitoring"], 2)
      }
      pid = spawn(fn -> Process.sleep(120_000) end)
      Registry.register_agent(pid, spec)
      {spec.id, pid}
    end)

    agent_ids = Enum.map(agents, fn {id, _} -> id end)

    Benchee.run(
      %{
        "prismatic_agents/Integration/system_health_snapshot" => fn ->
          {:ok, health} = Health.Monitor.system_health()
          {:ok, perf} = Health.Monitor.system_performance()
          {:ok, summary} = Telemetry.dashboard_summary()
          {health, perf, summary}
        end,

        "prismatic_agents/Integration/agent_discovery_workflow" => fn ->
          # Simulate discovering an agent for a task
          _requirements = ["osint"]
          capable = Registry.find_by_capability("osint")
          idle = Enum.filter(capable, &(&1.status == :idle))
          if idle != [], do: hd(idle), else: nil
        end,

        "prismatic_agents/Integration/registry_status_report" => fn ->
          Registry.get_statistics()
          Registry.list_all_agents()
          Registry.find_by_status(:idle)
          Registry.find_by_status(:busy)
        end,

        "prismatic_agents/Integration/metrics_aggregation" => fn ->
          {:ok, sys} = MetricsCollector.get_system_metrics()
          {:ok, res} = MetricsCollector.get_resource_usage()
          {:ok, pct} = MetricsCollector.get_global_percentiles()
          %{system: sys, resources: res, percentiles: pct}
        end,

        "prismatic_agents/Integration/agent_status_batch" => fn ->
          Enum.map(agent_ids, fn id ->
            {id, Registry.get_agent_status(id, true)}
          end)
        end,

        "prismatic_agents/Integration/load_balancer_chain" => fn ->
          {:ok, agents_list} = Registry.list_all_agents()
          LoadBalancer.select_agent(agents_list, strategy: :least_loaded)
          LoadBalancer.select_agent(agents_list, strategy: :performance_based)
          LoadBalancer.select_agent(agents_list, strategy: :round_robin)
        end,

        "prismatic_agents/Integration/telemetry_event_storm" => fn ->
          Enum.each(1..10, fn i ->
            Telemetry.emit([:benchmark, :storm], %{count: i}, %{iteration: i})
          end)
        end,

        "prismatic_agents/Integration/full_introspection" => fn ->
          count = Registry.count_agents()
          {:ok, agents_data} = Registry.list_all_agents()
          stats = Registry.get_statistics()
          {:ok, health} = Health.Monitor.system_health()
          %{
            agent_count: count,
            agents: length(agents_data),
            stats: stats,
            health: health
          }
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )

    # Cleanup
    Enum.each(agents, fn {id, pid} ->
      Registry.unregister_agent(id)
      Process.exit(pid, :kill)
    end)
  end

  # ==========================================================================
  # Main Runner
  # ==========================================================================

  @doc """
  Runs all benchmark suites.
  """
  def run_all do
    IO.puts("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                    PRISMATIC AGENTS BENCHMARK SUITE                            ║
    ║                                                                               ║
    ║  3NL (Three-Layer Neural Learning) Approach:                                  ║
    ║    L1 (Logic): Systematic coverage of all agent operations                    ║
    ║    L2 (Neural): Pattern recognition across agent lifecycle                    ║
    ║    L3 (Linguistic): Human-readable performance narratives                     ║
    ║                                                                               ║
    ║  Total: 12 Suites, 85+ Individual Benchmarks                                  ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    start_time = System.monotonic_time(:second)

    # Run all suites
    suite_registration()
    suite_lookup_discovery()
    suite_capability_matching()
    suite_task_routing()
    suite_load_balancing()
    suite_health_checks()
    suite_metrics_collection()
    suite_ets_operations()
    suite_telemetry_emission()
    suite_concurrent_operations()
    suite_agent_lifecycle()
    suite_performance_narrative()

    end_time = System.monotonic_time(:second)
    duration = end_time - start_time

    IO.puts("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║                         BENCHMARK SUITE COMPLETE                              ║
    ║                                                                               ║
    ║  Total Runtime: #{duration} seconds                                                ║
    ║  Suites Executed: 12                                                          ║
    ║  Individual Benchmarks: 85+                                                   ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)
  end
end

# =============================================================================
# Execute Benchmarks
# =============================================================================

IO.puts("Starting Prismatic Agents Benchmark Suite...")
IO.puts("Warming up application...")
Process.sleep(1000)

# Run all benchmark suites
PrismaticAgents.Benchmark.run_all()

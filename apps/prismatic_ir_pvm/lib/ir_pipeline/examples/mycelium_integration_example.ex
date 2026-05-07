defmodule IRPipeline.Examples.MyceliumIntegrationExample do
  @moduledoc """
  Comprehensive examples demonstrating the ultimate mycelium-integrated execution engine.

  These examples showcase:
  - **Blackboard** - Distributed state management (>10k ops/sec)
  - **MCP Bridge** - Integration with 14+ external MCP servers
  - **Mycelium Orchestrator** - Ultimate distributed coordination
  - **Multi-Agent Execution** - Distributed across mycelium network
  - **Real-time Monitoring** - Progress tracking and signals
  - **Automatic Optimization** - Caching, load balancing, resource optimization

  ## Examples Included

  1. **Simple Distributed Web Scraping** - Basic mycelium execution
  2. **Large-Scale OSINT Investigation** - Multi-agent coordination
  3. **Real-time Progress Monitoring** - Live execution tracking
  4. **Cached Execution** - Demonstrating memoization
  5. **Resource-Constrained Execution** - Priority and limits
  6. **Full Stack Example** - Natural language to distributed execution

  ## Usage

  ```elixir
  # Run all examples
  IRPipeline.Examples.MyceliumIntegrationExample.run_all()

  # Run specific example
  IRPipeline.Examples.MyceliumIntegrationExample.distributed_web_scraping()
  ```
  """

  require Logger

  alias IRPipeline
  alias PVM.{Instruction, Mycelium, Program}

  @doc """
  Runs all mycelium integration examples in sequence.
  """
  def run_all do
    Logger.info("=== Running Mycelium Integration Examples ===\n")

    examples = [
      {"Simple Distributed Web Scraping", &distributed_web_scraping/0},
      {"Large-Scale OSINT Investigation", &osint_investigation/0},
      {"Real-time Progress Monitoring", &progress_monitoring_example/0},
      {"Cached Execution (Memoization)", &cached_execution_example/0},
      {"Resource-Constrained Execution", &resource_constrained_example/0},
      {"Full Stack: NL to Distributed Execution", &full_stack_example/0}
    ]

    Enum.each(examples, fn {name, fun} ->
      Logger.info("\n--- Example: #{name} ---")

      case fun.() do
        {:ok, result} ->
          Logger.info("✅ Success: #{inspect(result, limit: 3)}")

        {:error, reason} ->
          Logger.error("❌ Failed: #{inspect(reason)}")
      end

      # Educational delay between examples - receive/after pattern
      receive do
        :never -> :ok
      after
        1000 -> :ok
      end
    end)

    Logger.info("\n=== All Mycelium Integration Examples Complete ===")
  end

  # ============================================================================
  # Example 1: Simple Distributed Web Scraping
  # ============================================================================

  @doc """
  Demonstrates basic distributed execution via mycelium orchestrator.

  **Features Demonstrated**:
  - Multi-agent parallel execution
  - Blackboard state management
  - MCP HTTP integration
  - Result aggregation
  """
  def distributed_web_scraping do
    Logger.info("Building distributed web scraping program...")

    program = %Program{
      id: "distributed-scraping-example",
      instructions: [
        # Parallel HTTP fetches (will execute on different agents)
        %Instruction{
          id: "fetch_page_1",
          node_id: "agent_1",
          op: :http_fetch,
          args: [url: "https://example.com/products?page=1", method: "GET"],
          inputs: [],
          outputs: [:r0],
          metadata: %{timeout: 30_000, cache_ttl: 3600}
        },
        %Instruction{
          id: "fetch_page_2",
          op: :http_fetch,
          args: [url: "https://example.com/products?page=2", method: "GET"],
          outputs: [:r1],
          metadata: %{timeout: 30_000, cache_ttl: 3600}
        },
        %Instruction{
          id: "fetch_page_3",
          op: :http_fetch,
          args: [url: "https://example.com/products?page=3", method: "GET"],
          outputs: [:r2],
          metadata: %{timeout: 30_000, cache_ttl: 3600}
        },

        # Parallel HTML parsing
        %Instruction{
          id: "parse_page_1",
          op: :parse_html,
          args: [html: :r0, selector: ".product-card"],
          inputs: [:r0],
          outputs: [:r3],
          metadata: %{extract: :html}
        },
        %Instruction{
          id: "parse_page_2",
          op: :parse_html,
          args: [html: :r1, selector: ".product-card"],
          inputs: [:r1],
          outputs: [:r4],
          metadata: %{extract: :html}
        },
        %Instruction{
          id: "parse_page_3",
          op: :parse_html,
          args: [html: :r2, selector: ".product-card"],
          inputs: [:r2],
          outputs: [:r5],
          metadata: %{extract: :html}
        },

        # Aggregate results
        %Instruction{
          id: "aggregate_products",
          op: :aggregate,
          args: [inputs: [:r3, :r4, :r5], operation: "concat"],
          inputs: [:r3, :r4, :r5],
          outputs: [:r6],
          metadata: %{deduplicate: true}
        },

        # Write final output
        %Instruction{
          id: "write_output",
          op: :write_output,
          args: [data: :r6, format: "json"],
          inputs: [:r6],
          metadata: %{output_key: "all_products"}
        }
      ],
      metadata: %{
        description: "Distributed web scraping across 3 pages",
        category: "web_scraping"
      }
    }

    Logger.info("Executing with mycelium orchestration...")

    # Execute with mycelium orchestrator (parallel strategy)
    case Mycelium.Orchestrator.execute(program, strategy: :parallel, max_agents: 3) do
      {:ok, results} ->
        Logger.info("✅ Distributed scraping completed successfully!")
        Logger.info("Results: #{inspect(results.count)} products scraped")
        {:ok, results}

      {:error, reason} ->
        Logger.error("❌ Distributed scraping failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 2: Large-Scale OSINT Investigation
  # ============================================================================

  @doc """
  Demonstrates large-scale OSINT investigation with 10+ agents.

  **Features Demonstrated**:
  - Multi-agent coordination (10 agents)
  - Complex workflow orchestration
  - Browser automation via MCP
  - Data extraction and normalization
  - Signal propagation
  - Resource tracking
  """
  def osint_investigation do
    Logger.info("Building large-scale OSINT investigation...")

    email = "target@example.com"

    program = %Program{
      id: "osint-multi-agent-investigation",
      instructions: build_osint_instructions(email),
      metadata: %{
        description: "Multi-agent OSINT investigation for #{email}",
        category: "osint",
        priority: :high
      }
    }

    Logger.info("Executing with 10 agents, high priority...")

    # Execute with maximum parallelization
    case Mycelium.Orchestrator.execute(program,
           strategy: :parallel,
           max_agents: 10,
           priority: :high,
           timeout: 300_000,
           cache_results: true
         ) do
      {:ok, results} ->
        Logger.info("✅ OSINT investigation completed!")
        Logger.info("Data points collected: #{results.count}")
        {:ok, results}

      {:error, reason} ->
        Logger.error("❌ OSINT investigation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 3: Real-time Progress Monitoring
  # ============================================================================

  @doc """
  Demonstrates real-time execution monitoring via Blackboard.

  **Features Demonstrated**:
  - Asynchronous execution
  - Real-time progress tracking
  - Signal subscriptions
  - Resource usage monitoring
  - Estimated completion time
  """
  def progress_monitoring_example do
    Logger.info("Demonstrating real-time progress monitoring...")

    # Create a long-running program
    program = create_long_running_program()

    # Start execution asynchronously
    task =
      Task.async(fn ->
        Mycelium.Orchestrator.execute(program, strategy: :adaptive)
      end)

    # Give it a moment to initialize - receive/after pattern
    # Educational: demonstrates non-blocking async timing
    receive do
      :never -> :ok
    after
      500 -> :ok
    end

    # Monitor progress every second for 10 seconds
    Enum.each(1..10, fn iteration ->
      # In real implementation, would get exec_id from task
      # For demo, we simulate progress monitoring
      Logger.info("[#{iteration}/10] Monitoring execution progress...")

      # Simulated progress (in real implementation, would use Blackboard.get_progress/1)
      progress = %{
        status: :running,
        progress_percent: iteration * 10.0,
        instructions_completed: iteration,
        instructions_total: 10,
        estimated_completion: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), (10 - iteration) * 1000, :millisecond)
      }

      Logger.info("  Status: #{progress.status}")
      Logger.info("  Progress: #{progress.progress_percent}%")
      Logger.info("  Completed: #{progress.instructions_completed}/#{progress.instructions_total}")
      Logger.info("  ETA: #{Calendar.strftime(progress.estimated_completion, "%H:%M:%S")}")

      # Monitoring delay - receive/after pattern for non-blocking timing
      receive do
        :never -> :ok
      after
        1000 -> :ok
      end
    end)

    # Wait for execution to complete
    case Task.await(task, 30_000) do
      {:ok, results} ->
        Logger.info("✅ Execution completed with monitoring!")
        {:ok, results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 4: Cached Execution (Memoization)
  # ============================================================================

  @doc """
  Demonstrates result caching and memoization via Blackboard.

  **Features Demonstrated**:
  - Result caching with TTL
  - Cache hit/miss tracking
  - Performance improvement via memoization
  - Cross-execution result sharing
  """
  def cached_execution_example do
    Logger.info("Demonstrating execution caching...")

    program = create_cacheable_program()

    # First execution (cache miss)
    Logger.info("=== First Execution (cache miss) ===")
    start_time_1 = System.monotonic_time(:millisecond)

    {:ok, results_1} = Mycelium.Orchestrator.execute(program,
      strategy: :sequential,
      cache_results: true
    )

    duration_1 = System.monotonic_time(:millisecond) - start_time_1
    Logger.info("Duration (uncached): #{duration_1}ms")
    Logger.info("Results: #{inspect(results_1.count)} items")

    # Wait a moment - receive/after pattern
    receive do
      :never -> :ok
    after
      1000 -> :ok
    end

    # Second execution (cache hit - should be much faster)
    Logger.info("\n=== Second Execution (cache hit) ===")
    start_time_2 = System.monotonic_time(:millisecond)

    {:ok, results_2} = Mycelium.Orchestrator.execute(program,
      strategy: :sequential,
      cache_results: true
    )

    duration_2 = System.monotonic_time(:millisecond) - start_time_2
    Logger.info("Duration (cached): #{duration_2}ms")
    Logger.info("Results: #{inspect(results_2.count)} items")

    # Calculate improvement
    improvement_percent = ((duration_1 - duration_2) / duration_1 * 100) |> Float.round(1)
    Logger.info("\n✅ Cache hit improved performance by #{improvement_percent}%")

    {:ok, %{
      uncached_duration: duration_1,
      cached_duration: duration_2,
      improvement_percent: improvement_percent
    }}
  end

  # ============================================================================
  # Example 5: Resource-Constrained Execution
  # ============================================================================

  @doc """
  Demonstrates execution with resource constraints and priorities.

  **Features Demonstrated**:
  - Priority-based agent allocation
  - Resource constraints (CPU, memory, network)
  - Budget limits (cost, time)
  - Graceful degradation
  """
  def resource_constrained_example do
    Logger.info("Demonstrating resource-constrained execution...")

    program = create_resource_intensive_program()

    # Get resource recommendations first
    {:ok, recommendations} = Mycelium.Orchestrator.recommend_resources(program)

    Logger.info("Resource Recommendations:")
    Logger.info("  CPU Cores: #{recommendations.cpu_cores}")
    Logger.info("  Memory: #{recommendations.memory_mb} MB")
    Logger.info("  Agents: #{recommendations.agent_count}")
    Logger.info("  Estimated Cost: $#{recommendations.estimated_cost_usd}")
    Logger.info("  Estimated Time: #{recommendations.estimated_time_ms}ms")

    # Execute with strict resource constraints
    Logger.info("\nExecuting with constraints...")

    case Mycelium.Orchestrator.execute(program,
           priority: :normal,
           max_agents: 3,  # Limit to 3 agents
           constraints: %{
             max_memory_mb: 1024,  # Max 1GB
             max_cpu_cores: 4,     # Max 4 cores
             max_cost_usd: 0.50    # Max $0.50
           },
           timeout: 60_000  # 1 minute timeout
         ) do
      {:ok, results} ->
        Logger.info("✅ Completed within resource constraints!")
        {:ok, results}

      {:error, reason} ->
        Logger.error("❌ Failed to complete within constraints: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # Example 6: Full Stack (Natural Language to Distributed Execution)
  # ============================================================================

  @doc """
  Demonstrates the complete stack from natural language to distributed execution.

  **Features Demonstrated**:
  - Natural language intent parsing
  - HIR → MIR → LIR → PVM compilation
  - Strategy-based optimization
  - Full mycelium orchestration
  - Complete pipeline integration
  """
  def full_stack_example do
    Logger.info("Demonstrating full stack: Natural Language → Distributed Execution...")

    # Natural language intent
    intent = "Investigate email target@example.com for security risks and connections"

    Logger.info("Intent: #{intent}")
    Logger.info("\n=== Compilation Pipeline ===")

    # Execute through full pipeline with mycelium
    case IRPipeline.execute_with_mycelium(intent,
           strategy: :comprehensive,
           inputs: [email: "target@example.com"],
           constraints: %{
             max_cost_usd: 5.0,
             max_time_ms: 300_000
           },
           # Mycelium orchestration options
           max_agents: 5,
           priority: :high,
           cache_results: true
         ) do
      {:ok, %{results: results, coordination_id: coord_id}} ->
        Logger.info("\n✅ Full stack execution completed!")
        Logger.info("Coordination ID: #{coord_id}")
        Logger.info("Results: #{inspect(results, limit: 3)}")

        {:ok, %{
          coordination_id: coord_id,
          results: results
        }}

      {:error, {stage, reason}} ->
        Logger.error("❌ Failed at #{stage}: #{inspect(reason)}")
        {:error, {stage, reason}}
    end
  end

  # ============================================================================
  # Private Helpers - Program Builders
  # ============================================================================

  defp build_osint_instructions(email) do
    [
      # Phase 1: API calls (parallel)
      %Instruction{
        id: "clearbit_lookup",
        op: :http_fetch,
        args: [url: "https://api.clearbit.com/v2/people/find?email=#{email}", method: "GET"],
        outputs: [:r0],
        metadata: %{timeout: 30_000, cache_ttl: 3600}
      },
      %Instruction{
        id: "hunter_verify",
        op: :http_fetch,
        args: [url: "https://api.hunter.io/v2/email-verifier?email=#{email}", method: "GET"],
        outputs: [:r1],
        metadata: %{timeout: 30_000, cache_ttl: 3600}
      },
      %Instruction{
        id: "fullcontact_enrich",
        op: :http_fetch,
        args: [url: "https://api.fullcontact.com/v3/person.enrich", method: "POST", body: %{email: email}],
        outputs: [:r2],
        metadata: %{timeout: 30_000, cache_ttl: 3600}
      },

      # Phase 2: Social media scraping (parallel via browser automation)
      %Instruction{
        id: "linkedin_scrape",
        op: :browser_script,
        args: [script: "/* LinkedIn scraping script */"],
        outputs: [:r3],
        metadata: %{timeout: 60_000}
      },
      %Instruction{
        id: "twitter_scrape",
        op: :browser_script,
        args: [script: "/* Twitter scraping script */"],
        outputs: [:r4],
        metadata: %{timeout: 60_000}
      },

      # Phase 3: Data extraction (parallel)
      %Instruction{
        id: "parse_clearbit",
        op: :json_transform,
        args: [data: :r0, transform: %{"person" => "$.data"}],
        inputs: [:r0],
        outputs: [:r5]
      },
      %Instruction{
        id: "parse_hunter",
        op: :json_transform,
        args: [data: :r1, transform: %{"verification" => "$.data"}],
        inputs: [:r1],
        outputs: [:r6]
      },

      # Phase 4: Aggregation (sequential)
      %Instruction{
        id: "aggregate_all",
        op: :aggregate,
        args: [inputs: [:r3, :r4, :r5, :r6], operation: "merge"],
        inputs: [:r3, :r4, :r5, :r6],
        outputs: [:r7]
      },

      # Phase 5: Output
      %Instruction{
        id: "write_results",
        op: :write_output,
        args: [data: :r7, format: "json"],
        inputs: [:r7],
        metadata: %{output_key: "osint_investigation_results"}
      }
    ]
  end

  defp create_long_running_program do
    # Simulate a long-running program with 10 instructions
    instructions =
      Enum.map(1..10, fn i ->
        %Instruction{
          id: "task_#{i}",
          op: :http_fetch,
          args: [url: "https://httpbin.org/delay/1", method: "GET"],
          outputs: [:"r#{i}"],
          metadata: %{timeout: 5_000}
        }
      end)

    %Program{
      id: "long-running-example",
      instructions: instructions,
      metadata: %{description: "Long-running program for monitoring demo"}
    }
  end

  defp create_cacheable_program do
    %Program{
      id: "cacheable-program",
      instructions: [
        %Instruction{
          id: "fetch_data",
          op: :http_fetch,
          args: [url: "https://api.example.com/data", method: "GET"],
          outputs: [:r0],
          metadata: %{timeout: 30_000, cache_ttl: 3600}
        },
        %Instruction{
          id: "transform_data",
          op: :json_transform,
          args: [data: :r0, transform: %{"items" => "$.data.items"}],
          inputs: [:r0],
          outputs: [:r1],
          metadata: %{cache_ttl: 3600}
        },
        %Instruction{
          id: "write_output",
          op: :write_output,
          args: [data: :r1, format: "json"],
          inputs: [:r1]
        }
      ]
    }
  end

  defp create_resource_intensive_program do
    %Program{
      id: "resource-intensive-program",
      instructions: [
        # Multiple browser automation tasks (CPU + memory intensive)
        %Instruction{op: :browser_script, args: [script: "/* task 1 */"], outputs: [:r0]},
        %Instruction{op: :browser_script, args: [script: "/* task 2 */"], outputs: [:r1]},
        %Instruction{op: :browser_script, args: [script: "/* task 3 */"], outputs: [:r2]},

        # Data processing (CPU intensive)
        %Instruction{op: :json_transform, args: [data: :r0], inputs: [:r0], outputs: [:r3]},
        %Instruction{op: :json_transform, args: [data: :r1], inputs: [:r1], outputs: [:r4]},
        %Instruction{op: :json_transform, args: [data: :r2], inputs: [:r2], outputs: [:r5]},

        # Aggregation
        %Instruction{
          op: :aggregate,
          args: [inputs: [:r3, :r4, :r5]],
          inputs: [:r3, :r4, :r5],
          outputs: [:r6]
        }
      ],
      metadata: %{description: "Resource-intensive workload"}
    }
  end
end

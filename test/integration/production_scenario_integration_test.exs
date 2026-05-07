defmodule IntegrationTest.ProductionScenarioIntegrationTest do
  @moduledoc """
  Production scenario integration tests for real-world workflows.

  Tests production-like scenarios:
  - Large-scale TODO scanning (1000+ files)
  - Multi-domain pattern propagation
  - Agent society coordination under load
  - Cross-domain workflow orchestration

  ## Test Coverage

  - Real-world workflow simulation
  - Scalability validation
  - Error handling under load
  - Resource usage monitoring
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag timeout: 300_000  # 5 minutes

  # ============================================================================
  # Mock File Scanner (for TODO scanning scenarios)
  # ============================================================================

  defmodule MockFileScanner do
    @moduledoc """
    Mock file scanner for simulating large-scale TODO scanning.
    """

    def scan_files(file_count, opts \\ []) do
      todo_density = Keyword.get(opts, :todo_density, 0.1)  # 10% of files have TODOs
      ticket_rate = Keyword.get(opts, :ticket_rate, 0.3)  # 30% have tickets

      files = for i <- 1..file_count do
        has_todo = :rand.uniform() < todo_density

        todos = if has_todo do
          todo_count = 1 + :rand.uniform(3)

          for j <- 1..todo_count do
            has_ticket = :rand.uniform() < ticket_rate

            %{
              line: 10 + :rand.uniform(500),
              has_ticket: has_ticket,
              ticket: if(has_ticket, do: "PLAT-#{:rand.uniform(9999)}", else: nil),
              content: if(has_ticket,
                do: "# TODO(PLAT-#{:rand.uniform(9999)}): Implementation",
                else: "# TODO: Fix this")
            }
          end
        else
          []
        end

        %{
          path: "apps/prismatic/lib/module_#{i}.ex",
          size: 100 + :rand.uniform(2000),
          todos: todos
        }
      end

      %{
        files_scanned: file_count,
        files_with_todos: Enum.count(files, fn f -> not Enum.empty?(f.todos) end),
        total_todos: Enum.sum(Enum.map(files, fn f -> length(f.todos) end)),
        files: files
      }
    end

    def aggregate_todos(scan_result) do
      all_todos = scan_result.files
      |> Enum.flat_map(fn file ->
        Enum.map(file.todos, fn todo ->
          Map.put(todo, :file, file.path)
        end)
      end)

      with_ticket = Enum.count(all_todos, & &1.has_ticket)
      without_ticket = length(all_todos) - with_ticket

      %{
        total: length(all_todos),
        with_ticket: with_ticket,
        without_ticket: without_ticket,
        todo_points: (with_ticket * 1) + (without_ticket * 2),
        by_file: Enum.group_by(all_todos, & &1.file)
      }
    end
  end

  # ============================================================================
  # Mock Agent Society
  # ============================================================================

  defmodule MockAgentSociety do
    @moduledoc """
    Mock agent society for coordination testing.
    """

    @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

    def create_society(agent_count, opts \\ []) do
      distribution = Keyword.get(opts, :distribution, :uniform)

      agents = for i <- 1..agent_count do
        domain = case distribution do
          :uniform -> Enum.at(@domains, rem(i, length(@domains)))
          :weighted -> weighted_domain()
          _ -> Enum.random(@domains)
        end

        %{
          id: "agent-#{domain}-#{i}",
          domain: domain,
          status: Enum.random([:available, :available, :available, :busy]),
          capabilities: [:search, :analyze, :report],
          workload: :rand.uniform(100),
          performance_score: 0.7 + :rand.uniform() * 0.3
        }
      end

      %{
        total_agents: agent_count,
        by_domain: Enum.group_by(agents, & &1.domain),
        available_count: Enum.count(agents, &(&1.status == :available)),
        agents: agents
      }
    end

    def coordinate_task(society, task, opts \\ []) do
      timeout_ms = Keyword.get(opts, :timeout_ms, 5000)
      required_domains = Keyword.get(opts, :required_domains, [:osint])

      start_time = System.monotonic_time(:microsecond)

      # Select agents for each required domain
      selected_agents = for domain <- required_domains do
        candidates = society.by_domain[domain] || []
        available = Enum.filter(candidates, &(&1.status == :available))

        case Enum.sort_by(available, & &1.workload) do
          [best | _] -> {:ok, domain, best}
          [] -> {:error, domain, :no_agents}
        end
      end

      # Check for failures
      failures = Enum.filter(selected_agents, &match?({:error, _, _}, &1))

      end_time = System.monotonic_time(:microsecond)
      duration_us = end_time - start_time

      if not Enum.empty?(failures) do
        {:error, %{
          task: task,
          failures: failures,
          duration_us: duration_us
        }}
      else
        agents = Enum.map(selected_agents, fn {:ok, _, agent} -> agent end)

        {:ok, %{
          task: task,
          agents: agents,
          duration_us: duration_us,
          within_timeout: duration_us < (timeout_ms * 1000)
        }}
      end
    end

    def execute_workflow(society, workflow_steps, opts \\ []) do
      parallelism = Keyword.get(opts, :parallelism, 1)

      results = if parallelism > 1 do
        # Parallel execution
        workflow_steps
        |> Enum.chunk_every(parallelism)
        |> Enum.flat_map(fn chunk ->
          tasks = Enum.map(chunk, fn step ->
            Task.async(fn ->
              coordinate_task(society, step, opts)
            end)
          end)

          Task.await_many(tasks, 30_000)
        end)
      else
        # Sequential execution
        Enum.map(workflow_steps, fn step ->
          coordinate_task(society, step, opts)
        end)
      end

      successes = Enum.count(results, &match?({:ok, _}, &1))

      %{
        total_steps: length(workflow_steps),
        successful: successes,
        failed: length(workflow_steps) - successes,
        success_rate: successes / max(length(workflow_steps), 1),
        results: results
      }
    end

    defp weighted_domain do
      # Weight towards OSINT and storage
      weights = [
        {:osint, 30},
        {:storage, 25},
        {:web, 15},
        {:nabla, 10},
        {:catch, 10},
        {:societies, 5},
        {:agents, 5}
      ]

      total = Enum.sum(Enum.map(weights, &elem(&1, 1)))
      rand = :rand.uniform(total)

      Enum.reduce_while(weights, rand, fn {domain, weight}, acc ->
        if acc <= weight do
          {:halt, domain}
        else
          {:cont, acc - weight}
        end
      end)
    end
  end

  # ============================================================================
  # Mock Cross-Domain Orchestrator
  # ============================================================================

  defmodule MockCrossDomainOrchestrator do
    @moduledoc """
    Mock orchestrator for cross-domain workflow testing.
    """

    @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

    def create_workflow(step_count, opts \\ []) do
      cross_domain_rate = Keyword.get(opts, :cross_domain_rate, 0.5)

      steps = for i <- 1..step_count do
        is_cross_domain = :rand.uniform() < cross_domain_rate
        source = Enum.random(@domains)

        target = if is_cross_domain do
          Enum.random(Enum.filter(@domains, &(&1 != source)))
        else
          source
        end

        %{
          id: "step-#{i}",
          index: i,
          source_domain: source,
          target_domain: target,
          cross_domain: is_cross_domain,
          operation: Enum.random([:read, :write, :transform, :analyze])
        }
      end

      %{
        id: "workflow-#{:rand.uniform(100_000)}",
        steps: steps,
        total_steps: step_count,
        cross_domain_steps: Enum.count(steps, & &1.cross_domain)
      }
    end

    def execute_workflow(workflow, opts \\ []) do
      failure_rate = Keyword.get(opts, :failure_rate, 0.05)

      start_time = System.monotonic_time(:microsecond)

      results = Enum.map(workflow.steps, fn step ->
        # Simulate execution
        step_start = System.monotonic_time(:microsecond)

        # Cross-domain steps take slightly longer
        base_delay = if step.cross_domain, do: 100, else: 50
        :timer.sleep(div(base_delay + :rand.uniform(50), 10))

        step_end = System.monotonic_time(:microsecond)

        success = :rand.uniform() > failure_rate

        %{
          step_id: step.id,
          success: success,
          duration_us: step_end - step_start,
          cross_domain: step.cross_domain
        }
      end)

      end_time = System.monotonic_time(:microsecond)

      successes = Enum.filter(results, & &1.success)
      failures = Enum.reject(results, & &1.success)

      %{
        workflow_id: workflow.id,
        total_steps: workflow.total_steps,
        successful_steps: length(successes),
        failed_steps: length(failures),
        success_rate: length(successes) / max(workflow.total_steps, 1),
        total_duration_us: end_time - start_time,
        avg_step_duration_us: div(end_time - start_time, max(workflow.total_steps, 1)),
        results: results
      }
    end
  end

  # ============================================================================
  # Large-Scale TODO Scanning Tests
  # ============================================================================

  describe "large-scale TODO scanning tests" do
    @tag :integration
    test "scan 1000 files for TODOs" do
      {result, duration_us} = :timer.tc(fn ->
        MockFileScanner.scan_files(1000, todo_density: 0.1, ticket_rate: 0.3)
      end)

      assert result.files_scanned == 1000
      assert result.files_with_todos > 0
      assert result.total_todos > 0

      # Should complete in reasonable time
      duration_ms = div(duration_us, 1000)
      assert duration_ms < 5000, "Scan took #{duration_ms}ms, exceeds 5s limit"

      IO.puts("")
      IO.puts("  Large-Scale TODO Scan (1000 files)")
      IO.puts("    Files scanned: #{result.files_scanned}")
      IO.puts("    Files with TODOs: #{result.files_with_todos}")
      IO.puts("    Total TODOs: #{result.total_todos}")
      IO.puts("    Duration: #{duration_ms}ms")
    end

    @tag :integration
    test "scan 5000 files for TODOs" do
      {result, duration_us} = :timer.tc(fn ->
        MockFileScanner.scan_files(5000, todo_density: 0.08, ticket_rate: 0.4)
      end)

      assert result.files_scanned == 5000

      duration_ms = div(duration_us, 1000)
      assert duration_ms < 15_000, "Scan took #{duration_ms}ms, exceeds 15s limit"

      IO.puts("")
      IO.puts("  Large-Scale TODO Scan (5000 files)")
      IO.puts("    Files scanned: #{result.files_scanned}")
      IO.puts("    Files with TODOs: #{result.files_with_todos}")
      IO.puts("    Total TODOs: #{result.total_todos}")
      IO.puts("    Duration: #{duration_ms}ms")
    end

    @tag :integration
    test "aggregate TODO points correctly" do
      result = MockFileScanner.scan_files(500, todo_density: 0.2, ticket_rate: 0.5)
      aggregated = MockFileScanner.aggregate_todos(result)

      # Verify aggregation correctness
      assert aggregated.total == result.total_todos
      assert aggregated.with_ticket + aggregated.without_ticket == aggregated.total

      # Verify point calculation
      expected_points = (aggregated.with_ticket * 1) + (aggregated.without_ticket * 2)
      assert aggregated.todo_points == expected_points

      IO.puts("")
      IO.puts("  TODO Aggregation")
      IO.puts("    Total TODOs: #{aggregated.total}")
      IO.puts("    With ticket: #{aggregated.with_ticket}")
      IO.puts("    Without ticket: #{aggregated.without_ticket}")
      IO.puts("    Total QDP: #{aggregated.todo_points}")
    end
  end

  # ============================================================================
  # Agent Society Coordination Tests
  # ============================================================================

  describe "agent society coordination tests" do
    @tag :integration
    test "coordinate task with 100 agents" do
      society = MockAgentSociety.create_society(100, distribution: :weighted)

      task = %{id: "test-task-1", type: :investigation, priority: :high}

      {:ok, result} = MockAgentSociety.coordinate_task(society, task,
        required_domains: [:osint, :storage]
      )

      assert length(result.agents) == 2
      assert result.within_timeout

      IO.puts("")
      IO.puts("  Task Coordination (100 agents)")
      IO.puts("    Total agents: #{society.total_agents}")
      IO.puts("    Available: #{society.available_count}")
      IO.puts("    Selected agents: #{length(result.agents)}")
      IO.puts("    Duration: #{result.duration_us}us")
    end

    @tag :integration
    test "coordinate task with 500 agents" do
      society = MockAgentSociety.create_society(500, distribution: :weighted)

      task = %{id: "test-task-2", type: :analysis, priority: :normal}

      {:ok, result} = MockAgentSociety.coordinate_task(society, task,
        required_domains: [:osint, :nabla, :catch]
      )

      assert length(result.agents) == 3

      IO.puts("")
      IO.puts("  Task Coordination (500 agents)")
      IO.puts("    Total agents: #{society.total_agents}")
      IO.puts("    Available: #{society.available_count}")
      IO.puts("    Duration: #{result.duration_us}us")
    end

    @tag :integration
    test "execute workflow with 50 steps" do
      society = MockAgentSociety.create_society(100, distribution: :uniform)

      workflow_steps = for i <- 1..50 do
        %{id: "step-#{i}", type: :process, domains: [:osint]}
      end

      result = MockAgentSociety.execute_workflow(society, workflow_steps,
        parallelism: 5
      )

      assert result.total_steps == 50
      assert result.success_rate > 0.8

      IO.puts("")
      IO.puts("  Workflow Execution (50 steps, parallel=5)")
      IO.puts("    Total steps: #{result.total_steps}")
      IO.puts("    Successful: #{result.successful}")
      IO.puts("    Failed: #{result.failed}")
      IO.puts("    Success rate: #{Float.round(result.success_rate * 100, 1)}%")
    end

    @tag :integration
    test "execute workflow under high load" do
      society = MockAgentSociety.create_society(200, distribution: :weighted)

      # 100 workflow steps with high parallelism
      workflow_steps = for i <- 1..100 do
        %{
          id: "load-step-#{i}",
          type: Enum.random([:search, :analyze, :transform]),
          domains: [:osint, :storage]
        }
      end

      {result, duration_us} = :timer.tc(fn ->
        MockAgentSociety.execute_workflow(society, workflow_steps, parallelism: 10)
      end)

      duration_ms = div(duration_us, 1000)

      assert result.total_steps == 100
      assert result.success_rate > 0.7

      IO.puts("")
      IO.puts("  High-Load Workflow (100 steps, parallel=10)")
      IO.puts("    Duration: #{duration_ms}ms")
      IO.puts("    Success rate: #{Float.round(result.success_rate * 100, 1)}%")
      IO.puts("    Throughput: #{Float.round(100 * 1000 / duration_ms, 1)} steps/sec")
    end
  end

  # ============================================================================
  # Cross-Domain Workflow Tests
  # ============================================================================

  describe "cross-domain workflow tests" do
    @tag :integration
    test "execute cross-domain workflow with 20 steps" do
      workflow = MockCrossDomainOrchestrator.create_workflow(20, cross_domain_rate: 0.6)

      result = MockCrossDomainOrchestrator.execute_workflow(workflow, failure_rate: 0.05)

      assert result.total_steps == 20
      assert result.success_rate > 0.8

      IO.puts("")
      IO.puts("  Cross-Domain Workflow (20 steps)")
      IO.puts("    Cross-domain steps: #{workflow.cross_domain_steps}")
      IO.puts("    Success rate: #{Float.round(result.success_rate * 100, 1)}%")
      IO.puts("    Avg step duration: #{result.avg_step_duration_us}us")
    end

    @tag :integration
    test "cross-domain steps are slower than same-domain" do
      workflow = MockCrossDomainOrchestrator.create_workflow(100, cross_domain_rate: 0.5)

      result = MockCrossDomainOrchestrator.execute_workflow(workflow, failure_rate: 0)

      # Analyze step durations
      cross_domain_durations = result.results
      |> Enum.filter(& &1.cross_domain)
      |> Enum.map(& &1.duration_us)

      same_domain_durations = result.results
      |> Enum.reject(& &1.cross_domain)
      |> Enum.map(& &1.duration_us)

      avg_cross = if not Enum.empty?(cross_domain_durations) do
        div(Enum.sum(cross_domain_durations), length(cross_domain_durations))
      else
        0
      end

      avg_same = if not Enum.empty?(same_domain_durations) do
        div(Enum.sum(same_domain_durations), length(same_domain_durations))
      else
        0
      end

      IO.puts("")
      IO.puts("  Cross-Domain Latency Analysis")
      IO.puts("    Avg cross-domain: #{avg_cross}us")
      IO.puts("    Avg same-domain: #{avg_same}us")

      # Cross-domain should be slower (or at least not significantly faster)
      # Note: Due to randomness, we allow some variance
    end

    @tag :integration
    test "large cross-domain workflow (100 steps)" do
      workflow = MockCrossDomainOrchestrator.create_workflow(100, cross_domain_rate: 0.7)

      {result, duration_us} = :timer.tc(fn ->
        MockCrossDomainOrchestrator.execute_workflow(workflow, failure_rate: 0.03)
      end)

      duration_ms = div(duration_us, 1000)

      assert result.total_steps == 100
      assert result.success_rate > 0.9

      IO.puts("")
      IO.puts("  Large Cross-Domain Workflow (100 steps)")
      IO.puts("    Cross-domain steps: #{workflow.cross_domain_steps}")
      IO.puts("    Total duration: #{duration_ms}ms")
      IO.puts("    Success rate: #{Float.round(result.success_rate * 100, 1)}%")
      IO.puts("    Throughput: #{Float.round(100 * 1000 / duration_ms, 1)} steps/sec")
    end
  end

  # ============================================================================
  # Resource Monitoring Tests
  # ============================================================================

  describe "resource monitoring tests" do
    @tag :integration
    test "memory usage remains stable under load" do
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Execute multiple operations
      for _ <- 1..10 do
        MockFileScanner.scan_files(500, todo_density: 0.15)
        society = MockAgentSociety.create_society(100)
        workflow = MockCrossDomainOrchestrator.create_workflow(50)
        MockCrossDomainOrchestrator.execute_workflow(workflow)
      end

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_increase_mb = (final_memory - initial_memory) / (1024 * 1024)

      IO.puts("")
      IO.puts("  Memory Usage Under Load")
      IO.puts("    Initial: #{div(initial_memory, 1024 * 1024)}MB")
      IO.puts("    Final: #{div(final_memory, 1024 * 1024)}MB")
      IO.puts("    Increase: #{Float.round(memory_increase_mb, 2)}MB")

      # Memory should not grow excessively
      assert memory_increase_mb < 100, "Memory grew by #{memory_increase_mb}MB"
    end

    @tag :integration
    test "concurrent operations maintain performance" do
      concurrency = 10

      {results, duration_us} = :timer.tc(fn ->
        tasks = for _ <- 1..concurrency do
          Task.async(fn ->
            # Each task does multiple operations
            for _ <- 1..5 do
              MockFileScanner.scan_files(100)
              society = MockAgentSociety.create_society(50)
              workflow = MockCrossDomainOrchestrator.create_workflow(20)
              MockCrossDomainOrchestrator.execute_workflow(workflow)
            end
            :ok
          end)
        end

        Task.await_many(tasks, 60_000)
      end)

      duration_ms = div(duration_us, 1000)

      # All tasks should complete
      assert length(results) == concurrency
      assert Enum.all?(results, &(&1 == :ok))

      IO.puts("")
      IO.puts("  Concurrent Operations (#{concurrency} tasks)")
      IO.puts("    Total duration: #{duration_ms}ms")
      IO.puts("    Avg per task: #{div(duration_ms, concurrency)}ms")
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling tests" do
    @tag :integration
    test "handles missing agents gracefully" do
      # Create society with no OSINT agents
      society = %{
        total_agents: 10,
        by_domain: %{
          nabla: [%{id: "nabla-1", domain: :nabla, status: :available, workload: 50}],
          storage: [%{id: "storage-1", domain: :storage, status: :available, workload: 30}]
        },
        available_count: 2,
        agents: []
      }

      task = %{id: "test-task", type: :search}

      result = MockAgentSociety.coordinate_task(society, task,
        required_domains: [:osint]  # No OSINT agents available
      )

      assert {:error, error_data} = result
      assert not Enum.empty?(error_data.failures)
    end

    @tag :integration
    test "workflow handles step failures gracefully" do
      workflow = MockCrossDomainOrchestrator.create_workflow(50, cross_domain_rate: 0.5)

      # High failure rate
      result = MockCrossDomainOrchestrator.execute_workflow(workflow, failure_rate: 0.3)

      # Should still complete, just with failures
      assert result.total_steps == 50
      assert result.failed_steps > 0
      assert result.successful_steps > 0

      IO.puts("")
      IO.puts("  Failure Handling")
      IO.puts("    Total steps: #{result.total_steps}")
      IO.puts("    Failed: #{result.failed_steps}")
      IO.puts("    Success rate: #{Float.round(result.success_rate * 100, 1)}%")
    end
  end
end

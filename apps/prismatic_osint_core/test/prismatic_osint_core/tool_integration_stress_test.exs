defmodule PrismaticOsintCore.ToolIntegrationStressTest do
  @moduledoc """
  Large-scale integration stress testing for all 127 OSINT tools.

  This test suite validates production readiness through:
  - Bulk tool discovery and validation
  - Large-scale concurrent execution
  - System resource management under load
  - Error rate analysis across all tools
  - Performance degradation detection
  - Registry scalability validation
  - Memory leak detection
  - Tool ecosystem health monitoring

  Implements stress testing patterns for NO MERCY, NO DOUBTS production readiness.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRegistry, ToolExecutor, ToolRunStore, RateLimiter}

  # Requires full platform with all tools and infrastructure
  @moduletag :requires_platform
  # 15 minutes for stress testing
  @moduletag timeout: 900_000

  setup_all do
    # Start all required processes with production configuration
    unless GenServer.whereis(ToolRegistry) do
      start_supervised!(ToolRegistry)
    end

    unless GenServer.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    unless GenServer.whereis(ToolRunStore) do
      start_supervised!(ToolRunStore)
    end

    # Allow full tool discovery
    Process.sleep(500)
    {:ok, tools} = ToolRegistry.list_tools()

    # Prepare test data structures
    tools_by_category = Enum.group_by(tools, fn {_mod, config} -> config.category end)

    free_tools =
      Enum.filter(tools, fn {_mod, config} ->
        not Map.get(config, :requires_auth, false)
      end)

    %{
      tools: tools,
      tools_by_category: tools_by_category,
      free_tools: free_tools,
      total_tool_count: length(tools)
    }
  end

  describe "large-scale discovery stress testing" do
    @tag :discovery_stress
    test "127+ tool discovery performance under repeated load", %{
      tools: tools,
      total_tool_count: total_tool_count
    } do
      # Verify we have the expected number of tools
      assert total_tool_count >= 127,
             "Expected 127+ tools, discovered #{total_tool_count}"

      # Stress test registry operations with repeated calls
      discovery_times =
        for attempt <- 1..50 do
          {time_us, {:ok, discovered_tools}} = :timer.tc(&ToolRegistry.list_tools/0)

          assert length(discovered_tools) == total_tool_count,
                 "Tool count inconsistent on attempt #{attempt}: #{length(discovered_tools)} vs #{total_tool_count}"

          time_us
        end

      # Performance analysis
      avg_time = Enum.sum(discovery_times) / length(discovery_times)
      max_time = Enum.max(discovery_times)
      min_time = Enum.min(discovery_times)

      # Registry must stay fast under load
      assert avg_time < 5000, "Average discovery time #{avg_time}μs > 5ms limit"
      assert max_time < 15000, "Max discovery time #{max_time}μs > 15ms limit"
      assert min_time < 2000, "Min discovery time #{min_time}μs > 2ms (caching issue?)"

      # Verify consistency
      variance = calculate_variance(discovery_times)
      assert variance < 10_000_000, "Discovery time variance too high: #{variance}"
    end

    @tag :search_stress
    test "search performance with all 127 tools under load", %{tools: tools} do
      # Extract all unique words from tool names and descriptions
      search_terms = extract_search_terms(tools)

      # Stress test search with multiple concurrent searchers
      search_tasks =
        for worker_id <- 1..8 do
          Task.async(fn ->
            worker_times =
              for _attempt <- 1..20 do
                term = Enum.random(search_terms)
                {time_us, {:ok, _results}} = :timer.tc(&ToolRegistry.search_tools/1, [term])
                time_us
              end

            %{
              worker_id: worker_id,
              search_times: worker_times,
              avg_time: Enum.sum(worker_times) / length(worker_times),
              max_time: Enum.max(worker_times)
            }
          end)
        end

      search_results = Task.await_many(search_tasks, 60_000)

      # Analyze search performance across all workers
      for result <- search_results do
        assert result.avg_time < 25_000,
               "Worker #{result.worker_id} average search time #{result.avg_time}μs > 25ms"

        assert result.max_time < 50_000,
               "Worker #{result.worker_id} max search time #{result.max_time}μs > 50ms"
      end

      # Verify search result consistency
      verification_term = hd(search_terms)
      {:ok, baseline_results} = ToolRegistry.search_tools(verification_term)

      for _check <- 1..10 do
        {:ok, check_results} = ToolRegistry.search_tools(verification_term)

        assert length(check_results) == length(baseline_results),
               "Search result count inconsistent for '#{verification_term}'"
      end
    end

    @tag :category_stress
    test "category filtering performance with all tool categories", %{
      tools_by_category: tools_by_category
    } do
      categories = Map.keys(tools_by_category)

      # Stress test each category filter
      category_performance =
        for category <- categories do
          filter_times =
            for _attempt <- 1..30 do
              {time_us, {:ok, _results}} =
                :timer.tc(&ToolRegistry.filter_tools/1, [%{category: category}])

              time_us
            end

          expected_count = length(Map.get(tools_by_category, category, []))
          {:ok, actual_results} = ToolRegistry.filter_tools(%{category: category})

          assert length(actual_results) == expected_count,
                 "Category #{category} filter returned #{length(actual_results)} tools, expected #{expected_count}"

          %{
            category: category,
            tool_count: expected_count,
            avg_filter_time: Enum.sum(filter_times) / length(filter_times),
            max_filter_time: Enum.max(filter_times)
          }
        end

      # Validate category filter performance
      for perf <- category_performance do
        assert perf.avg_filter_time < 8000,
               "Category #{perf.category} avg filter time #{perf.avg_filter_time}μs > 8ms"

        assert perf.max_filter_time < 20000,
               "Category #{perf.category} max filter time #{perf.max_filter_time}μs > 20ms"
      end
    end
  end

  describe "concurrent execution stress testing" do
    @tag :concurrent_stress
    test "massive concurrent tool execution load", %{free_tools: free_tools} do
      # Select subset of free tools for stress testing
      test_tools = Enum.take(free_tools, 10)

      # Launch many concurrent executions
      execution_tasks =
        for worker_id <- 1..20 do
          Task.async(fn ->
            {_module, config} = Enum.random(test_tools)
            test_input = generate_stress_test_input(config)

            start_time = System.monotonic_time(:millisecond)

            result =
              case ToolExecutor.execute_sync(config.slug, test_input, %{},
                     timeout: 45_000,
                     user_id: "stress_test_#{worker_id}"
                   ) do
                {:ok, run} ->
                  %{
                    status: :success,
                    tool: config.slug,
                    execution_status: run.status,
                    run_id: run.id
                  }

                {:error, reason} ->
                  %{status: :error, tool: config.slug, reason: reason}
              end

            end_time = System.monotonic_time(:millisecond)

            Map.merge(result, %{
              worker_id: worker_id,
              total_time: end_time - start_time
            })
          end)
        end

      # Collect all results
      execution_results = Task.await_many(execution_tasks, 120_000)

      # Analyze execution patterns
      successful_executions = Enum.count(execution_results, &(&1.status == :success))
      failed_executions = Enum.count(execution_results, &(&1.status == :error))

      # Success rate analysis
      total_executions = length(execution_results)
      success_rate = successful_executions / total_executions

      assert success_rate > 0.7,
             "Success rate #{success_rate} below 70% threshold (#{successful_executions}/#{total_executions})"

      # Analyze failure patterns
      failure_reasons =
        execution_results
        |> Enum.filter(&(&1.status == :error))
        |> Enum.group_by(& &1.reason)
        |> Enum.map(fn {reason, failures} -> {reason, length(failures)} end)

      # Rate limiting should be most common failure
      rate_limited_failures =
        Enum.count(execution_results, fn result ->
          result.status == :error and result.reason == :rate_limited
        end)

      if failed_executions > 0 do
        assert rate_limited_failures >= failed_executions / 2,
               "Expected rate limiting to be primary failure cause, got: #{inspect(failure_reasons)}"
      end

      # Performance analysis for successful executions
      successful_times =
        execution_results
        |> Enum.filter(&(&1.status == :success))
        |> Enum.map(& &1.total_time)

      if length(successful_times) > 0 do
        avg_execution_time = Enum.sum(successful_times) / length(successful_times)
        max_execution_time = Enum.max(successful_times)

        assert avg_execution_time < 30_000,
               "Average execution time #{avg_execution_time}ms > 30s under load"

        assert max_execution_time < 60_000,
               "Max execution time #{max_execution_time}ms > 60s under load"
      end
    end

    @tag :memory_stress
    test "memory usage stability under sustained execution load" do
      # Baseline memory measurement
      :erlang.garbage_collect()
      Process.sleep(200)
      baseline_memory = :erlang.memory(:total)

      # Execute sustained load
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      test_tools = Enum.take(free_tools, 5)

      # Run multiple waves of execution
      for wave <- 1..5 do
        wave_tasks =
          for {_module, config} <- test_tools do
            Task.async(fn ->
              test_input = generate_stress_test_input(config)

              case ToolExecutor.execute_sync(config.slug, test_input, %{},
                     timeout: 20_000,
                     user_id: "memory_stress_#{wave}"
                   ) do
                {:ok, _run} -> :success
                {:error, _reason} -> :error
              end
            end)
          end

        Task.await_many(wave_tasks, 30_000)

        # Check memory after each wave
        :erlang.garbage_collect()
        Process.sleep(100)
        current_memory = :erlang.memory(:total)
        memory_growth = current_memory - baseline_memory

        assert memory_growth < 100_000_000,
               "Excessive memory growth after wave #{wave}: #{div(memory_growth, 1_000_000)}MB"
      end

      # Final memory check
      :erlang.garbage_collect()
      Process.sleep(500)
      final_memory = :erlang.memory(:total)
      total_growth = final_memory - baseline_memory

      assert total_growth < 150_000_000,
             "Total memory growth #{div(total_growth, 1_000_000)}MB exceeds 150MB limit"
    end

    @tag :resource_stress
    test "system resource management under extreme load" do
      # Monitor process count before test
      initial_process_count = :erlang.system_info(:process_count)

      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      # Execute extreme concurrent load
      extreme_tasks =
        for batch <- 1..4 do
          for {_module, config} <- Enum.take(free_tools, 8) do
            Task.async(fn ->
              test_input = generate_stress_test_input(config)

              case ToolExecutor.execute_sync(config.slug, test_input, %{},
                     timeout: 15_000,
                     user_id: "extreme_stress_#{batch}"
                   ) do
                {:ok, _run} ->
                  %{batch: batch, status: :success, tool: config.slug}

                {:error, reason} ->
                  %{batch: batch, status: :error, tool: config.slug, reason: reason}
              end
            end)
          end
        end
        |> List.flatten()

      extreme_results = Task.await_many(extreme_tasks, 60_000)

      # Check process count after load
      final_process_count = :erlang.system_info(:process_count)
      process_growth = final_process_count - initial_process_count

      # Should not accumulate too many processes
      assert process_growth < 100,
             "Process count grew by #{process_growth} (potential process leak)"

      # Analyze extreme load results
      extreme_successes = Enum.count(extreme_results, &(&1.status == :success))
      extreme_total = length(extreme_results)
      extreme_success_rate = extreme_successes / extreme_total

      # Should maintain some level of functionality under extreme load
      assert extreme_success_rate > 0.5,
             "Extreme load success rate #{extreme_success_rate} below 50% threshold"

      # Check task supervisor health
      supervisor_children = DynamicSupervisor.count_children(PrismaticOsintCore.TaskSupervisor)

      assert supervisor_children.active <= 5,
             "Task supervisor has #{supervisor_children.active} active children after stress test"
    end
  end

  describe "error rate analysis across all tools" do
    @tag :error_analysis
    test "comprehensive error pattern analysis across tool categories", %{
      tools_by_category: tools_by_category
    } do
      category_error_patterns =
        for {category, category_tools} <- tools_by_category do
          # Test subset of each category
          test_tools = Enum.take(category_tools, min(5, length(category_tools)))

          category_results =
            for {_module, config} <- test_tools do
              test_input = generate_stress_test_input(config)

              case ToolExecutor.execute_sync(config.slug, test_input, %{},
                     timeout: 25_000,
                     user_id: "error_analysis"
                   ) do
                {:ok, run} ->
                  %{
                    tool: config.slug,
                    category: category,
                    status: :success,
                    execution_status: run.status,
                    requires_auth: Map.get(config, :requires_auth, false)
                  }

                {:error, reason} ->
                  %{
                    tool: config.slug,
                    category: category,
                    status: :error,
                    reason: reason,
                    requires_auth: Map.get(config, :requires_auth, false)
                  }
              end
            end

          # Analyze patterns within category
          successes = Enum.count(category_results, &(&1.status == :success))
          total_tests = length(category_results)

          error_types =
            category_results
            |> Enum.filter(&(&1.status == :error))
            |> Enum.group_by(& &1.reason)

          %{
            category: category,
            total_tools_tested: total_tests,
            success_count: successes,
            success_rate: if(total_tests > 0, do: successes / total_tests, else: 0),
            error_patterns: error_types
          }
        end

      # Validate category-specific patterns
      for pattern <- category_error_patterns do
        # Czech tools should have higher success rate (free government APIs)
        if pattern.category == :czech and pattern.total_tools_tested > 0 do
          assert pattern.success_rate > 0.6,
                 "Czech tools success rate #{pattern.success_rate} below 60%"
        end

        # Global tools may have lower success due to auth requirements
        if pattern.category == :global and pattern.total_tools_tested > 0 do
          assert pattern.success_rate > 0.3,
                 "Global tools success rate #{pattern.success_rate} below 30%"
        end

        # Universal tools should be highly reliable
        if pattern.category == :universal and pattern.total_tools_tested > 0 do
          assert pattern.success_rate > 0.8,
                 "Universal tools success rate #{pattern.success_rate} below 80%"
        end
      end

      # Overall error pattern analysis
      total_tests_across_categories =
        Enum.sum(Enum.map(category_error_patterns, & &1.total_tools_tested))

      total_successes_across_categories =
        Enum.sum(Enum.map(category_error_patterns, & &1.success_count))

      if total_tests_across_categories > 0 do
        overall_success_rate = total_successes_across_categories / total_tests_across_categories

        assert overall_success_rate > 0.5,
               "Overall success rate #{overall_success_rate} across all categories below 50%"
      end
    end
  end

  describe "registry scalability validation" do
    @tag :scalability
    test "registry performance under high query load" do
      # Simulate high query load from multiple clients
      query_tasks =
        for client_id <- 1..15 do
          Task.async(fn ->
            client_times =
              for _query <- 1..40 do
                operation = Enum.random([:list_tools, :search_tools, :get_tool, :filter_tools])

                {time_us, _result} =
                  case operation do
                    :list_tools ->
                      :timer.tc(&ToolRegistry.list_tools/0)

                    :search_tools ->
                      term = Enum.random(["business", "ip", "domain", "email", "registry"])
                      :timer.tc(&ToolRegistry.search_tools/1, [term])

                    :get_tool ->
                      {:ok, tools} = ToolRegistry.list_tools()

                      if length(tools) > 0 do
                        {_mod, config} = Enum.random(tools)
                        :timer.tc(&ToolRegistry.get_tool/1, [config.slug])
                      else
                        {0, {:error, :no_tools}}
                      end

                    :filter_tools ->
                      category = Enum.random([:czech, :global, :sanctions, :eu])
                      :timer.tc(&ToolRegistry.filter_tools/1, [%{category: category}])
                  end

                {operation, time_us}
              end

            %{
              client_id: client_id,
              operation_times: client_times,
              avg_time:
                client_times |> Enum.map(&elem(&1, 1)) |> Enum.sum() |> div(length(client_times))
            }
          end)
        end

      query_results = Task.await_many(query_tasks, 120_000)

      # Analyze registry performance under load
      for result <- query_results do
        assert result.avg_time < 12_000,
               "Client #{result.client_id} average query time #{result.avg_time}μs > 12ms under load"
      end

      # Check for performance degradation patterns
      all_operation_times =
        query_results
        |> Enum.flat_map(& &1.operation_times)
        |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

      for {operation, times} <- all_operation_times do
        avg_time = Enum.sum(times) / length(times)
        max_time = Enum.max(times)

        case operation do
          :list_tools ->
            assert avg_time < 8000, "list_tools avg #{avg_time}μs > 8ms under high load"
            assert max_time < 25000, "list_tools max #{max_time}μs > 25ms under high load"

          :search_tools ->
            assert avg_time < 15000, "search_tools avg #{avg_time}μs > 15ms under high load"
            assert max_time < 50000, "search_tools max #{max_time}μs > 50ms under high load"

          :get_tool ->
            assert avg_time < 3000, "get_tool avg #{avg_time}μs > 3ms under high load"
            assert max_time < 10000, "get_tool max #{max_time}μs > 10ms under high load"

          :filter_tools ->
            assert avg_time < 10000, "filter_tools avg #{avg_time}μs > 10ms under high load"
            assert max_time < 30000, "filter_tools max #{max_time}μs > 30ms under high load"
        end
      end
    end
  end

  # Helper functions for stress testing

  defp extract_search_terms(tools) do
    all_text =
      tools
      |> Enum.flat_map(fn {_mod, config} ->
        [config.name | Map.get(config, :tags, [])]
      end)
      |> Enum.map(&String.downcase/1)
      |> Enum.flat_map(&String.split(&1, ~r/\s+/))
      |> Enum.filter(&(String.length(&1) > 2))
      |> Enum.uniq()

    # Add some common OSINT terms
    common_terms = [
      "business",
      "ip",
      "domain",
      "email",
      "registry",
      "company",
      "search",
      "intel",
      "data"
    ]

    Enum.uniq(all_text ++ common_terms)
  end

  defp generate_stress_test_input(config) do
    # Generate realistic test data based on tool category
    case config.category do
      :czech ->
        czech_queries = ["Navigara", "ABB", "ČEZ", "ŠKODA AUTO", "O2"]
        %{query: Enum.random(czech_queries)}

      :global ->
        global_queries = ["8.8.8.8", "google.com", "microsoft.com", "amazon.com", "facebook.com"]
        %{query: Enum.random(global_queries)}

      :sanctions ->
        sanction_queries = ["Test Entity", "Example Corp", "Sample Company", "Demo Organization"]
        %{query: Enum.random(sanction_queries)}

      :universal ->
        emails = ["test@example.com", "user@domain.com", "info@company.org"]
        %{email: Enum.random(emails)}

      _ ->
        generic_queries = ["test query", "example search", "sample data", "demo input"]
        %{query: Enum.random(generic_queries)}
    end
  end

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    squared_diffs = Enum.map(values, fn x -> :math.pow(x - mean, 2) end)
    Enum.sum(squared_diffs) / length(values)
  end
end

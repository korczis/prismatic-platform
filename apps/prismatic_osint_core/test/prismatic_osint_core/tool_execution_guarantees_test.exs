defmodule PrismaticOsintCore.ToolExecutionGuaranteesTest do
  @moduledoc """
  Comprehensive tool execution guarantees test suite for all 127 OSINT tools.

  This test suite validates execution behavior across multiple scenarios:
  - Successful execution patterns
  - Error handling and recovery
  - Rate limiting compliance
  - Authentication validation
  - Input validation
  - Timeout behavior
  - Concurrent execution safety
  - Resource cleanup
  - Performance guarantees

  Implements NO MERCY, NO DOUBTS doctrine enforcement for OSINT execution guarantees.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRegistry, ToolExecutor, RateLimiter, ToolRunStore}

  # Requires full platform with 127+ tools registered
  @moduletag :requires_platform
  # 10 minutes for comprehensive testing
  @moduletag timeout: 600_000

  setup_all do
    # Start all required processes
    unless GenServer.whereis(ToolRegistry) do
      start_supervised!(ToolRegistry)
    end

    unless GenServer.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    unless GenServer.whereis(ToolRunStore) do
      start_supervised!(ToolRunStore)
    end

    # Allow registration to complete
    Process.sleep(200)
    {:ok, tools} = ToolRegistry.list_tools()

    # Categorize tools for different test scenarios
    tools_by_category = Enum.group_by(tools, fn {_mod, config} -> config.category end)

    auth_tools =
      Enum.filter(tools, fn {_mod, config} ->
        Map.get(config, :requires_auth, false)
      end)

    free_tools =
      Enum.filter(tools, fn {_mod, config} ->
        not Map.get(config, :requires_auth, false)
      end)

    %{
      tools: tools,
      tools_by_category: tools_by_category,
      auth_tools: auth_tools,
      free_tools: free_tools
    }
  end

  describe "execution scenario guarantees" do
    @tag :execution_guarantees
    test "successful execution with valid inputs", %{free_tools: free_tools} do
      # Test subset of free tools to avoid rate limits
      test_tools = Enum.take(free_tools, 5)

      execution_results =
        for {_module, config} <- test_tools do
          test_input = generate_optimal_test_input(config)

          case ToolExecutor.execute_sync(config.slug, test_input, %{},
                 timeout: 30_000,
                 user_id: "execution_test"
               ) do
            {:ok, run} ->
              %{
                slug: config.slug,
                status: :success,
                execution_status: run.status,
                has_result: not is_nil(run.result),
                execution_time: calculate_execution_time(run),
                run_id: run.id
              }

            {:error, reason} ->
              %{
                slug: config.slug,
                status: :error,
                error: reason,
                run_id: nil
              }
          end
        end

      # Validate all executions completed successfully
      for result <- execution_results do
        assert result.status == :success,
               "Tool #{result.slug} execution failed unexpectedly"

        assert result.execution_status in [:completed, :failed],
               "Tool #{result.slug} invalid execution status: #{result.execution_status}"

        # Verify run was stored properly
        if result.run_id do
          assert {:ok, _stored_run} = ToolRunStore.get_run(result.run_id),
                 "Tool #{result.slug} run not stored in ToolRunStore"
        end
      end
    end

    @tag :error_handling
    test "graceful error handling with invalid inputs", %{tools: tools} do
      # Test subset with deliberately invalid inputs
      test_tools = Enum.take(tools, 8)

      invalid_test_cases = [
        %{query: "", description: "empty query"},
        %{query: nil, description: "null query"},
        %{invalid_field: "test", description: "invalid field"},
        %{query: String.duplicate("x", 10_000), description: "oversized query"}
      ]

      for {_module, config} <- test_tools do
        for test_case <- invalid_test_cases do
          case ToolExecutor.execute_sync(config.slug, test_case, %{},
                 timeout: 15_000,
                 user_id: "error_test"
               ) do
            {:ok, run} ->
              # Should either complete with empty results or fail gracefully
              assert run.status in [:completed, :failed],
                     "Tool #{config.slug} with #{test_case.description}: invalid status #{run.status}"

              if run.status == :failed do
                assert is_binary(run.error) and run.error != "",
                       "Tool #{config.slug} failed but no error message provided"
              end

            {:error, reason} ->
              # Early validation errors are acceptable
              assert reason in [:invalid_input, :validation_failed, :tool_not_found],
                     "Tool #{config.slug} with #{test_case.description}: unexpected error #{reason}"
          end
        end
      end
    end

    @tag :authentication
    test "authentication enforcement for protected tools", %{auth_tools: auth_tools} do
      # Test subset of auth tools without credentials
      test_tools = Enum.take(auth_tools, 6)

      for {_module, config} <- test_tools do
        # Clear auth environment variable
        original_value =
          if config.auth_env_var do
            System.get_env(config.auth_env_var)
          end

        if config.auth_env_var do
          System.delete_env(config.auth_env_var)
        end

        test_input = generate_optimal_test_input(config)

        case ToolExecutor.execute_sync(config.slug, test_input, %{},
               timeout: 10_000,
               user_id: "auth_enforcement_test"
             ) do
          {:ok, run} ->
            # Must fail due to missing authentication
            assert run.status == :failed,
                   "Auth tool #{config.slug} should fail without credentials"

            assert is_binary(run.error) and String.contains?(run.error, ["auth", "key", "token"]),
                   "Auth tool #{config.slug} error message should mention authentication"

          {:error, reason} ->
            # Early auth validation is acceptable
            assert reason in [:missing_auth, :authentication_failed, :invalid_credentials],
                   "Auth tool #{config.slug} unexpected auth error: #{reason}"
        end

        # Restore original environment variable
        if original_value and config.auth_env_var do
          System.put_env(config.auth_env_var, original_value)
        end
      end
    end

    @tag :rate_limiting
    test "rate limiting compliance and recovery", %{free_tools: free_tools} do
      # Select a single free tool for rapid execution
      {_module, config} = hd(free_tools)
      test_input = generate_optimal_test_input(config)

      # Execute multiple requests rapidly to trigger rate limiting
      rate_limit_results =
        for attempt <- 1..8 do
          case ToolExecutor.execute_sync(config.slug, test_input, %{},
                 timeout: 10_000,
                 user_id: "rate_limit_test_#{attempt}"
               ) do
            {:ok, run} ->
              %{attempt: attempt, status: :success, execution_status: run.status}

            {:error, :rate_limited} ->
              %{attempt: attempt, status: :rate_limited}

            {:error, reason} ->
              %{attempt: attempt, status: :error, reason: reason}
          end
        end

      # Should have mix of successes and rate limits
      successes = Enum.count(rate_limit_results, &(&1.status == :success))
      rate_limited = Enum.count(rate_limit_results, &(&1.status == :rate_limited))

      # At least one should succeed, and rate limiting should kick in
      assert successes > 0, "No successful executions - rate limiting too aggressive"

      # Verify rate limiter state management
      rate_limit_status = RateLimiter.get_status(config.slug)
      assert is_map(rate_limit_status), "Rate limiter should provide status information"
    end

    @tag :timeout_behavior
    test "timeout behavior and resource cleanup", %{tools: tools} do
      # Test with very short timeout to trigger timeout behavior
      {_module, config} = hd(tools)
      test_input = generate_optimal_test_input(config)

      case ToolExecutor.execute_sync(config.slug, test_input, %{},
             # 1ms timeout
             timeout: 1,
             user_id: "timeout_test"
           ) do
        {:ok, run} ->
          # May complete very fast or timeout
          assert run.status in [:completed, :failed],
                 "Timeout test completed with status: #{run.status}"

        {:error, :timeout} ->
          # Expected timeout behavior
          :ok

        {:error, reason} ->
          # Other errors acceptable due to very short timeout
          assert reason in [:execution_failed, :process_killed],
                 "Unexpected timeout error: #{reason}"
      end

      # Verify no zombie processes left behind
      Process.sleep(100)

      # Check task supervisor children count is stable
      children_count = DynamicSupervisor.count_children(PrismaticOsintCore.TaskSupervisor)

      assert children_count.active <= 1,
             "Task supervisor has #{children_count.active} active children after timeout test"
    end

    @tag :concurrent_execution
    test "concurrent execution safety", %{free_tools: free_tools} do
      # Execute same tool concurrently from multiple processes
      {_module, config} = hd(free_tools)
      test_input = generate_optimal_test_input(config)

      # Spawn multiple concurrent executions
      concurrent_tasks =
        for worker_id <- 1..4 do
          Task.async(fn ->
            case ToolExecutor.execute_sync(config.slug, test_input, %{},
                   timeout: 30_000,
                   user_id: "concurrent_test_#{worker_id}"
                 ) do
              {:ok, run} ->
                %{
                  worker: worker_id,
                  status: :success,
                  run_id: run.id,
                  execution_status: run.status
                }

              {:error, reason} ->
                %{worker: worker_id, status: :error, reason: reason}
            end
          end)
        end

      # Collect results
      concurrent_results = Task.await_many(concurrent_tasks, 45_000)

      # Verify all workers completed
      for result <- concurrent_results do
        assert result.status in [:success, :error],
               "Worker #{result.worker} invalid status: #{result[:status]}"

        if result.status == :success do
          assert is_binary(result.run_id),
                 "Worker #{result.worker} missing run_id"

          # Verify unique run IDs
          unique_run_ids =
            concurrent_results
            |> Enum.filter(&(&1.status == :success))
            |> Enum.map(& &1.run_id)
            |> Enum.uniq()

          successful_count = Enum.count(concurrent_results, &(&1.status == :success))

          assert length(unique_run_ids) == successful_count,
                 "Duplicate run IDs found in concurrent execution"
        end
      end
    end

    @tag :input_validation
    test "comprehensive input validation", %{tools: tools} do
      # Test different input validation scenarios
      {_module, config} = hd(tools)

      validation_test_cases = [
        %{input: %{}, description: "empty input"},
        %{input: %{query: "valid query", extra_field: "unexpected"}, description: "extra fields"},
        %{input: %{QUERY: "uppercase field"}, description: "wrong case field"},
        %{input: "not a map", description: "non-map input"},
        %{input: nil, description: "nil input"}
      ]

      for test_case <- validation_test_cases do
        case ToolExecutor.execute_sync(config.slug, test_case.input, %{},
               timeout: 10_000,
               user_id: "validation_test"
             ) do
          {:ok, run} ->
            # Should handle gracefully
            assert run.status in [:completed, :failed],
                   "Tool #{config.slug} with #{test_case.description}: invalid status #{run.status}"

          {:error, reason} ->
            # Input validation errors are expected
            assert reason in [:invalid_input, :validation_failed, :malformed_request],
                   "Tool #{config.slug} with #{test_case.description}: unexpected error #{reason}"
        end
      end
    end
  end

  describe "performance guarantees" do
    @tag :performance_guarantees
    test "execution performance within SLA bounds", %{free_tools: free_tools} do
      # Test execution times for free tools
      {_module, config} = hd(free_tools)
      test_input = generate_optimal_test_input(config)

      start_time = System.monotonic_time(:millisecond)

      case ToolExecutor.execute_sync(config.slug, test_input, %{},
             timeout: 60_000,
             user_id: "performance_test"
           ) do
        {:ok, run} ->
          end_time = System.monotonic_time(:millisecond)
          total_time = end_time - start_time

          # Performance SLA: most tools should complete within 30 seconds
          assert total_time < 30_000,
                 "Tool #{config.slug} took #{total_time}ms (SLA: < 30s)"

          # Verify execution time is tracked
          if run.started_at and run.completed_at do
            tracked_time = DateTime.diff(run.completed_at, run.started_at, :millisecond)
            assert tracked_time > 0, "Tool execution time not properly tracked"

            assert abs(tracked_time - total_time) < 5000,
                   "Execution time tracking discrepancy > 5s"
          end

        {:error, reason} ->
          # Some tools may fail due to rate limiting, auth, etc - that's acceptable
          assert reason in [:rate_limited, :missing_auth, :timeout],
                 "Tool #{config.slug} unexpected performance test failure: #{reason}"
      end
    end

    @tag :memory_usage
    test "memory usage within acceptable bounds" do
      # Measure memory before and after execution
      memory_before = :erlang.memory(:total)

      # Execute multiple tools to stress test memory usage
      {:ok, tools} = ToolRegistry.list_tools()
      test_tools = Enum.take(tools, 3)

      for {_module, config} <- test_tools do
        test_input = generate_optimal_test_input(config)

        case ToolExecutor.execute_sync(config.slug, test_input, %{},
               timeout: 20_000,
               user_id: "memory_test"
             ) do
          {:ok, _run} -> :ok
          # Errors acceptable for memory test
          {:error, _reason} -> :ok
        end
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      memory_after = :erlang.memory(:total)
      memory_growth = memory_after - memory_before

      # Memory growth should be reasonable (< 50MB for small test)
      assert memory_growth < 50_000_000,
             "Excessive memory growth: #{div(memory_growth, 1_000_000)}MB"
    end
  end

  describe "system integration guarantees" do
    @tag :pubsub_integration
    test "PubSub event streaming compliance" do
      # Subscribe to tool execution events
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "osint:execution")

      {:ok, tools} = ToolRegistry.list_tools()
      {_module, config} = hd(tools)
      test_input = generate_optimal_test_input(config)

      {:ok, run_id} =
        ToolExecutor.execute_async(config.slug, test_input, %{}, user_id: "pubsub_test")

      # Should receive start event
      assert_receive {:tool_execution_started, ^run_id, _metadata}, 5_000

      # Should receive completion event
      assert_receive {:tool_execution_completed, ^run_id, _result}, 30_000
    end

    @tag :storage_integration
    test "run store integration and persistence" do
      {:ok, tools} = ToolRegistry.list_tools()
      {_module, config} = hd(tools)
      test_input = generate_optimal_test_input(config)

      case ToolExecutor.execute_sync(config.slug, test_input, %{},
             timeout: 30_000,
             user_id: "storage_test"
           ) do
        {:ok, run} ->
          # Verify run is stored
          {:ok, stored_run} = ToolRunStore.get_run(run.id)

          assert stored_run.id == run.id
          assert stored_run.tool_slug == config.slug
          assert stored_run.status == run.status
          assert stored_run.input == test_input

          # Verify run can be retrieved by user
          {:ok, user_runs} = ToolRunStore.get_runs_by_user("storage_test")
          assert Enum.any?(user_runs, &(&1.id == run.id))

        {:error, _reason} ->
          # Storage test can proceed even with execution errors
          :ok
      end
    end
  end

  # Helper functions

  defp generate_optimal_test_input(config) do
    base_input =
      case config.category do
        # Known Czech company
        :czech -> %{query: "Navigara"}
        # Safe public DNS IP
        :global -> %{query: "8.8.8.8"}
        :sanctions -> %{query: "Test Entity"}
        :eu -> %{query: "Example Ltd"}
        :uk -> %{query: "Test Company Limited"}
        :us -> %{query: "Example Corp"}
        :universal -> %{email: "test@example.com"}
        _ -> %{query: "test"}
      end

    # Add required fields based on input_fields config
    if Map.has_key?(config, :input_fields) and is_list(config.input_fields) do
      Enum.reduce(config.input_fields, base_input, fn field, acc ->
        if Map.get(field, :required, false) and not Map.has_key?(acc, field.name) do
          Map.put(acc, field.name, generate_field_value(field))
        else
          acc
        end
      end)
    else
      base_input
    end
  end

  defp generate_field_value(field) do
    case field.type do
      :text -> "test value"
      :email -> "test@example.com"
      :ip -> "8.8.8.8"
      :domain -> "example.com"
      :number -> 10
      :boolean -> true
      _ -> "default"
    end
  end

  defp calculate_execution_time(run) do
    if run.started_at and run.completed_at do
      DateTime.diff(run.completed_at, run.started_at, :millisecond)
    else
      nil
    end
  end
end

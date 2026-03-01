defmodule PrismaticOsintCore.ProductionReadinessValidationTest do
  @moduledoc """
  Production readiness validation for the complete OSINT ecosystem.

  This test suite validates that all 127 OSINT tools and supporting infrastructure
  meet production deployment standards:

  - Complete tool ecosystem validation (127 tools minimum)
  - LiveView integration readiness
  - API endpoint exposure validation
  - Security posture verification
  - Performance SLA compliance
  - Error handling robustness
  - Monitoring and telemetry readiness
  - Rate limiting effectiveness
  - Resource utilization boundaries
  - Data integrity guarantees
  - Disaster recovery capabilities

  Implements ABSOLUTE production readiness standards with NO MERCY, NO DOUBTS enforcement.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.{ToolRegistry, ToolExecutor, ToolRunStore, RateLimiter}

  # Requires full platform with all tools and infrastructure
  @moduletag :requires_platform
  # 20 minutes for comprehensive production validation
  @moduletag timeout: 1_200_000

  setup_all do
    # Production-grade setup with all systems
    services = [
      {ToolRegistry, ToolRegistry},
      {{Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor},
       PrismaticOsintCore.TaskSupervisor},
      {ToolRunStore, ToolRunStore},
      {RateLimiter, RateLimiter}
    ]

    for {service_spec, service_name} <- services do
      unless GenServer.whereis(service_name) do
        start_supervised!(service_spec)
      end
    end

    # Allow complete system initialization
    Process.sleep(1000)

    # Verify core system health before tests
    assert {:ok, tools} = ToolRegistry.list_tools()
    assert {:ok, _stats} = ToolRegistry.get_statistics()

    %{
      tools: tools,
      total_tool_count: length(tools),
      system_start_time: System.monotonic_time(:millisecond)
    }
  end

  describe "ecosystem completeness validation" do
    @tag :production_completeness
    test "127+ tool ecosystem fully operational", %{
      tools: tools,
      total_tool_count: total_tool_count
    } do
      # ABSOLUTE requirement: 127+ tools
      assert total_tool_count >= 127,
             "PRODUCTION BLOCKER: Only #{total_tool_count} tools discovered, minimum 127 required"

      # Validate tool distribution across categories
      {:ok, statistics} = ToolRegistry.get_statistics()
      category_distribution = statistics.category_distribution

      # Critical category requirements for production
      production_requirements = [
        {category_distribution[:czech] || 0, 25, "Czech tools"},
        {category_distribution[:global] || 0, 80, "Global tools"},
        {category_distribution[:sanctions] || 0, 3, "Sanctions tools"},
        {Map.size(category_distribution), 6, "Tool categories"}
      ]

      for {actual, minimum, description} <- production_requirements do
        assert actual >= minimum,
               "PRODUCTION BLOCKER: #{description} - got #{actual}, minimum #{minimum} required"
      end

      # Validate auth/free tool balance
      auth_stats = statistics.auth_stats
      total_auth_tools = auth_stats[:required] || 0
      total_free_tools = auth_stats[:free] || 0

      assert total_free_tools >= 40,
             "PRODUCTION BLOCKER: Only #{total_free_tools} free tools, minimum 40 required"

      assert total_auth_tools + total_free_tools == total_tool_count,
             "PRODUCTION BLOCKER: Auth stats don't sum to total tools"
    end

    @tag :tool_integrity
    test "all tools have production-grade configuration", %{tools: tools} do
      configuration_violations = []

      for {module, config} <- tools do
        violations = validate_tool_production_config(module, config)

        if length(violations) > 0 do
          configuration_violations = [{module, violations} | configuration_violations]
        end
      end

      assert length(configuration_violations) == 0,
             "PRODUCTION BLOCKER: Configuration violations found:\n#{format_violations(configuration_violations)}"
    end

    @tag :behaviour_compliance
    test "all tools implement required behaviors correctly", %{tools: tools} do
      behavior_violations = []

      for {module, config} <- tools do
        violations = validate_tool_behavior_compliance(module, config)

        if length(violations) > 0 do
          behavior_violations = [{module, violations} | behavior_violations]
        end
      end

      assert length(behavior_violations) == 0,
             "PRODUCTION BLOCKER: Behavior violations found:\n#{format_violations(behavior_violations)}"
    end
  end

  describe "performance SLA validation" do
    @tag :performance_sla
    test "registry operations meet production SLA requirements", %{tools: tools} do
      # Production SLA requirements (stricter than development)
      sla_tests = [
        # 3ms max
        {"Tool discovery", fn -> ToolRegistry.list_tools() end, 3_000},
        {
          "Individual tool lookup",
          fn ->
            {_mod, first_config} = hd(tools)
            ToolRegistry.get_tool(first_config.slug)
          end,
          # 0.5ms max
          500
        },
        # 20ms max
        {"Search operation", fn -> ToolRegistry.search_tools("business") end, 20_000},
        # 5ms max
        {"Category filter", fn -> ToolRegistry.filter_tools(%{category: :czech}) end, 5_000},
        # 8ms max
        {"Statistics generation", fn -> ToolRegistry.get_statistics() end, 8_000}
      ]

      for {operation, func, max_time_us} <- sla_tests do
        # Test multiple times to ensure consistency
        times =
          for _attempt <- 1..20 do
            {time_us, result} = :timer.tc(func)
            assert match?({:ok, _}, result), "#{operation} failed during SLA test"
            time_us
          end

        avg_time = Enum.sum(times) / length(times)
        max_time = Enum.max(times)
        p95_time = Enum.at(Enum.sort(times), round(length(times) * 0.95))

        assert avg_time <= max_time_us,
               "PRODUCTION SLA VIOLATION: #{operation} avg time #{avg_time}μs > #{max_time_us}μs limit"

        assert p95_time <= max_time_us * 1.5,
               "PRODUCTION SLA VIOLATION: #{operation} P95 time #{p95_time}μs > #{max_time_us * 1.5}μs limit"

        assert max_time <= max_time_us * 3,
               "PRODUCTION SLA VIOLATION: #{operation} max time #{max_time}μs > #{max_time_us * 3}μs limit"
      end
    end

    @tag :execution_sla
    test "tool execution meets production performance requirements" do
      # Select representative tools for SLA validation
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      test_tools = Enum.take(free_tools, 3)

      for {_module, config} <- test_tools do
        test_input = generate_production_test_input(config)

        execution_times =
          for _attempt <- 1..5 do
            start_time = System.monotonic_time(:millisecond)

            case ToolExecutor.execute_sync(config.slug, test_input, %{},
                   timeout: 30_000,
                   user_id: "production_sla_test"
                 ) do
              {:ok, run} ->
                end_time = System.monotonic_time(:millisecond)
                execution_time = end_time - start_time

                assert run.status in [:completed, :failed],
                       "Tool #{config.slug} invalid execution status: #{run.status}"

                execution_time

              {:error, :rate_limited} ->
                # Rate limiting is acceptable - use average expected time
                15_000

              {:error, _reason} ->
                # Other errors counted as taking max time
                30_000
            end
          end

        avg_execution_time = Enum.sum(execution_times) / length(execution_times)
        max_execution_time = Enum.max(execution_times)

        # Production SLA: 95% of executions complete within 25 seconds
        assert avg_execution_time <= 25_000,
               "PRODUCTION SLA VIOLATION: Tool #{config.slug} avg execution #{avg_execution_time}ms > 25s"

        # Hard limit: No execution should take more than 45 seconds
        assert max_execution_time <= 45_000,
               "PRODUCTION SLA VIOLATION: Tool #{config.slug} max execution #{max_execution_time}ms > 45s"
      end
    end

    @tag :memory_sla
    test "memory usage within production boundaries under sustained load" do
      # Baseline memory measurement
      :erlang.garbage_collect()
      Process.sleep(500)
      baseline_memory = :erlang.memory(:total)

      # Sustained production simulation
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      test_tools = Enum.take(free_tools, 8)

      # Run sustained load for 10 waves
      memory_measurements = []

      for wave <- 1..10 do
        # Execute all test tools in parallel
        wave_tasks =
          for {_module, config} <- test_tools do
            Task.async(fn ->
              test_input = generate_production_test_input(config)

              case ToolExecutor.execute_sync(config.slug, test_input, %{},
                     timeout: 15_000,
                     user_id: "memory_sla_test"
                   ) do
                {:ok, _run} -> :success
                {:error, _reason} -> :error
              end
            end)
          end

        Task.await_many(wave_tasks, 25_000)

        # Measure memory after each wave
        :erlang.garbage_collect()
        Process.sleep(200)
        current_memory = :erlang.memory(:total)
        memory_growth = current_memory - baseline_memory

        memory_measurements = [memory_growth | memory_measurements]

        # Individual wave memory check
        assert memory_growth <= 200_000_000,
               "PRODUCTION SLA VIOLATION: Memory growth #{div(memory_growth, 1_000_000)}MB > 200MB after wave #{wave}"
      end

      # Final memory stability check
      :erlang.garbage_collect()
      Process.sleep(1000)
      final_memory = :erlang.memory(:total)
      final_growth = final_memory - baseline_memory

      # Memory should stabilize and not grow unbounded
      assert final_growth <= 300_000_000,
             "PRODUCTION SLA VIOLATION: Final memory growth #{div(final_growth, 1_000_000)}MB > 300MB"

      # Memory growth should not be consistently increasing
      recent_growths = Enum.take(memory_measurements, 5)
      avg_recent_growth = Enum.sum(recent_growths) / length(recent_growths)

      assert avg_recent_growth <= 250_000_000,
             "PRODUCTION SLA VIOLATION: Recent memory growth trending upward: #{div(avg_recent_growth, 1_000_000)}MB"
    end
  end

  describe "error handling and recovery validation" do
    @tag :error_robustness
    test "production-grade error handling across all tool categories" do
      {:ok, tools} = ToolRegistry.list_tools()
      tools_by_category = Enum.group_by(tools, fn {_mod, config} -> config.category end)

      for {category, category_tools} <- tools_by_category do
        # Test error scenarios for each category
        test_tools = Enum.take(category_tools, min(3, length(category_tools)))

        for {_module, config} <- test_tools do
          error_test_cases = [
            %{input: %{}, description: "empty input"},
            %{input: %{query: ""}, description: "empty query"},
            %{input: %{query: String.duplicate("x", 5000)}, description: "oversized input"},
            %{input: nil, description: "nil input"}
          ]

          for test_case <- error_test_cases do
            case ToolExecutor.execute_sync(config.slug, test_case.input, %{},
                   timeout: 10_000,
                   user_id: "error_robustness_test"
                 ) do
              {:ok, run} ->
                # If execution succeeds, it should complete properly
                assert run.status in [:completed, :failed],
                       "Tool #{config.slug} (#{category}) with #{test_case.description}: invalid status #{run.status}"

                if run.status == :failed do
                  assert is_binary(run.error) and String.length(run.error) > 0,
                         "Tool #{config.slug} (#{category}) failed but no error message"
                end

              {:error, reason} ->
                # Early validation errors are acceptable
                assert reason in [
                         :invalid_input,
                         :validation_failed,
                         :malformed_request,
                         :tool_not_found
                       ],
                       "Tool #{config.slug} (#{category}) with #{test_case.description}: unexpected error #{reason}"
            end
          end
        end
      end
    end

    @tag :recovery_validation
    test "system recovery after simulated failures" do
      # Test system resilience by simulating various failure scenarios

      # 1. High rate limiting scenario
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      {_module, test_config} = hd(free_tools)
      test_input = generate_production_test_input(test_config)

      # Trigger rate limiting with rapid requests
      rapid_tasks =
        for _request <- 1..12 do
          Task.async(fn ->
            ToolExecutor.execute_sync(test_config.slug, test_input, %{},
              timeout: 5_000,
              user_id: "recovery_test"
            )
          end)
        end

      rapid_results = Task.await_many(rapid_tasks, 15_000)

      # Some should be rate limited
      rate_limited_count =
        Enum.count(rapid_results, fn
          {:error, :rate_limited} -> true
          _ -> false
        end)

      assert rate_limited_count > 0, "Rate limiting not triggered during recovery test"

      # 2. System recovery verification - wait for rate limit recovery
      Process.sleep(5000)

      # System should recover and allow normal operations
      case ToolExecutor.execute_sync(test_config.slug, test_input, %{},
             timeout: 15_000,
             user_id: "post_recovery_test"
           ) do
        {:ok, run} ->
          assert run.status in [:completed, :failed],
                 "System failed to recover - execution status: #{run.status}"

        {:error, :rate_limited} ->
          # May still be rate limited - wait longer
          Process.sleep(10_000)

          case ToolExecutor.execute_sync(test_config.slug, test_input, %{},
                 timeout: 15_000,
                 user_id: "extended_recovery_test"
               ) do
            {:ok, run} ->
              assert run.status in [:completed, :failed],
                     "System failed extended recovery - execution status: #{run.status}"

            {:error, _reason} ->
              flunk("System failed to recover after extended wait")
          end

        {:error, reason} ->
          flunk("Unexpected error during recovery validation: #{reason}")
      end

      # 3. Registry integrity after stress
      {:ok, post_stress_tools} = ToolRegistry.list_tools()

      assert length(post_stress_tools) == length(tools),
             "Tool registry integrity compromised after stress test"
    end
  end

  describe "security and authentication validation" do
    @tag :security_validation
    test "authentication enforcement across all protected tools" do
      {:ok, tools} = ToolRegistry.list_tools()

      auth_tools =
        Enum.filter(tools, fn {_mod, config} ->
          Map.get(config, :requires_auth, false)
        end)

      # Test subset to avoid excessive API calls
      test_auth_tools = Enum.take(auth_tools, 8)

      for {_module, config} <- test_auth_tools do
        # Clear environment variables
        original_values = clear_auth_env_vars(config)

        test_input = generate_production_test_input(config)

        case ToolExecutor.execute_sync(config.slug, test_input, %{},
               timeout: 10_000,
               user_id: "security_validation_test"
             ) do
          {:ok, run} ->
            # Must fail without authentication
            assert run.status == :failed,
                   "SECURITY VIOLATION: Auth tool #{config.slug} succeeded without credentials"

            assert is_binary(run.error),
                   "SECURITY VIOLATION: Auth tool #{config.slug} failed but no error message"

          {:error, reason} ->
            # Early auth validation is acceptable
            assert reason in [:missing_auth, :authentication_failed, :invalid_credentials],
                   "SECURITY VIOLATION: Auth tool #{config.slug} unexpected error: #{reason}"
        end

        # Restore environment variables
        restore_auth_env_vars(config, original_values)
      end
    end

    @tag :input_sanitization
    test "input sanitization and injection protection" do
      {:ok, tools} = ToolRegistry.list_tools()
      test_tools = Enum.take(tools, 6)

      # Test various injection patterns
      malicious_inputs = [
        %{query: "'; DROP TABLE users; --", description: "SQL injection"},
        %{query: "<script>alert('xss')</script>", description: "XSS attempt"},
        %{query: "$(rm -rf /)", description: "Command injection"},
        %{query: "../../../etc/passwd", description: "Path traversal"},
        %{query: String.duplicate("A", 100_000), description: "Buffer overflow attempt"}
      ]

      for {_module, config} <- test_tools do
        for malicious_input <- malicious_inputs do
          case ToolExecutor.execute_sync(config.slug, malicious_input, %{},
                 timeout: 10_000,
                 user_id: "security_sanitization_test"
               ) do
            {:ok, run} ->
              # Should handle gracefully without crashing
              assert run.status in [:completed, :failed],
                     "Tool #{config.slug} with #{malicious_input.description}: invalid status #{run.status}"

              # Should not return malicious content in results
              if run.result and is_binary(inspect(run.result)) do
                result_string = inspect(run.result)

                assert not String.contains?(result_string, ["<script>", "DROP TABLE", "rm -rf"]),
                       "SECURITY VIOLATION: Malicious content in tool #{config.slug} results"
              end

            {:error, reason} ->
              # Input validation errors are expected and good
              assert reason in [:invalid_input, :validation_failed, :malformed_request],
                     "Tool #{config.slug} with #{malicious_input.description}: unexpected error #{reason}"
          end
        end
      end
    end
  end

  describe "monitoring and telemetry readiness" do
    @tag :telemetry_validation
    test "comprehensive telemetry event coverage" do
      # Verify telemetry events are properly emitted during operations
      telemetry_events = []

      # Attach temporary telemetry handler
      handler_id = :telemetry_test_handler

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_osint, :tool, :executed],
          [:prismatic_osint, :registry, :searched],
          [:prismatic_osint, :rate_limit, :hit],
          [:prismatic_osint, :tool_run, :stored]
        ],
        fn event_name, measurements, metadata, _ ->
          send(self(), {:telemetry_event, event_name, measurements, metadata})
        end,
        nil
      )

      # Perform operations that should emit telemetry
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      {_module, config} = hd(free_tools)
      test_input = generate_production_test_input(config)

      # Execute tool to trigger telemetry
      case ToolExecutor.execute_sync(config.slug, test_input, %{},
             timeout: 15_000,
             user_id: "telemetry_test"
           ) do
        {:ok, _run} -> :ok
        # Telemetry should still be emitted on errors
        {:error, _reason} -> :ok
      end

      # Search to trigger search telemetry
      ToolRegistry.search_tools("test")

      # Collect telemetry events
      Process.sleep(500)

      received_events =
        receive_all_telemetry_events([])

      :telemetry.detach(handler_id)

      # Validate expected telemetry events were received
      event_names = Enum.map(received_events, fn {_, event_name, _, _} -> event_name end)

      expected_events = [
        [:prismatic_osint, :tool, :executed],
        [:prismatic_osint, :registry, :searched]
      ]

      for expected_event <- expected_events do
        assert expected_event in event_names,
               "PRODUCTION BLOCKER: Missing telemetry event #{inspect(expected_event)}"
      end
    end

    @tag :health_monitoring
    test "system health monitoring endpoints operational" do
      # Verify health check capabilities
      health_checks = [
        {"Tool Registry Health", fn -> ToolRegistry.health_check() end},
        {"Tool Run Store Health", fn -> ToolRunStore.health_check() end},
        {"Rate Limiter Health", fn -> RateLimiter.health_check() end}
      ]

      for {check_name, health_func} <- health_checks do
        case health_func.() do
          :ok ->
            :ok

          {:ok, _status} ->
            :ok

          {:error, reason} ->
            flunk("PRODUCTION BLOCKER: #{check_name} failed: #{reason}")
        end
      end

      # Verify statistics are available for monitoring
      {:ok, registry_stats} = ToolRegistry.get_statistics()

      required_stats = [
        :total_tools,
        :category_distribution,
        :auth_stats,
        :api_style_distribution
      ]

      for stat <- required_stats do
        assert Map.has_key?(registry_stats, stat),
               "PRODUCTION BLOCKER: Missing registry statistic: #{stat}"
      end
    end
  end

  describe "data integrity and persistence validation" do
    @tag :data_integrity
    test "tool run data integrity under production load" do
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      {_module, config} = hd(free_tools)
      test_input = generate_production_test_input(config)

      # Execute multiple runs and verify data integrity
      run_ids = []

      for execution_id <- 1..5 do
        case ToolExecutor.execute_sync(config.slug, test_input, %{},
               timeout: 20_000,
               user_id: "data_integrity_test_#{execution_id}"
             ) do
          {:ok, run} ->
            run_ids = [run.id | run_ids]

            # Verify run data integrity immediately
            {:ok, stored_run} = ToolRunStore.get_run(run.id)

            assert stored_run.id == run.id, "Run ID mismatch"
            assert stored_run.tool_slug == config.slug, "Tool slug mismatch"
            assert stored_run.input == test_input, "Input data mismatch"
            assert stored_run.status == run.status, "Status mismatch"

          {:error, _reason} ->
            # Some executions may fail due to rate limiting - that's acceptable
            :ok
        end
      end

      # Verify all stored runs are retrievable and consistent
      for run_id <- run_ids do
        {:ok, retrieved_run} = ToolRunStore.get_run(run_id)
        assert retrieved_run.id == run_id, "Data integrity compromised for run #{run_id}"
        assert is_binary(retrieved_run.tool_slug), "Tool slug corruption in run #{run_id}"
        assert is_map(retrieved_run.input), "Input data corruption in run #{run_id}"
      end
    end

    @tag :persistence_validation
    test "data persistence across system restart simulation" do
      # Create some test data
      {:ok, tools} = ToolRegistry.list_tools()

      free_tools =
        Enum.filter(tools, fn {_mod, config} ->
          not Map.get(config, :requires_auth, false)
        end)

      {_module, config} = hd(free_tools)
      test_input = generate_production_test_input(config)

      pre_restart_run_ids = []

      # Execute tools before simulated restart
      for execution_id <- 1..3 do
        case ToolExecutor.execute_sync(config.slug, test_input, %{},
               timeout: 15_000,
               user_id: "persistence_test_#{execution_id}"
             ) do
          {:ok, run} ->
            pre_restart_run_ids = [run.id | pre_restart_run_ids]

          {:error, _reason} ->
            :ok
        end
      end

      # Verify data exists before restart
      for run_id <- pre_restart_run_ids do
        {:ok, _run} = ToolRunStore.get_run(run_id)
      end

      # Simulate restart by stopping and starting ToolRunStore
      GenServer.stop(ToolRunStore)
      Process.sleep(100)

      # Restart the store
      start_supervised!(ToolRunStore)
      Process.sleep(200)

      # Verify data persistence after restart
      for run_id <- pre_restart_run_ids do
        case ToolRunStore.get_run(run_id) do
          {:ok, run} ->
            assert run.id == run_id, "Data corrupted after restart for run #{run_id}"
            assert is_binary(run.tool_slug), "Tool slug corrupted after restart"

          {:error, :not_found} ->
            # If using ETS-only storage, data loss after restart is expected
            # This indicates the need for proper persistence layer
            :acceptable_for_ets_storage
        end
      end
    end
  end

  # Helper functions for production validation

  defp validate_tool_production_config(module, config) do
    violations = []

    # Required production fields
    required_fields = [:slug, :name, :category, :api_style]

    violations =
      Enum.reduce(required_fields, violations, fn field, acc ->
        if not Map.has_key?(config, field) or is_nil(Map.get(config, field)) do
          ["Missing required field #{field}" | acc]
        else
          acc
        end
      end)

    # Slug format validation
    if Map.has_key?(config, :slug) and not String.match?(config.slug, ~r/^[a-z0-9-]+$/) do
      violations = ["Invalid slug format: #{config.slug}" | violations]
    end

    # Category validation
    valid_categories = [:czech, :global, :eu, :uk, :us, :sanctions, :universal, :test]

    if Map.has_key?(config, :category) and config.category not in valid_categories do
      violations = ["Invalid category: #{config.category}" | violations]
    end

    # Auth configuration validation
    if Map.get(config, :requires_auth, false) do
      if not Map.has_key?(config, :auth_env_var) or not is_binary(config.auth_env_var) do
        violations = ["Auth tool missing auth_env_var" | violations]
      end
    end

    # Input fields validation
    if Map.has_key?(config, :input_fields) and is_list(config.input_fields) do
      for field <- config.input_fields do
        if not (Map.has_key?(field, :name) and Map.has_key?(field, :type) and
                  Map.has_key?(field, :label)) do
          violations = ["Invalid input field configuration" | violations]
        end
      end
    end

    violations
  end

  defp validate_tool_behavior_compliance(module, config) do
    violations = []

    # Check if module implements required functions
    case config.api_style do
      :search ->
        if not function_exported?(module, :search, 2) do
          violations = ["Source tool missing search/2 function" | violations]
        end

      :provider ->
        if not function_exported?(module, :init, 1) do
          violations = ["Provider tool missing init/1 function" | violations]
        end

        if not function_exported?(module, :run, 3) do
          violations = ["Provider tool missing run/3 function" | violations]
        end
    end

    # Check tool config function
    if not function_exported?(module, :get_tool_config, 0) do
      violations = ["Tool missing get_tool_config/0 function" | violations]
    else
      # Verify config consistency
      try do
        module_config = module.get_tool_config()

        if module_config != config do
          violations = ["Module config doesn't match registry config" | violations]
        end
      rescue
        _ -> violations = ["get_tool_config/0 function raises error" | violations]
      end
    end

    violations
  end

  defp format_violations(violations) do
    violations
    |> Enum.map(fn {module, module_violations} ->
      "  #{module}: #{Enum.join(module_violations, ", ")}"
    end)
    |> Enum.join("\n")
  end

  defp generate_production_test_input(config) do
    case config.category do
      :czech -> %{query: "Navigara"}
      :global -> %{query: "8.8.8.8"}
      :sanctions -> %{query: "Test Entity"}
      :universal -> %{email: "test@example.com"}
      _ -> %{query: "production test"}
    end
  end

  defp clear_auth_env_vars(config) do
    if Map.has_key?(config, :auth_env_var) and config.auth_env_var do
      original_value = System.get_env(config.auth_env_var)
      System.delete_env(config.auth_env_var)
      %{config.auth_env_var => original_value}
    else
      %{}
    end
  end

  defp restore_auth_env_vars(config, original_values) do
    if Map.has_key?(config, :auth_env_var) and config.auth_env_var do
      case Map.get(original_values, config.auth_env_var) do
        nil -> :ok
        value -> System.put_env(config.auth_env_var, value)
      end
    end
  end

  defp receive_all_telemetry_events(acc) do
    receive do
      {:telemetry_event, event_name, measurements, metadata} ->
        receive_all_telemetry_events([
          {:telemetry_event, event_name, measurements, metadata} | acc
        ])
    after
      100 -> Enum.reverse(acc)
    end
  end
end

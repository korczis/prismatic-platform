defmodule PrismaticOsintCore.ToolContractTest do
  @moduledoc """
  Contract tests for all 127 self-registering OSINT tools.

  Ensures every registered tool implements the Tool behaviour correctly
  and complies with metaprogramming registration requirements.
  """

  use ExUnit.Case, async: false

  # Requires full OSINT source compilation (127+ tools registered)
  @moduletag :requires_platform

  alias PrismaticOsintCore.{ToolRegistry, ToolExecutor}

  setup_all do
    # Start required processes
    unless GenServer.whereis(ToolRegistry) do
      start_supervised!(ToolRegistry)
    end

    unless GenServer.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    # Discover all registered tools
    # Allow registration to complete
    Process.sleep(100)
    {:ok, tools} = ToolRegistry.list_tools()

    %{tools: tools}
  end

  describe "tool registration contracts" do
    test "all tools have valid configuration", %{tools: tools} do
      assert length(tools) > 0, "No tools registered - check OSINT sources compilation"

      for {module, config} <- tools do
        # Required fields
        assert is_binary(config.slug), "Tool #{module} missing slug"
        assert is_binary(config.name), "Tool #{module} missing name"
        assert is_atom(config.category), "Tool #{module} missing category"

        assert config.api_style in [:search, :provider],
               "Tool #{module} has invalid api_style: #{config.api_style}"

        # Optional fields validation
        if Map.get(config, :requires_auth, false) do
          assert is_binary(config.auth_env_var),
                 "Tool #{module} requires auth but missing auth_env_var"
        end

        if Map.has_key?(config, :input_fields) do
          assert is_list(config.input_fields),
                 "Tool #{module} input_fields must be list"

          for field <- config.input_fields do
            assert Map.has_key?(field, :name),
                   "Tool #{module} input field missing :name"

            assert Map.has_key?(field, :type),
                   "Tool #{module} input field missing :type"

            assert Map.has_key?(field, :label),
                   "Tool #{module} input field missing :label"
          end
        end

        # Slug format validation
        assert String.match?(config.slug, ~r/^[a-z0-9-]+$/),
               "Tool #{module} slug '#{config.slug}' must be kebab-case"

        # Category validation
        valid_categories = [:czech, :global, :eu, :uk, :us, :sanctions, :universal, :test]

        assert config.category in valid_categories,
               "Tool #{module} invalid category: #{config.category}"
      end
    end

    test "tool modules implement required behaviours", %{tools: tools} do
      for {module, config} <- tools do
        case config.api_style do
          :search ->
            assert function_exported?(module, :search, 2),
                   "Source tool #{module} must implement search/2"

          :provider ->
            assert function_exported?(module, :init, 1),
                   "Provider tool #{module} must implement init/1"

            assert function_exported?(module, :run, 3),
                   "Provider tool #{module} must implement run/3"
        end

        # All tools must have get_tool_config/0 from macro
        assert function_exported?(module, :get_tool_config, 0),
               "Tool #{module} must have get_tool_config/0"

        # Verify config matches
        module_config = module.get_tool_config()

        assert module_config == config,
               "Tool #{module} registry config doesn't match module config"
      end
    end

    test "no duplicate slugs across all tools", %{tools: tools} do
      slugs = Enum.map(tools, fn {_mod, config} -> config.slug end)
      unique_slugs = Enum.uniq(slugs)

      assert length(slugs) == length(unique_slugs),
             "Duplicate slugs found: #{inspect(slugs -- unique_slugs)}"
    end

    test "categories are properly distributed", %{tools: tools} do
      {:ok, statistics} = ToolRegistry.get_statistics()

      assert statistics.total_tools > 100,
             "Expected 127+ tools, got #{statistics.total_tools}"

      # Verify major categories exist
      category_counts = statistics.category_distribution
      assert Map.get(category_counts, :czech, 0) > 10, "Expected 10+ Czech tools"
      assert Map.get(category_counts, :global, 0) > 50, "Expected 50+ Global tools"
    end
  end

  describe "tool execution contracts" do
    @tag timeout: 60_000
    test "all tools can be executed without errors", %{tools: tools} do
      # Test with minimal valid inputs for each tool
      # Test subset to avoid rate limits
      execution_results =
        for {module, config} <- Enum.take(tools, 10) do
          test_input = generate_test_input(config)

          case ToolExecutor.execute_sync(config.slug, test_input, %{},
                 timeout: 30_000,
                 user_id: "contract_test"
               ) do
            {:ok, run} ->
              {config.slug, :success, run.status}

            {:error, reason} ->
              {config.slug, :error, reason}
          end
        end

      # All should either complete or fail gracefully (no crashes)
      for {slug, result_type, status} <- execution_results do
        case result_type do
          :success ->
            assert status in [:completed, :failed],
                   "Tool #{slug} execution completed but status: #{status}"

          :error ->
            # Some tools may error due to missing auth - that's acceptable
            assert status in [:tool_not_found, :missing_auth, :rate_limited],
                   "Tool #{slug} unexpected error: #{status}"
        end
      end
    end

    test "auth-required tools fail gracefully without credentials", %{tools: tools} do
      auth_tools =
        Enum.filter(tools, fn {_mod, config} ->
          Map.get(config, :requires_auth, false)
        end)

      for {_module, config} <- Enum.take(auth_tools, 5) do
        # Clear environment variable if it exists
        if config.auth_env_var do
          original_value = System.get_env(config.auth_env_var)
          System.delete_env(config.auth_env_var)

          test_input = generate_test_input(config)

          case ToolExecutor.execute_sync(config.slug, test_input, %{},
                 timeout: 10_000,
                 user_id: "auth_test"
               ) do
            {:ok, run} ->
              # Should fail due to missing auth
              assert run.status == :failed
              assert is_binary(run.error)

            {:error, _reason} ->
              # Also acceptable - tool validation may catch this early
              :ok
          end

          # Restore original value
          if original_value, do: System.put_env(config.auth_env_var, original_value)
        end
      end
    end
  end

  describe "performance contracts" do
    test "tool registry operations are fast", %{tools: _tools} do
      # Registry lookup should be sub-millisecond
      {time_us, {:ok, _tools}} = :timer.tc(&ToolRegistry.list_tools/0)
      assert time_us < 10_000, "list_tools/0 took #{time_us}μs (expected < 10ms)"

      # Individual tool lookup should be very fast
      {:ok, first_tool_config} =
        case ToolRegistry.list_tools() do
          {:ok, [{_mod, config} | _]} -> {:ok, config}
          {:ok, []} -> {:error, :no_tools}
        end

      if first_tool_config != :error do
        {time_us, {:ok, _tool}} = :timer.tc(&ToolRegistry.get_tool/1, [first_tool_config.slug])
        assert time_us < 1000, "get_tool/1 took #{time_us}μs (expected < 1ms)"
      end
    end

    test "search operations are efficient", %{tools: _tools} do
      # Search should complete quickly even with many tools
      {time_us, {:ok, _results}} = :timer.tc(&ToolRegistry.search_tools/1, ["business"])
      assert time_us < 50_000, "search_tools/1 took #{time_us}μs (expected < 50ms)"

      # Category filter should be fast
      {time_us, {:ok, _results}} = :timer.tc(&ToolRegistry.filter_tools/1, [%{category: :czech}])
      assert time_us < 10_000, "filter_tools/1 took #{time_us}μs (expected < 10ms)"
    end
  end

  # Helper functions

  defp generate_test_input(config) do
    case config.category do
      # Czech company name
      :czech -> "Navigara"
      # Safe IP to test
      :global -> "8.8.8.8"
      # Generic entity name
      :sanctions -> "Test Entity"
      # Generic EU company
      :eu -> "Company Ltd"
      # UK company format
      :uk -> "Test Company Ltd"
      # US company format
      :us -> "Test Corp"
      # Email for universal tools
      :universal -> "test@example.com"
      # Generic fallback
      _ -> "test query"
    end
  end
end

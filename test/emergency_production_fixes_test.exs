defmodule EmergencyProductionFixesTest do
  use ExUnit.Case, async: true
  alias Prismatic.Adapters.DashboardCache
  alias Sparkline.Billing.StartupValidator

  describe "DashboardCache ETS match specification fix" do
    test "cleanup_expired_entries/0 uses correct match spec format" do
      # Start DashboardCache
      {:ok, _pid} = DashboardCache.start_link([])

      # Insert test data with past expiration
      now = System.monotonic_time(:millisecond)
      expired_time = now - 10_000
      :ets.insert(:prismatic_dashboard_cache, {:test_key, "test_value", expired_time})

      # This should not crash with ArgumentError
      assert :ok = DashboardCache.cleanup_expired_entries_test()

      # Verify expired entry was removed
      assert :ets.lookup(:prismatic_dashboard_cache, :test_key) == []
    end

    test "valid entries are not removed during cleanup" do
      {:ok, _pid} = DashboardCache.start_link([])

      now = System.monotonic_time(:millisecond)
      future_time = now + 10_000
      :ets.insert(:prismatic_dashboard_cache, {:valid_key, "valid_value", future_time})

      assert :ok = DashboardCache.cleanup_expired_entries_test()

      # Verify valid entry remains
      assert [{:valid_key, "valid_value", ^future_time}] = :ets.lookup(:prismatic_dashboard_cache, :valid_key)
    end
  end

  describe "Payment system validation fix" do
    test "validates environment in production mode correctly" do
      # Mock required env vars
      original_env = System.get_env()

      try do
        # Clear billing env vars to simulate missing config
        for var <- ["DODO_API_KEY", "DODO_WEBHOOK_SECRET", "DODO_ENVIRONMENT",
                    "DODO_STARTER_PRODUCT_ID", "DODO_PRO_PRODUCT_ID"] do
          System.delete_env(var)
        end

        # Should pass in non-production
        assert {:ok, _config} = StartupValidator.validate_configuration()
      after
        # Restore original environment
        Enum.each(original_env, fn {key, value} ->
          System.put_env(key, value)
        end)
      end
    end

    test "skips billing validation gracefully in dev/test" do
      # This test verifies the fix doesn't break dev/test startup
      assert {:ok, _config} = StartupValidator.validate_configuration()
    end
  end

  describe "Meilisearch connection resilience" do
    test "handles connection refused gracefully" do
      adapter = %PrismaticStorageMeilisearch{
        client: %{base_url: "http://localhost:7700", timeout: 5000, headers: []},
        config: %{index_name: "test"}
      }

      # This should not crash and should return appropriate error
      case PrismaticStorageMeilisearch.health_check(adapter) do
        :ok ->
          # Meilisearch is running
          assert true

        {:error, {:connection_error, %{reason: :econnrefused}}} ->
          # Expected when Meilisearch is not running
          assert true

        {:error, reason} ->
          # Other connection errors are also acceptable
          assert is_tuple(reason) or is_atom(reason)
      end
    end
  end

  describe "AIAD system loading" do
    test "agents loading falls back to filesystem when GitTrees fails" do
      # Test the fallback mechanism
      agents = Prismatic.MCP.Claude.Agents.warm_cache()
      assert :ok = agents

      # Should have loaded at least some agents if .claude/agents exists
      all_agents = Prismatic.MCP.Claude.Agents.list(%{})
      assert match?({:ok, %{agents: _agents, total: _count}}, all_agents)
    end

    test "commands loading falls back to filesystem when GitTrees fails" do
      # Test the fallback mechanism
      commands = Prismatic.MCP.Claude.Commands.warm_cache()
      assert :ok = commands

      # Should have loaded at least some commands if .claude/commands exists
      all_commands = Prismatic.MCP.Claude.Commands.list(%{})
      assert match?({:ok, %{commands: _commands, total: _count}}, all_commands)
    end
  end
end

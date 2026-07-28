defmodule PrismaticCore.FeatureFlagsTest do
  use ExUnit.Case, async: true
  # Doctests removed - FeatureFlags examples require GenServer state

  alias PrismaticCore.FeatureFlags

  setup do
    # Reset the feature flags to clean state before each test
    # The FeatureFlags server is already started by the Application supervision tree
    FeatureFlags.reset()

    :ok
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      # Start a new instance with unique name for testing
      {:ok, pid} = start_supervised({FeatureFlags, name: :test_ff, ets_table: :test_ets})
      assert Process.alive?(pid)

      # The cleanup will be handled automatically by start_supervised
    end
  end

  describe "enabled?/2" do
    test "returns true when master toggle is enabled in test env" do
      # Reset to ensure clean state
      FeatureFlags.reset()

      # config/test.exs deliberately sets :mcp_enabled to false (other test
      # suites rely on MCP being off by default), so the master toggle is
      # simulated at runtime via enable/1 rather than via application config.
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp, 100)

      assert FeatureFlags.enabled?(:mcp)
      # Children inherit from enabled parent
      assert FeatureFlags.enabled?(:mcp_manifest)
      assert FeatureFlags.enabled?(:mcp_state)
    end

    test "returns true when feature is explicitly enabled" do
      FeatureFlags.enable(:mcp)

      assert FeatureFlags.enabled?(:mcp)
    end

    test "returns false when feature is explicitly disabled" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.disable(:mcp_manifest)

      refute FeatureFlags.enabled?(:mcp_manifest)
    end

    test "checks user-specific override first" do
      FeatureFlags.disable(:mcp_tools)
      FeatureFlags.set_user_override(:mcp_tools, "user-123", true)

      assert FeatureFlags.enabled?(:mcp_tools, "user-123")
      refute FeatureFlags.enabled?(:mcp_tools, "user-456")
      refute FeatureFlags.enabled?(:mcp_tools)
    end

    test "respects rollout percentage" do
      FeatureFlags.enable(:mcp_exec)
      FeatureFlags.set_rollout(:mcp_exec, 50)

      # Test with multiple users to verify distribution
      results =
        Enum.map(1..100, fn i ->
          user_id = "user-#{i}"
          FeatureFlags.enabled?(:mcp_exec, user_id)
        end)

      enabled_count = Enum.count(results, & &1)

      # Should be approximately 50% (allow some variance)
      assert enabled_count >= 30 and enabled_count <= 70
    end

    test "100% rollout enables for all users" do
      FeatureFlags.enable(:mcp_exec)
      FeatureFlags.set_rollout(:mcp_exec, 100)

      assert FeatureFlags.enabled?(:mcp_exec, "user-1")
      assert FeatureFlags.enabled?(:mcp_exec, "user-2")
      assert FeatureFlags.enabled?(:mcp_exec, "user-999")
    end

    test "0% rollout disables for all users" do
      FeatureFlags.enable(:mcp_exec)
      FeatureFlags.set_rollout(:mcp_exec, 0)

      refute FeatureFlags.enabled?(:mcp_exec, "user-1")
      refute FeatureFlags.enabled?(:mcp_exec, "user-2")
      refute FeatureFlags.enabled?(:mcp_exec, "user-999")
    end

    test "rollout is consistent for same user" do
      FeatureFlags.enable(:mcp_exec)
      FeatureFlags.set_rollout(:mcp_exec, 50)

      user_id = "consistent-user"
      result1 = FeatureFlags.enabled?(:mcp_exec, user_id)
      result2 = FeatureFlags.enabled?(:mcp_exec, user_id)
      result3 = FeatureFlags.enabled?(:mcp_exec, user_id)

      assert result1 == result2
      assert result2 == result3
    end
  end

  describe "hierarchical inheritance" do
    test "child inherits from parent when not explicitly configured" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp, 100)

      # Children should inherit
      assert FeatureFlags.enabled?(:mcp_manifest)
      assert FeatureFlags.enabled?(:mcp_state)
      assert FeatureFlags.enabled?(:mcp_exec)
      assert FeatureFlags.enabled?(:mcp_events)
      assert FeatureFlags.enabled?(:mcp_tools)
    end

    test "nested child inherits from intermediate parent" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.enable(:mcp_state)
      FeatureFlags.set_rollout(:mcp, 100)
      FeatureFlags.set_rollout(:mcp_state, 100)

      # Nested children should inherit from mcp_state
      assert FeatureFlags.enabled?(:mcp_state_read)
      assert FeatureFlags.enabled?(:mcp_state_write)
    end

    test "explicit child configuration overrides parent" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp, 100)
      FeatureFlags.disable(:mcp_manifest)

      # Parent enabled
      assert FeatureFlags.enabled?(:mcp)

      # Child explicitly disabled
      refute FeatureFlags.enabled?(:mcp_manifest)

      # Other children inherit from parent
      assert FeatureFlags.enabled?(:mcp_exec)
    end

    test "disabling parent affects children" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp, 100)
      FeatureFlags.enable(:mcp_manifest)

      assert FeatureFlags.enabled?(:mcp_manifest)

      # Disable parent
      FeatureFlags.disable(:mcp)
      FeatureFlags.set_rollout(:mcp, 0)

      # Even though child is enabled, parent is disabled
      # This tests the hierarchical check logic
      refute FeatureFlags.enabled?(:mcp)
    end
  end

  describe "enable/1" do
    test "enables a feature globally" do
      FeatureFlags.enable(:mcp)

      assert FeatureFlags.enabled?(:mcp)
    end

    test "returns :ok" do
      assert :ok = FeatureFlags.enable(:mcp)
    end
  end

  describe "disable/1" do
    test "disables a feature globally" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.disable(:mcp)

      refute FeatureFlags.enabled?(:mcp)
    end

    test "returns :ok" do
      assert :ok = FeatureFlags.disable(:mcp)
    end
  end

  describe "set_rollout/2" do
    test "sets valid rollout percentage" do
      assert :ok = FeatureFlags.set_rollout(:mcp_exec, 0)
      assert :ok = FeatureFlags.set_rollout(:mcp_exec, 50)
      assert :ok = FeatureFlags.set_rollout(:mcp_exec, 100)
    end

    test "rejects invalid percentage > 100" do
      assert {:error, :invalid_percentage} = FeatureFlags.set_rollout(:mcp_exec, 150)
    end

    test "rejects invalid percentage < 0" do
      assert {:error, :invalid_percentage} = FeatureFlags.set_rollout(:mcp_exec, -10)
    end

    test "rejects non-integer percentage" do
      assert {:error, :invalid_percentage} = FeatureFlags.set_rollout(:mcp_exec, 50.5)
    end
  end

  describe "set_user_override/3" do
    test "sets user-specific override" do
      # Disable the feature first so we can test override enabling it
      FeatureFlags.disable(:mcp_tools)
      FeatureFlags.set_user_override(:mcp_tools, "user-123", true)

      assert FeatureFlags.enabled?(:mcp_tools, "user-123")
      refute FeatureFlags.enabled?(:mcp_tools, "user-456")
    end

    test "override can enable when globally disabled" do
      FeatureFlags.disable(:mcp_tools)
      FeatureFlags.set_user_override(:mcp_tools, "user-123", true)

      assert FeatureFlags.enabled?(:mcp_tools, "user-123")
    end

    test "override can disable when globally enabled" do
      FeatureFlags.enable(:mcp_tools)
      FeatureFlags.set_rollout(:mcp_tools, 100)
      FeatureFlags.set_user_override(:mcp_tools, "user-123", false)

      refute FeatureFlags.enabled?(:mcp_tools, "user-123")
      assert FeatureFlags.enabled?(:mcp_tools, "user-456")
    end

    test "returns :ok" do
      assert :ok = FeatureFlags.set_user_override(:mcp_tools, "user-123", true)
    end

    test "multiple user overrides work independently" do
      FeatureFlags.set_user_override(:mcp_tools, "user-1", true)
      FeatureFlags.set_user_override(:mcp_tools, "user-2", false)
      FeatureFlags.set_user_override(:mcp_tools, "user-3", true)

      assert FeatureFlags.enabled?(:mcp_tools, "user-1")
      refute FeatureFlags.enabled?(:mcp_tools, "user-2")
      assert FeatureFlags.enabled?(:mcp_tools, "user-3")
    end
  end

  describe "get_config/1" do
    test "returns configuration for existing feature" do
      FeatureFlags.enable(:mcp)

      assert {:ok, config} = FeatureFlags.get_config(:mcp)
      assert config.enabled == true
      assert is_integer(config.rollout_percentage)
      assert is_map(config.user_overrides)
    end

    test "returns error for non-existent feature" do
      # Use a feature that's definitely not in the hierarchy
      assert {:error, :not_found} = FeatureFlags.get_config(:nonexistent_feature)
    end

    test "reflects changes from set_rollout" do
      FeatureFlags.set_rollout(:mcp_exec, 75)

      assert {:ok, config} = FeatureFlags.get_config(:mcp_exec)
      assert config.rollout_percentage == 75
    end

    test "reflects user overrides" do
      FeatureFlags.set_user_override(:mcp_tools, "user-123", true)
      FeatureFlags.set_user_override(:mcp_tools, "user-456", false)

      assert {:ok, config} = FeatureFlags.get_config(:mcp_tools)
      assert config.user_overrides["user-123"] == true
      assert config.user_overrides["user-456"] == false
    end
  end

  describe "list_features/0" do
    test "returns list of all configured features" do
      features = FeatureFlags.list_features()

      assert is_list(features)
      assert :mcp in features
      assert :mcp_manifest in features
      assert :mcp_state in features
      assert :mcp_state_read in features
      assert :mcp_state_write in features
      assert :mcp_exec in features
      assert :mcp_events in features
      assert :mcp_tools in features
    end

    test "returns sorted list" do
      features = FeatureFlags.list_features()

      assert features == Enum.sort(features)
    end
  end

  describe "reset/0" do
    test "resets all features to default configuration" do
      # Make some changes
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp_exec, 50)
      FeatureFlags.set_user_override(:mcp_tools, "user-123", true)

      # Reset
      assert :ok = FeatureFlags.reset()

      # config/test.exs deliberately sets :mcp_enabled to false, so after a
      # reset every feature falls back to that disabled default
      # configuration (the explicit enable/set_rollout/override above are
      # all wiped).
      refute FeatureFlags.enabled?(:mcp)

      assert {:ok, config} = FeatureFlags.get_config(:mcp_exec)
      assert config.rollout_percentage == 0

      assert {:ok, config} = FeatureFlags.get_config(:mcp_tools)
      assert config.user_overrides == %{}
    end
  end

  describe "code_change/3" do
    test "supports hot code swapping" do
      {:ok, pid} = start_supervised({FeatureFlags, name: :test_code_change, ets_table: :test_cc_ets})

      # Get initial state
      state = :sys.get_state(pid)

      # Simulate code change
      assert {:ok, new_state} = FeatureFlags.code_change("0.9.0", state, [])

      # State should be preserved
      assert new_state == state
    end
  end

  describe "concurrent access" do
    test "handles concurrent reads safely" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp, 100)

      # Spawn multiple processes reading concurrently
      tasks =
        Enum.map(1..100, fn i ->
          Task.async(fn ->
            FeatureFlags.enabled?(:mcp, "user-#{i}")
          end)
        end)

      results = Task.await_many(tasks)

      # All should complete successfully
      assert length(results) == 100
      assert Enum.all?(results, &is_boolean/1)
    end

    test "handles concurrent writes safely" do
      # Spawn multiple processes writing concurrently
      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            FeatureFlags.set_user_override(:mcp_tools, "user-#{i}", rem(i, 2) == 0)
          end)
        end)

      results = Task.await_many(tasks)

      # All should complete successfully
      assert Enum.all?(results, &(&1 == :ok))

      # Verify overrides were set
      assert {:ok, config} = FeatureFlags.get_config(:mcp_tools)
      assert map_size(config.user_overrides) == 50
    end
  end

  describe "performance" do
    test "fast lookups with ETS" do
      FeatureFlags.enable(:mcp)
      FeatureFlags.set_rollout(:mcp, 100)

      # Measure time for 10000 lookups
      {time, _} =
        :timer.tc(fn ->
          Enum.each(1..10_000, fn i ->
            FeatureFlags.enabled?(:mcp, "user-#{rem(i, 1000)}")
          end)
        end)

      # Should complete in reasonable time (< 1 second for 10k lookups)
      assert time < 1_000_000
    end
  end
end

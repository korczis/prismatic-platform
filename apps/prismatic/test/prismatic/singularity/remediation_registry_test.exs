defmodule Prismatic.Singularity.RemediationRegistryTest do
  use ExUnit.Case, async: false

  alias Prismatic.Singularity.RemediationRegistry

  describe "register_fix/4" do
    test "registers a fix successfully" do
      assert :ok =
               RemediationRegistry.register_fix(
                 "TestModule:test_error_#{System.unique_integer([:positive])}",
                 :log_and_monitor,
                 %{message: "test"},
                 "Test fix"
               )
    end
  end

  describe "lookup/1" do
    test "finds registered fix" do
      key = "TestModule:lookup_test_#{System.unique_integer([:positive])}"
      :ok = RemediationRegistry.register_fix(key, :log_and_monitor, %{message: "test"})

      {:ok, fix} = RemediationRegistry.lookup(key)
      assert fix.pattern_key == key
      assert fix.action == :log_and_monitor
      assert fix.executions == 0
    end

    test "returns error for unknown pattern" do
      assert {:error, :not_found} = RemediationRegistry.lookup("nonexistent_pattern_xyz")
    end
  end

  describe "list_fixes/0" do
    test "returns a list of fixes" do
      {:ok, fixes} = RemediationRegistry.list_fixes()
      assert is_list(fixes)

      # Should have at least the built-in fixes
      assert length(fixes) >= 2
    end

    test "fixes have required fields" do
      {:ok, fixes} = RemediationRegistry.list_fixes()

      for fix <- fixes do
        assert Map.has_key?(fix, :pattern_key)
        assert Map.has_key?(fix, :action)
        assert Map.has_key?(fix, :executions)
        assert Map.has_key?(fix, :success_rate)
      end
    end
  end

  describe "stats/0" do
    test "returns statistics" do
      {:ok, stats} = RemediationRegistry.stats()

      assert Map.has_key?(stats, :registered_fixes)
      assert Map.has_key?(stats, :total_executions)
      assert Map.has_key?(stats, :total_successes)
      assert Map.has_key?(stats, :total_failures)
      assert Map.has_key?(stats, :success_rate)
      assert is_integer(stats.registered_fixes)
      assert stats.registered_fixes >= 2
    end
  end

  describe "trigger/1" do
    test "triggers registered fix" do
      key = "TestModule:trigger_test_#{System.unique_integer([:positive])}"
      :ok = RemediationRegistry.register_fix(key, :log_and_monitor, %{message: "trigger test"})

      assert {:ok, :logged} = RemediationRegistry.trigger(key)

      # Verify execution count increased
      {:ok, fix} = RemediationRegistry.lookup(key)
      assert fix.executions == 1
      assert fix.success_count == 1
    end

    test "returns error for unknown pattern" do
      assert {:error, :not_found} = RemediationRegistry.trigger("nonexistent_trigger_xyz")
    end
  end

  describe "unregister_fix/1" do
    test "removes a registered fix" do
      key = "TestModule:unregister_test_#{System.unique_integer([:positive])}"
      :ok = RemediationRegistry.register_fix(key, :log_and_monitor, %{})
      assert {:ok, _} = RemediationRegistry.lookup(key)

      :ok = RemediationRegistry.unregister_fix(key)
      assert {:error, :not_found} = RemediationRegistry.lookup(key)
    end
  end
end

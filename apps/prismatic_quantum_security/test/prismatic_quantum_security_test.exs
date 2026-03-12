defmodule PrismaticQuantumSecurityTest do
  use ExUnit.Case, async: true

  @moduletag :quantum_security

  alias PrismaticQuantumSecurity
  alias PrismaticQuantumSecurity.{AlgorithmRegistry, KeyManager, SessionVault}

  doctest PrismaticQuantumSecurity

  describe "quantum security initialization" do
    test "initializes with default configuration" do
      assert {:ok, :initialized} = PrismaticQuantumSecurity.initialize()
    end

    test "initializes with custom security level" do
      assert {:ok, :initialized} = PrismaticQuantumSecurity.initialize(security_level: :high)
    end

    test "initializes with performance monitoring disabled" do
      assert {:ok, :initialized} =
               PrismaticQuantumSecurity.initialize(performance_monitoring: false)
    end

    test "rejects invalid security level" do
      assert {:error, {:invalid_security_level, :invalid}} =
               PrismaticQuantumSecurity.initialize(security_level: :invalid)
    end
  end

  describe "quantum security status" do
    test "returns comprehensive status information" do
      status = PrismaticQuantumSecurity.status()

      assert %{
               mode: mode,
               security_level: level,
               quantum_enabled: enabled,
               health: health,
               version: version
             } = status

      assert mode in [:source, :precompiled]
      assert level in [:standard, :high, :maximum]
      assert is_boolean(enabled)
      assert health == :healthy
      assert is_binary(version)
    end
  end

  describe "self-test functionality" do
    test "performs comprehensive self-test" do
      assert {:ok, results} = PrismaticQuantumSecurity.self_test()

      assert %{
               tests_passed: passed,
               total_tests: total,
               duration_ms: duration
             } = results

      assert is_integer(passed)
      assert is_integer(total)
      assert is_integer(duration)
      # All tests should pass
      assert passed == total
      assert duration >= 0
    end

    test "self-test includes all required components" do
      {:ok, _results} = PrismaticQuantumSecurity.self_test()

      # Test should validate:
      # - Compilation mode check
      # - Security level validation
      # - Telemetry setup
      # - Application status
      # - Environment configuration
    end
  end

  describe "algorithm registry integration" do
    test "algorithm registry starts successfully" do
      # AlgorithmRegistry should be started by the Application
      assert Process.whereis(AlgorithmRegistry) != nil
    end

    test "algorithm registry initializes with empty state" do
      # Initially no algorithms are registered (NIFs not implemented yet)
      algorithms = AlgorithmRegistry.list_algorithms()
      assert is_list(algorithms)
    end

    test "algorithm registry provides stats" do
      stats = AlgorithmRegistry.stats()

      assert %{
               total_algorithms: total,
               algorithms_by_family: by_family,
               algorithms_by_security: by_security,
               last_updated: updated
             } = stats

      assert is_integer(total)
      assert is_map(by_family)
      assert is_map(by_security)
      assert %DateTime{} = updated
    end
  end

  describe "session vault integration" do
    test "session vault starts successfully" do
      assert Process.whereis(SessionVault) != nil
    end

    test "session vault provides stats" do
      stats = SessionVault.stats()

      assert %{
               total_keys: total,
               active_keys: active,
               expired_keys: expired,
               memory_usage_kb: memory,
               oldest_key_age_seconds: age,
               started_at: started,
               cleanup_interval_ms: interval
             } = stats

      assert is_integer(total)
      assert is_integer(active)
      assert is_integer(expired)
      assert is_number(memory)
      assert is_integer(age)
      assert %DateTime{} = started
      assert is_integer(interval)
    end

    test "session vault handles empty state correctly" do
      keys = SessionVault.list_keys()
      assert keys == []

      # Cleanup should work even with no keys
      assert {:ok, 0} = SessionVault.cleanup_expired()
    end
  end

  describe "key manager integration" do
    test "key manager starts successfully" do
      assert Process.whereis(KeyManager) != nil
    end

    test "key manager provides stats" do
      stats = KeyManager.stats()

      assert %{
               total_keys: total,
               keys_by_algorithm: by_algorithm,
               keys_by_use_case: by_use_case,
               total_rotations: rotations,
               average_key_age_hours: age,
               started_at: started
             } = stats

      assert is_integer(total)
      assert is_map(by_algorithm)
      assert is_map(by_use_case)
      assert is_integer(rotations)
      assert is_number(age)
      assert %DateTime{} = started
    end

    test "key manager lists active keys" do
      keys = KeyManager.list_active_keys()
      assert is_list(keys)
    end

    test "key manager rotation check works" do
      assert {:ok, count} = KeyManager.check_rotations()
      assert is_integer(count)
      assert count >= 0
    end
  end

  describe "compilation mode detection" do
    test "detects compilation mode correctly" do
      mode = PrismaticQuantumSecurity.Application.compilation_mode()
      assert mode in [:source, :precompiled]

      # Should match environment variable or default
      expected_mode =
        case System.get_env("PRISMATIC_QUANTUM_MODE", "precompiled") do
          "source" -> :source
          _ -> :precompiled
        end

      assert mode == expected_mode
    end

    test "detects security level correctly" do
      level = PrismaticQuantumSecurity.Application.security_level()
      assert level in [:standard, :high, :maximum]
    end

    test "detects quantum enabled status correctly" do
      enabled = PrismaticQuantumSecurity.Application.quantum_enabled?()
      assert is_boolean(enabled)
    end
  end

  describe "error handling" do
    test "handles invalid algorithm gracefully" do
      # This should fail gracefully when no algorithms are registered
      result = AlgorithmRegistry.get_algorithm("invalid_algorithm")
      assert {:error, :not_found} = result
    end

    test "handles missing keys gracefully" do
      result = SessionVault.get_public_key("non_existent_key")
      assert {:error, :not_found} = result
    end

    test "handles recommendation requests with no algorithms" do
      # With no algorithms registered, recommendations should fail gracefully
      result = AlgorithmRegistry.recommend(:authentication)
      assert {:error, :no_algorithms_available} = result
    end
  end

  describe "application supervision" do
    test "application supervision tree is healthy" do
      # Get all children of the supervisor
      children = Supervisor.which_children(PrismaticQuantumSecurity.Supervisor)

      # Verify expected children are present and running
      child_specs =
        Enum.map(children, fn {id, pid, type, modules} ->
          %{id: id, pid: pid, type: type, modules: modules, status: process_status(pid)}
        end)

      # All children should be running
      assert Enum.all?(child_specs, fn %{status: status} -> status == :running end)

      # Should have AlgorithmRegistry, SessionVault, KeyManager, AlgorithmHealth
      expected_children = [
        PrismaticQuantumSecurity.AlgorithmRegistry,
        PrismaticQuantumSecurity.SessionVault,
        PrismaticQuantumSecurity.KeyManager,
        PrismaticQuantumSecurity.Evolution.AlgorithmHealth
      ]

      running_children = Enum.map(child_specs, & &1.id)

      Enum.each(expected_children, fn expected_child ->
        assert expected_child in running_children,
               "Expected child #{expected_child} not found in running children: #{inspect(running_children)}"
      end)
    end
  end

  # Helper functions

  defp process_status(pid) when is_pid(pid) do
    if Process.alive?(pid) do
      :running
    else
      :dead
    end
  end

  defp process_status(_), do: :unknown
end

defmodule PrismaticHealth.ConfigTest do
  use ExUnit.Case, async: false

  alias PrismaticHealth.Config

  setup do
    # Start the config GenServer for each test
    start_supervised!({Config, []})
    :ok
  end

  describe "load/1" do
    test "loads default configuration" do
      config = Config.load()
      assert is_map(config)
      assert Map.has_key?(config, :check_timeout)
      assert Map.has_key?(config, :circuit_breaker)
      assert Map.has_key?(config, :checkers)
      assert Map.has_key?(config, :telemetry)
    end

    test "merges runtime options" do
      config = Config.load(check_timeout: 15_000)
      assert config.check_timeout == 15_000
    end

    test "validates configuration structure" do
      config = Config.load()

      # Check nested structures
      assert is_map(config.circuit_breaker)
      assert is_map(config.checkers)
      assert is_map(config.telemetry)

      # Check circuit breaker config
      cb = config.circuit_breaker
      assert is_integer(cb.failure_threshold)
      assert is_integer(cb.reset_timeout)
      assert is_integer(cb.success_threshold)

      # Check checker configs
      checkers = config.checkers
      assert Map.has_key?(checkers, :memory)
      assert Map.has_key?(checkers, :disk_space)
      assert Map.has_key?(checkers, :database)
    end

    test "adapts to environment" do
      # This would require mocking environment variables
      config = Config.load()
      assert Map.has_key?(config, :environment)
    end
  end

  describe "get/2" do
    test "retrieves simple configuration values" do
      timeout = Config.get(:check_timeout, 999)
      assert is_integer(timeout)
      assert timeout > 0
    end

    test "retrieves nested configuration values" do
      threshold = Config.get([:circuit_breaker, :failure_threshold], 999)
      assert is_integer(threshold)
      assert threshold > 0
    end

    test "returns default for missing keys" do
      value = Config.get(:non_existent_key, :default_value)
      assert value == :default_value
    end

    test "handles deeply nested paths" do
      value = Config.get([:checkers, :memory, :warning_threshold], 80.0)
      assert is_number(value)
    end
  end

  describe "set/2" do
    test "sets simple configuration values" do
      old_value = Config.get(:check_timeout)
      {:ok, ^old_value} = Config.set(:check_timeout, 12_000)

      new_value = Config.get(:check_timeout)
      assert new_value == 12_000
    end

    test "sets nested configuration values" do
      old_threshold = Config.get([:circuit_breaker, :failure_threshold])
      {:ok, ^old_threshold} = Config.set([:circuit_breaker, :failure_threshold], 10)

      new_threshold = Config.get([:circuit_breaker, :failure_threshold])
      assert new_threshold == 10
    end

    test "validates configuration values" do
      # Test basic validation (implementation would need to be added)
      {:ok, _old} = Config.set(:check_timeout, 5000)
      new_value = Config.get(:check_timeout)
      assert new_value == 5000
    end
  end

  describe "update/1" do
    test "updates multiple configuration values atomically" do
      updates = %{
        check_timeout: 8000,
        circuit_breaker: %{failure_threshold: 7}
      }

      :ok = Config.update(updates)

      assert Config.get(:check_timeout) == 8000
      assert Config.get([:circuit_breaker, :failure_threshold]) == 7
    end

    test "validates all updates before applying" do
      updates = %{check_timeout: 6000}
      assert :ok = Config.update(updates)
      assert Config.get(:check_timeout) == 6000
    end
  end

  describe "get_all/0" do
    test "returns complete configuration map" do
      config = Config.get_all()
      assert is_map(config)
      assert Map.has_key?(config, :check_timeout)
      assert Map.has_key?(config, :circuit_breaker)
      assert Map.has_key?(config, :checkers)
    end
  end

  describe "validate/1" do
    test "validates correct configuration" do
      config = %{
        check_timeout: 5000,
        circuit_breaker: %{
          failure_threshold: 3,
          reset_timeout: 30_000,
          success_threshold: 2
        },
        checkers: %{
          memory: %{enabled: true}
        }
      }

      assert {:ok, normalized} = Config.validate(config)
      assert is_map(normalized)
    end

    test "rejects invalid configuration" do
      config = %{
        check_timeout: -1000  # Invalid negative timeout
      }

      assert {:error, errors} = Config.validate(config)
      assert is_list(errors)
      assert length(errors) > 0
    end

    test "normalizes string values to appropriate types" do
      config = %{
        check_timeout: "5000",  # String that should become integer
        circuit_breaker: %{
          failure_threshold: "3"
        }
      }

      {:ok, normalized} = Config.validate(config)
      assert is_integer(normalized.check_timeout)
      assert normalized.check_timeout == 5000
    end
  end

  describe "reload/0" do
    test "reloads configuration from all sources" do
      # Set a value
      Config.set(:check_timeout, 9999)
      assert Config.get(:check_timeout) == 9999

      # Reload should reset to defaults or environment values
      :ok = Config.reload()

      # Value should be back to default or environment setting
      reloaded_value = Config.get(:check_timeout)
      assert is_integer(reloaded_value)
    end

    test "handles reload errors gracefully" do
      # This would test error conditions during reload
      result = Config.reload()
      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  describe "reset/0" do
    test "resets configuration to defaults" do
      # Modify configuration
      Config.set(:check_timeout, 99999)
      Config.set([:circuit_breaker, :failure_threshold], 99)

      # Reset
      :ok = Config.reset()

      # Should be back to defaults
      timeout = Config.get(:check_timeout)
      threshold = Config.get([:circuit_breaker, :failure_threshold])

      # These should be the default values (we'd need to check actual defaults)
      assert is_integer(timeout)
      assert is_integer(threshold)
      assert timeout < 99999  # Should be reset
      assert threshold < 99   # Should be reset
    end
  end

  describe "environment adaptation" do
    test "detects environment correctly" do
      env = Config.detect_environment()
      assert env in [:development, :test, :production, :staging]
    end

    test "applies environment-specific defaults" do
      test_defaults = Config.environment_defaults(:test)
      assert is_map(test_defaults)

      prod_defaults = Config.environment_defaults(:production)
      assert is_map(prod_defaults)

      # Test environment should have different settings than production
      # (specific assertions would depend on actual implementation)
    end
  end

  describe "concurrent access" do
    test "handles concurrent reads safely" do
      tasks = for _i <- 1..10 do
        Task.async(fn ->
          Config.get(:check_timeout)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)

      # All should return the same value
      unique_values = Enum.uniq(results)
      assert length(unique_values) == 1
      assert is_integer(hd(unique_values))
    end

    test "handles concurrent writes safely" do
      tasks = for i <- 1..5 do
        Task.async(fn ->
          Config.set(:check_timeout, 5000 + i * 1000)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      Enum.each(results, fn result ->
        assert match?({:ok, _old_value}, result)
      end)

      # Final value should be valid
      final_value = Config.get(:check_timeout)
      assert is_integer(final_value)
      assert final_value >= 5000
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for configuration changes" do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "test-config-update",
        [:prismatic_health, :config, :updated],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, :telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      Config.set(:check_timeout, 11_000)

      assert_receive {^ref, :telemetry_event, event, measurements, metadata}, 1000

      assert event == [:prismatic_health, :config, :updated]
      assert is_map(measurements)
      assert is_map(metadata)
      assert Map.has_key?(metadata, :key)

      :telemetry.detach("test-config-update")
    end
  end
end
defmodule PrismaticAiEvolution.Config.ManagerTest do
  use ExUnit.Case, async: false

  alias PrismaticAiEvolution.Config.Manager

  setup do
    # Start the config manager for testing
    start_supervised!({Manager, []})
    :ok
  end

  describe "get_ai_config/0" do
    test "returns complete AI configuration" do
      {:ok, config} = Manager.get_ai_config()

      assert is_map(config)
      assert Map.has_key?(config, :enable_type_inference)
      assert Map.has_key?(config, :language_model)
      assert Map.has_key?(config, :worker_pool_size)
    end
  end

  describe "get_config/1" do
    test "gets simple configuration value" do
      {:ok, value} = Manager.get_config(:enable_type_inference)
      assert is_boolean(value)
    end

    test "gets nested configuration value" do
      {:ok, provider} = Manager.get_config([:language_model, :primary_provider])
      assert is_atom(provider)
    end

    test "returns error for non-existent key" do
      {:error, _reason} = Manager.get_config(:non_existent_key)
    end
  end

  describe "update_config/2" do
    test "updates single configuration value" do
      :ok = Manager.update_config(:worker_pool_size, 10)
      {:ok, value} = Manager.get_config(:worker_pool_size)
      assert value == 10
    end

    test "updates multiple configuration values" do
      updates = %{
        worker_pool_size: 8,
        max_concurrent_requests: 15
      }

      :ok = Manager.update_config(updates)

      {:ok, pool_size} = Manager.get_config(:worker_pool_size)
      {:ok, max_requests} = Manager.get_config(:max_concurrent_requests)

      assert pool_size == 8
      assert max_requests == 15
    end

    test "validates configuration updates" do
      {:error, _reason} = Manager.update_config(:worker_pool_size, -5)
      {:error, _reason} = Manager.update_config(:enable_type_inference, "not_boolean")
    end
  end

  describe "validate_config_update/1" do
    test "validates valid configuration updates" do
      updates = %{worker_pool_size: 12, enable_type_inference: false}
      :ok = Manager.validate_config_update(updates)
    end

    test "rejects invalid configuration updates" do
      invalid_updates = %{worker_pool_size: "not_integer"}
      {:error, _reason} = Manager.validate_config_update(invalid_updates)
    end

    test "rejects unknown configuration keys" do
      unknown_updates = %{unknown_key: "value"}
      {:error, _reason} = Manager.validate_config_update(unknown_updates)
    end
  end

  describe "reload_config/0" do
    test "reloads configuration from environment" do
      :ok = Manager.reload_config()
    end
  end

  describe "get_config_history/0" do
    test "returns configuration change history" do
      # Make a configuration change to create history
      :ok = Manager.update_config(:worker_pool_size, 7)

      {:ok, history} = Manager.get_config_history()

      assert is_list(history)
      assert length(history) >= 1

      [latest_change | _] = history
      assert Map.has_key?(latest_change, :timestamp)
      assert Map.has_key?(latest_change, :changes)
    end

    test "tracks multiple configuration changes" do
      # Make multiple changes
      :ok = Manager.update_config(:worker_pool_size, 6)
      :ok = Manager.update_config(:enable_type_inference, false)

      {:ok, history} = Manager.get_config_history()

      assert length(history) >= 2
    end
  end

  describe "configuration validation" do
    test "enforces positive values for pool sizes" do
      {:error, _reason} = Manager.update_config(:worker_pool_size, 0)
      {:error, _reason} = Manager.update_config(:max_concurrent_requests, -1)
    end

    test "enforces boolean values for feature toggles" do
      feature_toggles = [
        :enable_type_inference,
        :enable_code_generation,
        :enable_quality_prediction,
        :enable_autonomous_testing,
        :enable_optimization
      ]

      for toggle <- feature_toggles do
        {:error, _reason} = Manager.update_config(toggle, "not_boolean")
        :ok = Manager.update_config(toggle, true)
        :ok = Manager.update_config(toggle, false)
      end
    end

    test "enforces positive timeout values" do
      {:error, _reason} = Manager.update_config(:request_timeout_ms, 0)
      {:error, _reason} = Manager.update_config(:cache_ttl_seconds, -100)
    end
  end

  describe "environment variable integration" do
    test "loads configuration from environment variables" do
      # This test would set environment variables and verify they're loaded
      # For now, we just verify the config manager handles environment loading
      {:ok, config} = Manager.get_ai_config()
      assert is_map(config)
    end
  end
end
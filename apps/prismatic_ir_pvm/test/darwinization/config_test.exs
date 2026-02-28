defmodule Darwinization.ConfigTest do
  use ExUnit.Case, async: true
  # doctest Darwinization.Config

  alias Darwinization.Config

  setup do
    # Store current config and reset to defaults after each test
    original_config = Application.get_env(:darwinization, :config, %{})

    on_exit(fn ->
      Application.put_env(:darwinization, :config, original_config)
    end)

    # Reset to clean state for each test
    Config.reset()
    :ok
  end

  describe "get/0" do
    test "returns default configuration when no app config set" do
      config = Config.get()

      assert config.darwin_engine.experimental_traffic_pct == 0.1
      assert config.darwin_engine.min_samples_for_promotion == 50
      assert config.darwin_engine.selection_strategy == :fitness_weighted
      assert config.darwin_engine.min_samples_for_reliable_selection == 10

      assert config.storage.mode == :hybrid
      assert config.storage.persistence_interval_ms == 60_000
      assert config.storage.cache_size == 10_000

      assert config.safety.enable_fallback_lineages == true
      assert config.safety.max_selection_time_ms == 5_000
      assert config.safety.max_derivation_time_ms == 10_000

      assert config.telemetry.enable_telemetry == true
      assert config.telemetry.attach_default_handlers == true
      assert config.telemetry.log_level == :info

      assert config.evolution.max_experimental_lineages_per_task == 5
      assert config.evolution.auto_promotion_enabled == true
      assert config.evolution.experimental_traffic_cap == 0.15
      assert config.evolution.lineage_retention_days == 90
    end

    test "merges application environment with defaults" do
      Application.put_env(:darwinization, :config, %{
        darwin_engine: %{experimental_traffic_pct: 0.05},
        storage: %{mode: :ets}
      })

      config = Config.get()

      # Should override defaults
      assert config.darwin_engine.experimental_traffic_pct == 0.05
      assert config.storage.mode == :ets

      # Should keep other defaults
      assert config.darwin_engine.min_samples_for_promotion == 50
      assert config.storage.persistence_interval_ms == 60_000
    end

    test "deep merges nested configuration" do
      Application.put_env(:darwinization, :config, %{
        safety: %{
          max_selection_time_ms: 3_000
          # Other safety settings should remain from defaults
        }
      })

      config = Config.get()

      assert config.safety.max_selection_time_ms == 3_000
      assert config.safety.enable_fallback_lineages == true
      assert config.safety.max_derivation_time_ms == 10_000
    end

    test "handles fallback lineage config properly" do
      config = Config.get()

      fallback = config.safety.fallback_lineage_config
      assert fallback.name == "default-fallback"
      assert fallback.task_type == "general"
      assert fallback.ir_case_ref == "fallback_ir_case"
      assert fallback.pvm_strategy == :conservative
    end
  end

  describe "put/2 with atom key" do
    test "updates top-level configuration" do
      original_config = Config.get()
      assert original_config.darwin_engine.experimental_traffic_pct == 0.1

      Config.put(:darwin_engine, %{experimental_traffic_pct: 0.05})

      updated_config = Config.get()
      assert updated_config.darwin_engine.experimental_traffic_pct == 0.05
    end

    test "persists configuration in application environment" do
      Config.put(:storage, %{mode: :ets})

      # Should persist across calls
      assert Config.get().storage.mode == :ets

      # Should be accessible via Application
      app_config = Application.get_env(:darwinization, :config)
      assert app_config.storage.mode == :ets
    end

    test "completely replaces section when using atom key" do
      Config.put(:darwin_engine, %{experimental_traffic_pct: 0.15})

      config = Config.get()
      # Should have only the new key, defaults should be gone for this section
      assert config.darwin_engine == %{experimental_traffic_pct: 0.15}
    end
  end

  describe "put/2 with key path list" do
    test "updates nested configuration" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.12)

      config = Config.get()
      assert config.darwin_engine.experimental_traffic_pct == 0.12
      # Other values should remain
      assert config.darwin_engine.min_samples_for_promotion == 50
    end

    test "updates deeply nested configuration" do
      Config.put([:safety, :fallback_lineage_config, :name], "custom-fallback")

      config = Config.get()
      assert config.safety.fallback_lineage_config.name == "custom-fallback"
      # Other fallback config should remain
      assert config.safety.fallback_lineage_config.task_type == "general"
    end

    test "creates intermediate maps if needed" do
      Config.put([:new_section, :new_subsection, :value], 42)

      config = Config.get()
      assert config.new_section.new_subsection.value == 42
    end

    test "handles single element key path" do
      Config.put([:telemetry], %{enable_telemetry: false})

      config = Config.get()
      assert config.telemetry == %{enable_telemetry: false}
    end
  end

  describe "validate/0" do
    test "returns ok for default configuration" do
      assert {:ok, config} = Config.validate()
      assert is_map(config)
    end

    test "returns ok for valid custom configuration" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.08)
      Config.put([:storage, :mode], :ets)

      assert {:ok, _config} = Config.validate()
    end

    test "returns error for invalid experimental_traffic_pct" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.25)  # Too high

      assert {:error, errors} = Config.validate()
      assert "experimental_traffic_pct must be between 0.05 and 0.15, got 0.25" in errors
    end

    test "returns error for invalid storage mode" do
      Config.put([:storage, :mode], :invalid_mode)

      assert {:error, errors} = Config.validate()
      assert "storage.mode must be one of [:ets, :ecto, :hybrid], got :invalid_mode" in errors
    end

    test "returns multiple errors for multiple violations" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.3)
      Config.put([:storage, :mode], :bad_mode)
      Config.put([:safety, :max_selection_time_ms], -1000)

      assert {:error, errors} = Config.validate()
      assert length(errors) == 3

      assert "experimental_traffic_pct must be between 0.05 and 0.15, got 0.3" in errors
      assert "storage.mode must be one of [:ets, :ecto, :hybrid], got :bad_mode" in errors
      assert "safety.max_selection_time_ms must be a positive integer, got -1000" in errors
    end
  end

  describe "validate_config/1" do
    test "validates complete configuration map" do
      config = %{
        darwin_engine: %{
          experimental_traffic_pct: 0.1,
          min_samples_for_promotion: 25,
          selection_strategy: :fitness_weighted
        },
        storage: %{
          mode: :hybrid,
          cache_size: 5000
        }
      }

      assert {:ok, ^config} = Config.validate_config(config)
    end

    test "validates partial configuration map" do
      config = %{
        darwin_engine: %{experimental_traffic_pct: 0.07}
      }

      assert {:ok, ^config} = Config.validate_config(config)
    end

    test "returns error for invalid darwin engine config" do
      config = %{
        darwin_engine: %{
          experimental_traffic_pct: 0.02,  # Too low
          selection_strategy: :invalid_strategy
        }
      }

      assert {:error, errors} = Config.validate_config(config)
      assert "experimental_traffic_pct must be between 0.05 and 0.15, got 0.02" in errors
      assert "selection_strategy must be one of: :fitness_weighted, :random, :round_robin" in errors
    end

    test "validates ranges correctly" do
      # Test boundary conditions
      valid_config = %{
        darwin_engine: %{experimental_traffic_pct: 0.05},  # Min valid
        evolution: %{experimental_traffic_cap: 0.2}        # Max valid
      }

      assert {:ok, _} = Config.validate_config(valid_config)

      invalid_config = %{
        darwin_engine: %{experimental_traffic_pct: 0.04},  # Below min
        evolution: %{experimental_traffic_cap: 0.21}       # Above max
      }

      assert {:error, errors} = Config.validate_config(invalid_config)
      assert "experimental_traffic_pct must be between 0.05 and 0.15, got 0.04" in errors
      assert "evolution.experimental_traffic_cap must be between 0.1 and 0.2, got 0.21" in errors
    end

    test "validates positive integers" do
      config = %{
        darwin_engine: %{min_samples_for_promotion: 0},
        storage: %{cache_size: -100},
        safety: %{max_selection_time_ms: "not_an_integer"}
      }

      assert {:error, errors} = Config.validate_config(config)
      assert "min_samples_for_promotion must be a positive integer, got 0" in errors
      assert "storage.cache_size must be a positive integer, got -100" in errors
      assert "safety.max_selection_time_ms must be a positive integer, got \"not_an_integer\"" in errors
    end

    test "ignores nil values in validation" do
      config = %{
        darwin_engine: %{
          experimental_traffic_pct: nil,
          min_samples_for_promotion: nil
        }
      }

      assert {:ok, ^config} = Config.validate_config(config)
    end

    test "validates enum values correctly" do
      # Valid enums
      valid_config = %{
        darwin_engine: %{selection_strategy: :random},
        storage: %{mode: :ets}
      }

      assert {:ok, _} = Config.validate_config(valid_config)

      # Invalid enums
      invalid_config = %{
        darwin_engine: %{selection_strategy: :bad_strategy},
        storage: %{mode: :bad_mode}
      }

      assert {:error, errors} = Config.validate_config(invalid_config)
      assert "selection_strategy must be one of: :fitness_weighted, :random, :round_robin" in errors
      assert "storage.mode must be one of [:ets, :ecto, :hybrid], got :bad_mode" in errors
    end
  end

  describe "defaults/0" do
    test "returns the default configuration map" do
      defaults = Config.defaults()

      assert defaults.darwin_engine.experimental_traffic_pct == 0.1
      assert defaults.storage.mode == :hybrid
      assert defaults.safety.enable_fallback_lineages == true
      assert defaults.telemetry.log_level == :info
      assert defaults.evolution.auto_promotion_enabled == true
    end

    test "returns immutable configuration" do
      defaults1 = Config.defaults()
      defaults2 = Config.defaults()

      assert defaults1 == defaults2
    end
  end

  describe "reset/0" do
    test "clears application configuration" do
      # Set some custom config
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.15)
      Config.put([:storage, :mode], :ets)

      config_before_reset = Config.get()
      assert config_before_reset.darwin_engine.experimental_traffic_pct == 0.15
      assert config_before_reset.storage.mode == :ets

      # Reset
      Config.reset()

      config_after_reset = Config.get()
      assert config_after_reset.darwin_engine.experimental_traffic_pct == 0.1  # Back to default
      assert config_after_reset.storage.mode == :hybrid  # Back to default
    end

    test "returns :ok" do
      assert :ok = Config.reset()
    end

    test "is idempotent" do
      Config.reset()
      assert Config.get() == Config.defaults()

      Config.reset()
      assert Config.get() == Config.defaults()
    end
  end

  describe "runtime configuration scenarios" do
    test "development environment configuration" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.2)
      Config.put([:storage, :mode], :ets)
      Config.put([:telemetry, :log_level], :debug)

      config = Config.get()
      assert config.darwin_engine.experimental_traffic_pct == 0.2
      assert config.storage.mode == :ets
      assert config.telemetry.log_level == :debug

      # This would be invalid due to traffic percentage being too high
      assert {:error, errors} = Config.validate()
      assert "experimental_traffic_pct must be between 0.05 and 0.15, got 0.2" in errors
    end

    test "production environment configuration" do
      Config.put([:storage, :persistence_interval_ms], 30_000)
      Config.put([:safety, :max_selection_time_ms], 2_000)
      Config.put([:safety, :max_derivation_time_ms], 5_000)
      Config.put([:telemetry, :log_level], :warn)

      config = Config.get()
      assert config.storage.persistence_interval_ms == 30_000
      assert config.safety.max_selection_time_ms == 2_000
      assert config.safety.max_derivation_time_ms == 5_000
      assert config.telemetry.log_level == :warn

      assert {:ok, _} = Config.validate()
    end

    test "high-reliability production configuration" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.05)
      Config.put([:darwin_engine, :min_samples_for_promotion], 100)
      Config.put([:safety, :max_selection_time_ms], 2_000)
      Config.put([:evolution, :auto_promotion_enabled], false)

      config = Config.get()
      assert config.darwin_engine.experimental_traffic_pct == 0.05
      assert config.darwin_engine.min_samples_for_promotion == 100
      assert config.safety.max_selection_time_ms == 2_000
      assert config.evolution.auto_promotion_enabled == false

      assert {:ok, _} = Config.validate()
    end

    test "learning phase configuration" do
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.15)
      Config.put([:darwin_engine, :min_samples_for_promotion], 30)
      Config.put([:evolution, :max_experimental_lineages_per_task], 8)

      config = Config.get()
      assert config.darwin_engine.experimental_traffic_pct == 0.15
      assert config.darwin_engine.min_samples_for_promotion == 30
      assert config.evolution.max_experimental_lineages_per_task == 8

      assert {:ok, _} = Config.validate()
    end
  end

  describe "edge cases and error handling" do
    test "handles empty configuration map validation" do
      assert {:ok, %{}} = Config.validate_config(%{})
    end

    test "handles deeply nested invalid configuration" do
      config = %{
        safety: %{
          fallback_lineage_config: %{
            name: nil,  # This won't be validated directly but structure should work
            task_type: "custom"
          }
        }
      }

      assert {:ok, ^config} = Config.validate_config(config)
    end

    test "validates type mismatches for numeric fields" do
      config = %{
        darwin_engine: %{
          experimental_traffic_pct: "0.1",  # String instead of number
          min_samples_for_promotion: 25.5   # Float instead of integer
        }
      }

      assert {:error, errors} = Config.validate_config(config)
      assert "experimental_traffic_pct must be a number between 0.05 and 0.15, got \"0.1\"" in errors
      assert "min_samples_for_promotion must be a positive integer, got 25.5" in errors
    end

    test "runtime updates are immediately effective" do
      # Initial state
      config1 = Config.get()
      assert config1.darwin_engine.experimental_traffic_pct == 0.1

      # Update
      Config.put([:darwin_engine, :experimental_traffic_pct], 0.08)

      # Should be immediately effective
      config2 = Config.get()
      assert config2.darwin_engine.experimental_traffic_pct == 0.08
    end

    test "configuration changes persist across multiple operations" do
      Config.put([:storage, :mode], :ets)
      Config.put([:telemetry, :enable_telemetry], false)

      # Multiple get() calls should return consistent state
      config1 = Config.get()
      config2 = Config.get()
      config3 = Config.get()

      assert config1.storage.mode == :ets
      assert config2.storage.mode == :ets
      assert config3.storage.mode == :ets

      assert config1.telemetry.enable_telemetry == false
      assert config2.telemetry.enable_telemetry == false
      assert config3.telemetry.enable_telemetry == false
    end

    test "validates all supported selection strategies" do
      strategies = [:fitness_weighted, :random, :round_robin]

      for strategy <- strategies do
        config = %{darwin_engine: %{selection_strategy: strategy}}
        assert {:ok, _} = Config.validate_config(config)
      end

      invalid_config = %{darwin_engine: %{selection_strategy: :invalid}}
      assert {:error, _} = Config.validate_config(invalid_config)
    end

    test "validates all supported storage modes" do
      modes = [:ets, :ecto, :hybrid]

      for mode <- modes do
        config = %{storage: %{mode: mode}}
        assert {:ok, _} = Config.validate_config(config)
      end

      invalid_config = %{storage: %{mode: :invalid}}
      assert {:error, _} = Config.validate_config(invalid_config)
    end
  end
end
